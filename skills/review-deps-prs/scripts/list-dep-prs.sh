#!/bin/bash
# List dependency update PRs across all repos the authenticated user has access to
# Detects by author (app/renovate, renovate[bot], app/dependabot, dependabot[bot]) and title patterns
# Each PR object gets "class": "bot" for those four logins, else "manual"
# Search results can be a few seconds stale relative to GitHub's live state.

set -euo pipefail

LIMIT="${GIT_FERRY_DEP_PR_LIMIT:-200}"
TITLE_CHUNK_SIZE=2
AUTHOR_CHUNK_SIZE=6

# Every repo the token can reach: own, collaborator and organization repos.
# One call; `--paginate` concatenates one JSON array per page, and jq reads
# that stream locally, emitting `owner<TAB>full_name` lines.
REPOS_RAW=$(gh api user/repos --paginate) \
    || { echo "gh api user/repos failed; run 'gh auth status'" >&2; exit 1; }
REPO_LINES=$(jq -r '.[] | select(.owner.login != null) | .owner.login + "\t" + .full_name' <<<"$REPOS_RAW") \
    || { echo "gh api user/repos returned unparseable output" >&2; exit 1; }

# Owners keep first-seen order, so chunk names follow the repo listing.
OWNERS_JSON=$(jq -R -s -c '[split("\n")[] | select(length > 0) | split("\t")[0]]
    | reduce .[] as $o ([]; if any(.[]; . == $o) then . else . + [$o] end)' <<<"$REPO_LINES")
ALLOWED_REPOS_JSON=$(jq -R -s -c '[split("\n")[] | select(length > 0) | split("\t")[1]]' <<<"$REPO_LINES")

if [ "$OWNERS_JSON" = "[]" ]; then
    echo "No repos found or gh not authenticated" >&2
    exit 1
fi

OWNERS=()
while IFS= read -r owner; do
    OWNERS+=("$owner")
done < <(jq -r '.[]' <<<"$OWNERS_JSON")

COMMON_FLAGS=(--state open --archived=false --limit "$LIMIT"
    --json "number,title,author,labels,createdAt,url,repository")

GAPS=0
SUCCEEDED=0
RESULTS=""

# run_query <axis> <gh search prs args...>
# A failed or unparseable query prints an `(unavailable: ...)` marker and
# counts as a gap; a query that hits --limit prints a `(truncated: ...)` marker.
run_query() {
    local axis="$1" result count
    shift
    if ! result=$(gh search prs "$@") || ! count=$(jq -e 'if type == "array" then length else error("not an array") end' <<<"$result"); then
        echo "(unavailable: $axis query)"
        GAPS=$((GAPS + 1))
        return 0
    fi
    SUCCEEDED=$((SUCCEEDED + 1))
    RESULTS+="$result"$'\n'
    if [ "$count" -eq "$LIMIT" ]; then
        echo "(truncated: $axis query, limit $LIMIT)"
    fi
}

# GitHub allows 5 boolean operators per query: an author query with N owners
# needs N-1 ORs, so each author axis runs once per chunk of 6 owners.
for ((i = 0; i < ${#OWNERS[@]}; i += AUTHOR_CHUNK_SIZE)); do
    CHUNK_OWNERS=("${OWNERS[@]:i:AUTHOR_CHUNK_SIZE}")
    CHUNK_FLAGS=()
    for owner in "${CHUNK_OWNERS[@]}"; do
        CHUNK_FLAGS+=(--owner "$owner")
    done
    CHUNK_NAMES=$(IFS=,; echo "${CHUNK_OWNERS[*]}")
    run_query "renovate-author[owners: $CHUNK_NAMES]" "${CHUNK_FLAGS[@]}" --author app/renovate "${COMMON_FLAGS[@]}"
done

for ((i = 0; i < ${#OWNERS[@]}; i += AUTHOR_CHUNK_SIZE)); do
    CHUNK_OWNERS=("${OWNERS[@]:i:AUTHOR_CHUNK_SIZE}")
    CHUNK_FLAGS=()
    for owner in "${CHUNK_OWNERS[@]}"; do
        CHUNK_FLAGS+=(--owner "$owner")
    done
    CHUNK_NAMES=$(IFS=,; echo "${CHUNK_OWNERS[*]}")
    run_query "dependabot-author[owners: $CHUNK_NAMES]" "${CHUNK_FLAGS[@]}" --author app/dependabot "${COMMON_FLAGS[@]}"
done

# GitHub allows 5 boolean operators per query: the title terms use 4 and
# N owners add N-1, so the title query runs once per chunk of 2 owners.
for ((i = 0; i < ${#OWNERS[@]}; i += TITLE_CHUNK_SIZE)); do
    CHUNK_OWNERS=("${OWNERS[@]:i:TITLE_CHUNK_SIZE}")
    CHUNK_FLAGS=()
    for owner in "${CHUNK_OWNERS[@]}"; do
        CHUNK_FLAGS+=(--owner "$owner")
    done
    CHUNK_NAMES=$(IFS=,; echo "${CHUNK_OWNERS[*]}")
    run_query "title-keywords[owners: $CHUNK_NAMES]" "${CHUNK_FLAGS[@]}" --match title "${COMMON_FLAGS[@]}" \
        -- 'chore(deps)' OR 'fix(deps)' OR 'bump' OR 'update' OR '[security]'
done

# Combine, scope-guard to the token's repos, classify, filter, dedupe, group.
# The class comes from the exact author login alone: a login without the
# `app/` or `[bot]` marker can belong to a human, so it is "manual".
jq -r -s --argjson ALLOWED "$ALLOWED_REPOS_JSON" '
  (add // [])
  | map(select(.repository.nameWithOwner as $r | any($ALLOWED[]; . == $r)))
  | map(. + {class: (if .author.login | IN("app/renovate", "renovate[bot]", "app/dependabot", "dependabot[bot]")
      then "bot" else "manual" end)})
  | map(select(
      .class == "bot" or
      (.title | test("^(chore\\(deps\\)|bump |update |\\[security\\])"; "i")) or
      (.title | test("^fix\\(deps\\)"; "i"))
    ))
  | unique_by([.repository.nameWithOwner, .number])
  | group_by(.repository.nameWithOwner)
  | .[]
  | ("--- " + .[0].repository.nameWithOwner + " ---"), (.[] | tojson)
' <<<"$RESULTS"

echo "=== Gap count: $GAPS ==="

if [ "$SUCCEEDED" -eq 0 ]; then
    exit 1
fi
