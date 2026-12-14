#!/usr/bin/env bats
# Pins the NEW contract for skills/review-deps-prs/scripts/list-dep-prs.sh —
# written BEFORE the script is rewritten to call `gh search prs` instead of
# `gh pr list`. These cases are expected to be RED against the current
# script: it has no owner flags, no search-prs calls, no scope guard, no
# dedupe and no gap-count trailer.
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
#          "scope guard drops a PR outside ALLOWED_REPOS_JSON" case covers
#          the analogous "some repos never show a section" behavior under
#          the new mechanism.
#   - "populated repo lists the dependency PR under a repo header"
#       -> "happy path: renovate-author query PR appears once ..." below.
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

@test "list-dep-prs: happy path renovate-author query PR appears once under its repo header with Gap count 0" {
  PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"--- buvis/claude-git-ferry ---"* ]]
  # exactly one occurrence of the renovate fixture's PR URL
  count=$(printf '%s\n' "$output" | grep -c "pull/101")
  [ "$count" -eq 1 ]
  [[ "$output" == *"=== Gap count: 0 ==="* ]]
}

@test "list-dep-prs: a PR in both the dependabot and title fixtures is deduped to one appearance" {
  # search-prs-dependabot.json and search-prs-title.json both carry
  # acme/org-repo#202 (same repository.nameWithOwner + number).
  PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  count=$(printf '%s\n' "$output" | grep -c "pull/202")
  [ "$count" -eq 1 ]
}

@test "list-dep-prs: scope guard drops a PR whose repo is absent from ALLOWED_REPOS_JSON" {
  # acme is a known owner (OWNERS_JSON), but ALLOWED_REPOS_JSON here omits
  # acme/org-repo, so every PR under that repo must be dropped while
  # buvis/claude-git-ferry's PRs still print.
  OWNERS_JSON='["buvis","acme"]' \
    ALLOWED_REPOS_JSON='["buvis/claude-git-ferry"]' \
    PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" != *"acme/org-repo"* ]]
  [[ "$output" != *"pull/202"* ]]
  [[ "$output" != *"pull/302"* ]]
  [[ "$output" != *"pull/304"* ]]
  [[ "$output" == *"--- buvis/claude-git-ferry ---"* ]]
  [[ "$output" == *"pull/101"* ]]
}

@test "list-dep-prs: GIT_FERRY_DEP_PR_LIMIT at the renovate fixture's row count prints a truncated marker" {
  # search-prs-renovate.json has exactly 1 row.
  GIT_FERRY_DEP_PR_LIMIT=1 PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"(truncated: renovate-author query, limit 1)"* ]]
}

@test "list-dep-prs: a failed title-keywords query reports unavailable and Gap count 1, other queries still print" {
  GH_STUB_SEARCH_TITLE_FAIL=1 PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"(unavailable: title-keywords query)"* ]]
  [[ "$output" == *"=== Gap count: 1 ==="* ]]
  # renovate-author and dependabot-author queries still ran and printed.
  [[ "$output" == *"pull/101"* ]]
  [[ "$output" == *"pull/202"* ]]
}

@test "list-dep-prs: every search prs call carries one --owner per fixture owner and --archived=false" {
  GH_STUB_SEARCH_CALL_LOG="$TEST_TEMP_DIR/search-calls.log" \
    PATH="$STUBS:$PATH" run --separate-stderr bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ -f "$TEST_TEMP_DIR/search-calls.log" ]
  # user-repos.json carries two owners: buvis and acme.
  call_count=$(wc -l <"$TEST_TEMP_DIR/search-calls.log")
  [ "$call_count" -ge 3 ]
  while IFS= read -r call; do
    [[ "$call" == *"--owner buvis"* ]]
    [[ "$call" == *"--owner acme"* ]]
    [[ "$call" == *"--archived=false"* ]]
  done <"$TEST_TEMP_DIR/search-calls.log"
}

@test "list-dep-prs: the title query's OR tokens reach gh as separate argv elements" {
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
  # "OR" must appear as its own line (its own argv element), not merely as
  # a substring inside a larger joined token.
  run grep -cx "OR" "$argv_log"
  [ "$status" -eq 0 ]
  [ "$output" -ge 1 ]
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
