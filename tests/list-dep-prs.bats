#!/usr/bin/env bats
# Pins the NEW contract for skills/review-deps-prs/scripts/list-dep-prs.sh —
# written BEFORE the script is rewritten to call `gh search prs` instead of
# `gh pr list`. These cases are expected to be RED against the current
# script: it has no owner flags, no search-prs calls, no scope guard, no
# dedupe and no gap-count trailer.
#
# Strengthened per Devon's adversarial review (numbered findings below refer
# to that report): the happy path now pins the FULL exact stdout (not a
# substring), the scope guard is exercised through the real `gh api
# user/repos` derivation path (not env-var injection, which the real script
# would overwrite anyway), the dedupe case proves keying on (repo, number)
# rather than number alone, and the owner-flag/argv assertions pin exact
# flag/token sequences rather than "at least one".
#
# Replaces the old pr-list-era cases:
#   - "no repos prints the no-repos message and exits 1"
#       -> "failed repo enumeration exits 1 with a message" (gh api failure)
#          and "empty owner list exits 1 with the no-repos message" (empty
#          user-repos.json) below, which split the old single "no REPOS"
#          case into its two distinct new causes.
#   - "repo with PRs but none matching dep filter produces no repo section"
#       -> superseded: filtering is now server-side via `gh search prs`
#          query construction, not a client-side jq select(); the new
#          "scope guard" case covers the analogous "some repos never show a
#          section" behavior under the new mechanism, and the
#          non-matching-title case below covers the client-side dependency
#          filter directly.
#   - "populated repo lists the dependency PR under a repo header"
#       -> "happy path: full exact grouped output" below.
#   - "lists dependency PRs from an organization repo"
#       -> covered by the owner-flags assertion (both fixture owners,
#          buvis and acme, are queried) and by the dedupe/scope-guard cases,
#          which both exercise acme/org-repo.
#   - "finds a renovate PR by its app/renovate login"
#   - "finds a dependabot PR by its dependabot[bot] login"
#   - "finds a dependabot PR by its app/dependabot login"
#       -> superseded: author matching is now done by the `gh search prs
#          --author app/renovate` / `--author app/dependabot` query itself,
#          not a client-side regex; the happy-path and dedupe cases below
#          exercise the renovate- and dependabot-author queries directly.
#   - "failed repo enumeration exits 1 with a message" -> kept as-is below.

load helpers/common

bats_require_minimum_version 1.5.0

SCRIPT="$BATS_TEST_DIRNAME/../skills/review-deps-prs/scripts/list-dep-prs.sh"
STUBS="$BATS_TEST_DIRNAME/helpers/stubs"
FIX="$BATS_TEST_DIRNAME/fixtures"

# Print the PR lines of $output that match a jq filter, keys in output order.
listed() { # listed <jq-filter>
  printf '%s\n' "$output" | jq -cR "fromjson? | $1"
}

# Make the search queries whose arguments contain <args> print <payload> and
# exit 0. Every other call goes to the shared stub.
stub_query() { # stub_query <args> <payload>
  printf '%s\n' "$2" >"$TEST_TEMP_DIR/query-payload"
  make_stub_path
  cat >"$STUB_BIN/gh" <<EOF
#!/usr/bin/env bash
if [[ "\$1 \$2" == "search prs" && "\$*" == *"$1"* ]]; then
  cat "$TEST_TEMP_DIR/query-payload"
  exit 0
fi
exec "$STUBS/gh" "\$@"
EOF
  chmod +x "$STUB_BIN/gh"
}

# Make the title query replay prs-manual-authors.json rewritten by a jq filter.
stub_title_query() { # stub_title_query <jq-filter>
  local payload
  payload=$(jq "$1" "$FIX/prs-manual-authors.json")
  stub_query "--match title" "$payload"
}

@test "list-dep-prs: happy path prints the full exact grouped output ending with Gap count: 0" {
  PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]

  # search-prs-title.json (buvis/claude-git-ferry#306, "Updated README")
  # matches no dependency pattern and must never reach the output; checked
  # separately below too, but a mismatch here would also break the exact
  # match.
  # Each line carries `class` as its last key.
  pr_101=$(jq -c '.[] | select(.number == 101) | . + {class: "bot"}' "$FIX/search-prs-renovate.json")
  pr_202=$(jq -c '.[] | select(.number == 202) | . + {class: "bot"}' "$FIX/search-prs-dependabot.json")
  pr_301=$(jq -c '.[] | select(.number == 301) | . + {class: "manual"}' "$FIX/search-prs-title.json")
  pr_302=$(jq -c '.[] | select(.number == 302) | . + {class: "manual"}' "$FIX/search-prs-title.json")
  pr_303=$(jq -c '.[] | select(.number == 303) | . + {class: "manual"}' "$FIX/search-prs-title.json")
  pr_304=$(jq -c '.[] | select(.number == 304) | . + {class: "manual"}' "$FIX/search-prs-title.json")
  pr_305=$(jq -c '.[] | select(.number == 305) | . + {class: "manual"}' "$FIX/search-prs-title.json")

  # group_by(.repository.nameWithOwner) sorts groups and (via the
  # unique_by dedupe feeding it) sorts each group's rows by PR number;
  # "acme/org-repo" sorts before "buvis/claude-git-ferry".
  expected=$(printf '%s\n' \
    "--- acme/org-repo ---" \
    "$pr_202" "$pr_302" "$pr_304" \
    "--- buvis/claude-git-ferry ---" \
    "$pr_101" "$pr_301" "$pr_303" "$pr_305" \
    "=== Gap count: 0 ===")

  [ "$output" = "$expected" ]
  # Below the limit (default 200, fixture rows far fewer) — no query is
  # truncated.
  [[ "$output" != *"(truncated:"* ]]
  # The trailing gap-count line is the LAST line of output, not merely
  # present somewhere in it.
  [ "${lines[${#lines[@]}-1]}" = "=== Gap count: 0 ===" ]
}

@test "list-dep-prs: a title-fixture PR not matching the dependency filter is absent from output" {
  # search-prs-title.json carries buvis/claude-git-ferry#306 ("Updated
  # README"), which the stub returns but the anchored jq filter
  # (^update<SPACE>, case-insensitive) must reject: "Updated" is not
  # "update " followed by a space.
  PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" != *"pull/306"* ]]

  # Human PRs that carry a pattern word, but not at the start of the title.
  # "Update README" is the control: it matches, so it must be the only one.
  stub_title_query '.[0] as $pr
    | ["Update README", "Fix speed bump bug", "Please update docs", "chore: tidy",
       "Improve security docs", "Revert chore(deps): x", "Revert fix(deps): x",
       "Document [security] prefix"]
    | to_entries | map($pr + {number: (600 + .key), title: .value})'
  run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(listed 'select(.author.login == "mallory") | .title')" = '"Update README"' ]
}

@test "list-dep-prs: renovate-author query returning an empty array omits its PR from output" {
  make_stub_path
  cat >"$STUB_BIN/gh" <<EOF
#!/usr/bin/env bash
set -euo pipefail
FIX="$FIX"
if [[ "\$1 \$2" == "api user/repos" ]]; then
  cat "\$FIX/user-repos.json"
  exit 0
fi
if [[ "\$1 \$2" == "search prs" ]]; then
  if [[ "\$*" == *"--author app/renovate"* ]]; then
    cat "\$FIX/search-prs-empty.json"
    exit 0
  elif [[ "\$*" == *"--author app/dependabot"* ]]; then
    cat "\$FIX/search-prs-dependabot.json"
    exit 0
  elif [[ "\$*" == *"--match title"* ]]; then
    cat "\$FIX/search-prs-title.json"
    exit 0
  fi
fi
echo "stub: unsupported: \$*" >&2
exit 1
EOF
  chmod +x "$STUB_BIN/gh"

  run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" != *"pull/101"* ]]
}

@test "list-dep-prs: a PR in both the dependabot and title fixtures is deduped to one appearance (exact URL)" {
  # search-prs-dependabot.json and search-prs-title.json both carry
  # acme/org-repo#202 (same repository.nameWithOwner + number) with the
  # exact same full URL.
  PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  count=$(printf '%s\n' "$output" | grep -Fc "https://github.com/acme/org-repo/pull/202")
  [ "$count" -eq 1 ]
}

@test "list-dep-prs: the same PR number in two different repos is not collapsed by dedupe" {
  # Dedupe keys on (repository.nameWithOwner, number), not number alone:
  # buvis/claude-git-ferry#202 and acme/org-repo#202 are distinct PRs and
  # must both appear, identified by their full (distinct) URLs.
  make_stub_path
  cat >"$STUB_BIN/gh" <<EOF
#!/usr/bin/env bash
set -euo pipefail
FIX="$FIX"
if [[ "\$1 \$2" == "api user/repos" ]]; then
  cat "\$FIX/user-repos.json"
  exit 0
fi
if [[ "\$1 \$2" == "search prs" ]]; then
  if [[ "\$*" == *"--author app/renovate"* ]]; then
    printf '%s' '[{"number":202,"title":"chore(deps): bump leftpad","author":{"login":"renovate[bot]"},"labels":[],"createdAt":"2026-11-08T10:00:00Z","url":"https://github.com/buvis/claude-git-ferry/pull/202","repository":{"nameWithOwner":"buvis/claude-git-ferry"}}]'
    exit 0
  elif [[ "\$*" == *"--author app/dependabot"* ]]; then
    cat "\$FIX/search-prs-dependabot.json"
    exit 0
  elif [[ "\$*" == *"--match title"* ]]; then
    printf '[]'
    exit 0
  fi
fi
echo "stub: unsupported: \$*" >&2
exit 1
EOF
  chmod +x "$STUB_BIN/gh"

  run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"https://github.com/buvis/claude-git-ferry/pull/202"* ]]
  [[ "$output" == *"https://github.com/acme/org-repo/pull/202"* ]]
}

@test "list-dep-prs: scope guard derived from the real gh api user/repos call drops a repo absent from the owner's actual repo list" {
  # acme is a real owner here (via acme/other-repo in the fixture below),
  # but acme/org-repo — the repo the search fixtures return PRs for — is
  # NOT in that owner's repo list, so every PR under it must be dropped
  # while buvis/claude-git-ferry's PRs still print. Derived entirely from
  # `gh api user/repos`, with no OWNERS_JSON/ALLOWED_REPOS_JSON env
  # override: the real script derives both from that call and would
  # overwrite any env override anyway.
  make_stub_path
  cat >"$STUB_BIN/gh" <<EOF
#!/usr/bin/env bash
set -euo pipefail
FIX="$FIX"
if [[ "\$1 \$2" == "api user/repos" ]]; then
  printf '%s\n' "\$*" >>"$TEST_TEMP_DIR/api-calls.log"
  cat "\$FIX/user-repos-scope-guard.json"
  exit 0
fi
if [[ "\$1 \$2" == "search prs" ]]; then
  if [[ "\$*" == *"--author app/renovate"* ]]; then
    cat "\$FIX/search-prs-renovate.json"
    exit 0
  elif [[ "\$*" == *"--author app/dependabot"* ]]; then
    cat "\$FIX/search-prs-dependabot.json"
    exit 0
  elif [[ "\$*" == *"--match title"* ]]; then
    cat "\$FIX/search-prs-title.json"
    exit 0
  fi
fi
echo "stub: unsupported: \$*" >&2
exit 1
EOF
  chmod +x "$STUB_BIN/gh"

  run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" != *"acme/org-repo"* ]]
  [[ "$output" != *"pull/202"* ]]
  [[ "$output" != *"pull/302"* ]]
  [[ "$output" != *"pull/304"* ]]
  [[ "$output" == *"--- buvis/claude-git-ferry ---"* ]]
  [[ "$output" == *"pull/101"* ]]

  # Without --paginate the guard would drop every repo past the first page.
  [[ "$(<"$TEST_TEMP_DIR/api-calls.log")" == *"--paginate"* ]]
}

@test "list-dep-prs: GIT_FERRY_DEP_PR_LIMIT at the renovate fixture's row count prints a truncated marker and the matching --limit" {
  # search-prs-renovate.json has exactly 1 row.
  GIT_FERRY_DEP_PR_LIMIT=1 GH_STUB_SEARCH_CALL_LOG="$TEST_TEMP_DIR/search-calls.log" \
    PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  # user-repos.json's two owners fit in one author-axis chunk, so the axis
  # still names its owner chunk like the title-keywords axis does.
  [[ "$output" == *"(truncated: renovate-author[owners: buvis,acme] query, limit 1)"* ]]
  [[ "$output" == *"(truncated: dependabot-author[owners: buvis,acme] query, limit 1)"* ]]
  [ -f "$TEST_TEMP_DIR/search-calls.log" ]
  grep -q -- "--limit 1" "$TEST_TEMP_DIR/search-calls.log"

  # search-prs-title.json has exactly 7 rows; the author fixtures have fewer.
  GIT_FERRY_DEP_PR_LIMIT=7 PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"(truncated: title-keywords[owners: buvis,acme] query, limit 7)"* ]]
  [[ "$output" != *"(truncated: renovate-author"* ]]
  [[ "$output" != *"(truncated: dependabot-author"* ]]
}

@test "list-dep-prs: a failed title-keywords query reports unavailable (named by owner chunk) and Gap count 1, other queries still print" {
  GH_STUB_SEARCH_TITLE_FAIL=1 PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  # Exact marker string per the design doc: the title-keywords axis names
  # its owner chunk, not a bare "title-keywords query".
  [[ "$output" == *"(unavailable: title-keywords[owners: buvis,acme] query)"* ]]
  [[ "$output" == *"=== Gap count: 1 ==="* ]]
  # renovate-author and dependabot-author queries still ran and printed.
  [[ "$output" == *"pull/101"* ]]
  [[ "$output" == *"pull/202"* ]]

  # Output that is not a JSON array is a failed query too, even at exit 0.
  for payload in 'not json' '{"message":"x"}'; do
    stub_query "--match title" "$payload"
    run --separate-stderr bash "$SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"(unavailable: title-keywords[owners: buvis,acme] query)"* ]]
    [[ "$output" == *"=== Gap count: 1 ==="* ]]
    [[ "$output" == *"pull/101"* ]]
    [[ "$output" == *"pull/202"* ]]
  done
}

@test "list-dep-prs: both author queries failing reports two unavailable markers, Gap count 2, title results still print" {
  GH_STUB_SEARCH_RENOVATE_FAIL=1 GH_STUB_SEARCH_DEPENDABOT_FAIL=1 \
    PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  # user-repos.json carries exactly two owners (buvis, acme), which fit in
  # one author-axis chunk, so the axis still names its owner chunk like the
  # title-keywords axis does.
  [[ "$output" == *"(unavailable: renovate-author[owners: buvis,acme] query)"* ]]
  [[ "$output" == *"(unavailable: dependabot-author[owners: buvis,acme] query)"* ]]
  [[ "$output" == *"=== Gap count: 2 ==="* ]]
  # title-keywords query is healthy; its matches still print.
  [[ "$output" == *"pull/301"* ]]
}

@test "list-dep-prs: seven owners split each author-axis query into owner-chunked calls within the operator budget" {
  make_stub_path
  call_log="$TEST_TEMP_DIR/search-calls.log"
  cat >"$STUB_BIN/gh" <<EOF
#!/usr/bin/env bash
set -euo pipefail
FIX="$FIX"
if [[ "\$1 \$2" == "api user/repos" ]]; then
  cat "\$FIX/user-repos-many-owners.json"
  exit 0
fi
if [[ "\$1 \$2" == "search prs" ]]; then
  printf '%s\n' "\$*" >>"$call_log"
  printf '[]'
  exit 0
fi
echo "stub: unsupported: \$*" >&2
exit 1
EOF
  chmod +x "$STUB_BIN/gh"

  run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ -f "$call_log" ]

  # Seven owners need two chunks per author axis (6 + 1): GitHub's 5-operator
  # limit means a single author query can carry at most 6 owners (N-1 ORs).
  renovate_calls=$(grep -c -- "--author app/renovate" "$call_log")
  dependabot_calls=$(grep -c -- "--author app/dependabot" "$call_log")
  [ "$renovate_calls" -eq 2 ]
  [ "$dependabot_calls" -eq 2 ]

  while IFS= read -r call; do
    max_owners=2
    if [[ "$call" == *"--author "* ]]; then max_owners=6; fi
    owner_count=$(grep -o -- "--owner" <<<"$call" | wc -l)
    [ "$owner_count" -le "$max_owners" ]
  done <"$call_log"

  # Title queries carry at most 2 owners each: 2 + 2 + 2 + 1.
  [ "$(grep -c -- "--match title" "$call_log")" -eq 4 ]

  # The chunks of each axis cover every owner exactly once.
  all_owners=$(printf -- '--owner o%s\n' 1 2 3 4 5 6 7)
  for axis in "--author app/renovate" "--author app/dependabot" "--match title"; do
    axis_owners=$(grep -- "$axis" "$call_log" | grep -o -- "--owner [^ ]*" | sort)
    [ "$axis_owners" = "$all_owners" ]
  done
}

@test "list-dep-prs: a PR with a null author does not abort the run and still matches by title" {
  make_stub_path
  cat >"$STUB_BIN/gh" <<EOF
#!/usr/bin/env bash
set -euo pipefail
FIX="$FIX"
if [[ "\$1 \$2" == "api user/repos" ]]; then
  cat "\$FIX/user-repos.json"
  exit 0
fi
if [[ "\$1 \$2" == "search prs" ]]; then
  if [[ "\$*" == *"--match title"* ]]; then
    cat "\$FIX/search-prs-null-author.json"
    exit 0
  fi
  printf '[]'
  exit 0
fi
echo "stub: unsupported: \$*" >&2
exit 1
EOF
  chmod +x "$STUB_BIN/gh"

  run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"pull/401"* ]]
  [ "$(listed 'select(.number == 401) | .class')" = '"manual"' ]
  [[ "$output" == *"=== Gap count: 0 ==="* ]]
}

@test "list-dep-prs: a non-bot author with a dependency title is classed manual" {
  GH_STUB_MANUAL_PRS=1 PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]

  # Output order: repository, then PR number.
  expected=$(jq -c 'sort_by(.repository.nameWithOwner, .number) | .[]
    | select(.title == "Update README" or .title == "[security] urgent"
        or .title == "Bump lodash from 4.17.20 to 4.17.21")
    | . + {class: "manual"}' "$FIX/prs-manual-authors.json")
  [ "$(wc -l <<<"$expected")" -eq 3 ]
  [ "$(listed 'select(.author.login == "mallory")')" = "$expected" ]
}

@test "list-dep-prs: a non-bot login returned by an author query is classed manual" {
  # The class comes from the login, not from the query that found the PR.
  # "Refactor parser" (#505) matches no title pattern, so it is not listed.
  non_bots=$(jq 'map(select(.author.login == "mallory" or .author.login == "renovate"))' "$FIX/prs-manual-authors.json")
  expected=$(printf '%s\n' '[502,"manual"]' '[504,"manual"]' '[501,"manual"]' '[503,"manual"]')
  for axis in "--author app/renovate" "--author app/dependabot"; do
    stub_query "$axis" "$non_bots"
    run --separate-stderr bash "$SCRIPT"
    [ "$status" -eq 0 ]
    [ "$(listed 'select(.number > 500) | [.number, .class]')" = "$expected" ]
  done
}

@test "list-dep-prs: a renovate login without the bot marker is classed manual" {
  GH_STUB_MANUAL_PRS=1 PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]

  # The fixture marks this author "is_bot": true, which must not count.
  # "Refactor parser" matches neither the bot list nor a title pattern.
  expected=$(jq -c '.[] | select(.title == "Update parser") | . + {class: "manual"}' "$FIX/prs-manual-authors.json")
  [ -n "$expected" ]
  [ "$(listed 'select(.author.login == "renovate")')" = "$expected" ]

  # Other logins that only resemble a listed bot get the same treatment.
  for login in "dependabot" "app/renovate-fork" "xdependabot[bot]" \
    "renovatefan" "dependabot-evil" "renovate[bot]x" "renovate-x[bot]"; do
    stub_title_query "map(select(.author.login == \"renovate\") | .author.login = \"$login\")"
    run --separate-stderr bash "$SCRIPT"
    [ "$status" -eq 0 ]
    [ "$(listed "select(.author.login == \"$login\") | [.title, .class]")" = '["Update parser","manual"]' ]
  done
}

@test "list-dep-prs: the four bot logins are classed bot" {
  GH_STUB_MANUAL_PRS=1 PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]

  # Output order: repository, then PR number.
  expected=$(printf '%s\n' \
    '["renovate[bot]","bot"]' '["dependabot[bot]","bot"]' \
    '["app/renovate","bot"]' '["app/dependabot","bot"]')
  [ "$(listed 'select(.title == "chore(deps): update x") | [.author.login, .class]')" = "$expected" ]

  # A bot login is enough on its own: the title need not match a pattern.
  stub_title_query 'map(select(.title == "chore(deps): update x") | .title = "Refactor parser")'
  run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(listed 'select(.title == "Refactor parser") | [.author.login, .class]')" = "$expected" ]
}

@test "list-dep-prs: the script header notes that search results can be seconds-stale" {
  grep -qi "stale" "$SCRIPT"
}

@test "list-dep-prs: every search query failing (both authors and every title chunk) exits 1" {
  GH_STUB_SEARCH_RENOVATE_FAIL=1 GH_STUB_SEARCH_DEPENDABOT_FAIL=1 GH_STUB_SEARCH_TITLE_FAIL=1 \
    PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 1 ]
}

@test "list-dep-prs: every search prs call carries the owner, state, archived, limit and json flags, exactly 3 calls" {
  GH_STUB_SEARCH_CALL_LOG="$TEST_TEMP_DIR/search-calls.log" \
    PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ -f "$TEST_TEMP_DIR/search-calls.log" ]
  # user-repos.json carries exactly two owners (buvis, acme): 2
  # author-scoped queries + 1 title-keywords chunk (both owners fit in one
  # chunk of size 2) = exactly 3 calls, not "at least 3".
  call_count=$(wc -l <"$TEST_TEMP_DIR/search-calls.log")
  [ "$call_count" -eq 3 ]
  while IFS= read -r call; do
    [[ "$call" == *"--owner buvis"* ]]
    [[ "$call" == *"--owner acme"* ]]
    [[ "$call" == *"--archived=false"* ]]
    [[ "$call" == *"--state open"* ]]
    [[ "$call" == *"--limit 200"* ]]
    [[ "$call" == *"--json number,title,author,labels,createdAt,url,repository"* ]]
  done <"$TEST_TEMP_DIR/search-calls.log"
}

@test "list-dep-prs: the title query's search terms and OR operators reach gh as separate, exact argv elements in order" {
  # A bespoke stub (not the shared fixture-backed one) so argv can be
  # inspected element-by-element, which a space-joined "$*" log cannot
  # distinguish from one pre-joined "a OR b" string.
  make_stub_path
  argv_log="$TEST_TEMP_DIR/title-argv.log"
  cat >"$STUB_BIN/gh" <<EOF
#!/usr/bin/env bash
if [[ "\$1 \$2" == "api user/repos" ]]; then
  printf '%s' '[{"full_name":"buvis/claude-git-ferry","owner":{"login":"buvis"}},{"full_name":"acme/org-repo","owner":{"login":"acme"}}]'
  exit 0
fi
if [[ "\$1 \$2" == "search prs" ]]; then
  if [[ "\$*" == *"--match title"* ]]; then
    for arg in "\$@"; do
      printf '%s\n' "\$arg" >>"$argv_log"
    done
    printf -- '---\n' >>"$argv_log"
  fi
  printf '[]'
  exit 0
fi
echo "stub: unsupported: \$*" >&2
exit 1
EOF
  chmod +x "$STUB_BIN/gh"

  run --separate-stderr bash "$SCRIPT"
  [ -f "$argv_log" ]
  # The exact token sequence — 5 terms, 4 ORs, each its own argv element —
  # not merely "at least one OR" anywhere in the log.
  expected_block=$(printf '%s\n' "chore(deps)" "OR" "fix(deps)" "OR" "bump" "OR" "update" "OR" "[security]")
  log_content="$(cat "$argv_log")"
  [[ "$log_content" == *"$expected_block"* ]]
}

@test "list-dep-prs: failed repo enumeration exits 1 with a message" {
  # A bad token or a rate limit makes `gh api` exit non-zero; `set -e` must
  # not swallow that silently.
  GH_STUB_EXIT=1 PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [ "$stderr" = "gh api user/repos failed; run 'gh auth status'" ]
}

@test "list-dep-prs: empty owner list exits 1 with the no-repos message" {
  # `gh api user/repos --paginate` must exit 0 with an empty-array payload:
  # a non-zero exit takes the enumeration-failed branch instead, which the
  # previous test already covers.
  make_stub_path
  cat >"$STUB_BIN/gh" <<'EOF'
#!/usr/bin/env bash
if [[ "$1 $2" == "api user/repos" ]]; then
  query=""
  for ((i = 1; i <= $#; i++)); do
    case "${!i}" in
      -q | --jq)
        j=$((i + 1))
        query="${!j:-}"
        ;;
    esac
  done
  if [[ -n "$query" ]]; then
    printf '[]' | jq -r "$query"
  else
    printf '[]'
  fi
  exit 0
fi
echo "stub: unsupported: $*" >&2
exit 1
EOF
  chmod +x "$STUB_BIN/gh"

  run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$stderr" == *"No repos found or gh not authenticated"* ]]
}
