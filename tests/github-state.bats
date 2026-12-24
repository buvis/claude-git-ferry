#!/usr/bin/env bats
# Characterizes skills/catchup/scripts/github-state.sh — prerequisite failures
# and the populated path. Never calls real GitHub: a PATH-shadowing gh stub
# (tests/helpers/stubs/gh) returns fixture data.

load helpers/common

SCRIPT="$BATS_TEST_DIRNAME/../skills/catchup/scripts/github-state.sh"
STUBS="$BATS_TEST_DIRNAME/helpers/stubs"

@test "github-state: missing gh exits 1 with CLI-not-installed error" {
  # Resolve bash now (normal PATH), then run with an empty PATH so `command -v
  # gh` fails. The script exits at the gh check before any external binary.
  bash_bin="$(command -v bash)"
  mkdir -p "$TEST_TEMP_DIR/empty"
  PATH="$TEST_TEMP_DIR/empty" run "$bash_bin" "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"ERROR: gh CLI not installed"* ]]
}

@test "github-state: unauthenticated gh exits 1 with auth error" {
  GH_STUB_EXIT=1 PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"ERROR: gh not authenticated (run 'gh auth login')"* ]]
}

@test "github-state: not a GitHub repo exits 1 with repo error" {
  GH_STUB_REPO_FAIL=1 PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"ERROR: not a GitHub repository"* ]]
}

@test "github-state: populated repo renders all sections" {
  PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"=== GitHub State for buvis/claude-git-ferry ==="* ]]
  [[ "$output" == *"=== Open Issues ==="* ]]
  [[ "$output" == *"=== Open Pull Requests ==="* ]]
  [[ "$output" == *"=== Active Branches"* ]]
  [[ "$output" == *"=== Releases ==="* ]]
  [[ "$output" == *"=== Failed Workflow Runs ==="* ]]
}

@test "github-state: populated repo renders fixture issue #42 and PR #101" {
  PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  # Issue #42 appears in the Recent Issues section
  [[ "$output" == *"### #42 Sample open issue"* ]]
  # PR #101 appears in the Open Pull Requests section
  [[ "$output" == *"#101 chore(deps): bump actions/checkout from 3 to 4"* ]]
}

@test "github-state: populated repo renders release v0.2.1" {
  PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"v0.2.1 (published: 2026-05-15"* ]]
}

@test "github-state: active-branch age filter includes recent branch and excludes old branch" {
  # Point a remote ref at HEAD (committed during setup, committerdate is today —
  # well within the 14-day window).
  head_sha=$(git -C "$TEST_TEMP_DIR" rev-parse HEAD)
  git -C "$TEST_TEMP_DIR" update-ref refs/remotes/origin/active-branch "$head_sha"

  # Create a commit with a committer date 30 days in the past so it falls outside
  # the 14-day window, then point a remote ref at it.
  old_date="$(date -v-30d "+%Y-%m-%dT%H:%M:%S" 2>/dev/null || date -d "30 days ago" "+%Y-%m-%dT%H:%M:%S")"
  GIT_COMMITTER_DATE="$old_date" GIT_AUTHOR_DATE="$old_date" \
    git -C "$TEST_TEMP_DIR" commit --allow-empty -q -m "old commit"
  old_sha=$(git -C "$TEST_TEMP_DIR" rev-parse HEAD)
  git -C "$TEST_TEMP_DIR" update-ref refs/remotes/origin/old-branch "$old_sha"

  # Restore master to the original commit so CURRENT_BRANCH stays on master.
  git -C "$TEST_TEMP_DIR" reset -q --hard "$head_sha"

  PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  # The recent branch must appear in the Active Branches section (L76)
  [[ "$output" == *"origin/active-branch"* ]]
  # The old branch must not appear (filtered out by the 14-day cutoff, L75)
  [[ "$output" != *"origin/old-branch"* ]]
}

@test "github-state: no open PRs prints (none) in the pull requests section" {
  GH_STUB_NO_PRS=1 PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"=== Open Pull Requests ==="* ]]
  [[ "$output" == *"(none)"* ]]
}

@test "github-state: no releases prints 'No releases found'" {
  GH_STUB_NO_RELEASES=1 PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"=== Releases ==="* ]]
  [[ "$output" == *"No releases found"* ]]
}

@test "github-state: non-master branch with no failures prints (none) for branch" {
  # Check out a non-master branch without GH_STUB_BRANCH_FAIL so runs.json (empty
  # array) is returned, making BRANCH_FAIL_IDS empty (L141-143 branch).
  git -C "$TEST_TEMP_DIR" checkout -q -b feature/empty-ci

  PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"--- feature/empty-ci failures ---"* ]]
  [[ "$output" == *"(none)"* ]]
}

@test "github-state: main-default repo reports unreleased count against main" {
  git -C "$TEST_TEMP_DIR" update-ref refs/remotes/origin/main "$(git -C "$TEST_TEMP_DIR" rev-parse HEAD)"

  GH_STUB_DEFAULT_BRANCH=main PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Unreleased commits on main since v0.2.1:"* ]]
}

@test "github-state: main-default repo renders main failures header" {
  GH_STUB_DEFAULT_BRANCH=main PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"--- main failures ---"* ]]
}

@test "github-state: current-branch guard compares against detected default, not literal master" {
  # setup() already leaves the current branch literally named "master"; with
  # the detected default forced to "main", the guard must still treat
  # "master" as a non-default branch and run the per-branch failures block
  # for it (a distinct section from the top default-branch failures block,
  # which itself now reads "--- main failures ---" per the prior test),
  # proving the guard no longer hardcodes master.
  GH_STUB_DEFAULT_BRANCH=main PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"--- main failures ---"* ]]
  count=$(grep -c -- "--- master failures ---" <<< "$output")
  [ "$count" -eq 1 ]
}

@test "github-state: non-master branch failure block renders run list and error-log header" {
  # Check out a non-master branch so CURRENT_BRANCH != master, triggering L124-145.
  git -C "$TEST_TEMP_DIR" checkout -q -b feature/add-tests

  GH_STUB_BRANCH_FAIL=1 PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  # Section header for the current branch (L125)
  [[ "$output" == *"--- feature/add-tests failures ---"* ]]
  # A block runs from the branch header to the latest-runs section.
  branch_block=$(awk '$0 == "--- feature/add-tests failures ---" {f=1} $0 == "--- Latest workflow runs ---" {f=0} f' <<< "$output")
  # Whole-line match: a name with spaces must not shift the date and commit.
  grep -qxF -- "Run 9001: Lint and Test — 2026-06-08 commit:abc12345" <<< "$branch_block"
  grep -qxF -- "--- Error log for most recent feature/add-tests failure (run 9001) ---" <<< "$branch_block"
  # The per-job loop runs for the branch failure too.
  grep -qxF -- "--- job: test ---" <<< "$branch_block"
}

@test "github-state: detached HEAD prints detached and skips the branch failures block" {
  # grep and [ ] rather than bare [[ ]]: bash 3.2 ignores a failing [[ ]] that
  # is not the last command of a test.
  # Control: an attached branch, even one with "detached" in its name, still
  # reports its own name and gets its own failures block.
  git -C "$TEST_TEMP_DIR" checkout -q -b feature/detached-head
  PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  grep -qx -- "Current branch: feature/detached-head" <<< "$output"
  grep -q -- "--- feature/detached-head failures ---" <<< "$output"

  git -C "$TEST_TEMP_DIR" checkout -q --detach HEAD
  PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  grep -qx -- "Current branch: detached" <<< "$output"
  # The default-branch block is the only failures header left.
  grep -q -- "--- main failures ---" <<< "$output"
  [ "$(grep -c -- "failures ---" <<< "$output")" -eq 1 ]
  [ "$(grep -c -- "---  failures ---" <<< "$output")" -eq 0 ]
}

@test "github-state: workflow name with spaces renders whole" {
  # The current-branch block has its own whole-line check in "non-master branch
  # failure block".
  GH_STUB_MASTER_FAIL=1 GH_STUB_DEFAULT_BRANCH=master PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  grep -qx -- "--- master failures ---" <<< "$output"
  # Whole-line match: a name cut at its first space, or shifted date and commit
  # fields, must not pass.
  [ "$(grep -cxF -- "Run 9101: Build and Test — 2026-12-09 commit:abc12345" <<< "$output")" -eq 1 ]
}

@test "github-state: multi-job failure prints an error excerpt per failed job" {
  export GH_STUB_LOG="$TEST_TEMP_DIR/gh-calls.log"
  GH_STUB_MASTER_FAIL=1 GH_STUB_DEFAULT_BRANCH=master PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  # One header per failed job, none for the successful "build" job.
  [ "$(grep -cxF -- "--- job: lint ---" <<< "$output")" -eq 1 ]
  [ "$(grep -cxF -- "--- job: test (ubuntu-latest) ---" <<< "$output")" -eq 1 ]
  [ "$(grep -c -- "--- job: " <<< "$output")" -eq 2 ]

  # A block runs from its header to the next section header.
  lint_block=$(awk '$0 == "--- job: lint ---" {f=1; next} /^(---|===) / {f=0} f' <<< "$output")
  test_block=$(awk '$0 == "--- job: test (ubuntu-latest) ---" {f=1; next} /^(---|===) / {f=0} f' <<< "$output")

  # Each block holds its own error line and the line before it, not the other's.
  grep -qF -- "##[error] job 5001 failed: exit code 1" <<< "$lint_block"
  grep -qF -- "job 5001: running step" <<< "$lint_block"
  [ "$(grep -c -- "job 5002" <<< "$lint_block")" -eq 0 ]
  grep -qF -- "##[error] job 5002 failed: exit code 1" <<< "$test_block"
  grep -qF -- "job 5002: running step" <<< "$test_block"
  [ "$(grep -c -- "job 5001" <<< "$test_block")" -eq 0 ]

  # Each job log is requested from the detected repo; the passing job's is not.
  grep -F -- "--job 5001" "$GH_STUB_LOG" | grep -qF -- "--repo buvis/claude-git-ferry"
  grep -F -- "--job 5002" "$GH_STUB_LOG" | grep -qF -- "--repo buvis/claude-git-ferry"
  [ "$(grep -c -- "--job 5003" "$GH_STUB_LOG")" -eq 0 ]
}

@test "github-state: failed run with no failed job says so" {
  GH_STUB_NO_FAILED_JOBS=1 GH_STUB_MASTER_FAIL=1 GH_STUB_DEFAULT_BRANCH=master PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  grep -qxF -- "(no failed jobs listed)" <<< "$output"
}

@test "github-state: origin/HEAD is not listed as an active branch" {
  head_sha=$(git -C "$TEST_TEMP_DIR" rev-parse HEAD)
  git -C "$TEST_TEMP_DIR" update-ref refs/remotes/origin/active-branch "$head_sha"
  git -C "$TEST_TEMP_DIR" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/active-branch
  # A real branch whose name merely starts with HEAD must stay listed.
  git -C "$TEST_TEMP_DIR" update-ref refs/remotes/origin/HEAD-notes "$head_sha"

  PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  grep -q -- "^  origin/active-branch (" <<< "$output"
  grep -q -- "^  origin/HEAD-notes (" <<< "$output"
  # git shortens refs/remotes/origin/HEAD to plain "origin".
  [ "$(grep -c -- "^  origin (" <<< "$output")" -eq 0 ]
}

@test "github-state: empty review decision and conclusion print fallback words" {
  # Control: a set review decision is reported as is, without the fallback.
  PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  grep -q -- "REVIEW_REQUIRED" <<< "$output"
  [ "$(grep -c -- "review: none required" <<< "$output")" -eq 0 ]

  GH_STUB_EMPTY_REVIEW=1 PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  grep -q -- "^review: none required," <<< "$output"

  # A block runs from its header to the next section header.
  runs_block=$(awk 'tolower($0) ~ /latest workflow runs/ {f=1; next} /^(---|===) / {f=0} f' <<< "$output")
  grep -q -- "/running" <<< "$runs_block"
  [ "$(grep -c -- "/ (" <<< "$runs_block")" -eq 0 ]
}

@test "github-state: every gh call after repo detection passes --repo" {
  export GH_STUB_LOG="$TEST_TEMP_DIR/gh-calls.log"
  # A non-default branch with failures on both branches reaches every call site.
  git -C "$TEST_TEMP_DIR" checkout -q -b feature/add-tests
  # Wrap the stub so the detected repo name can vary: a hardcoded --repo value
  # must not pass.
  make_stub_path
  cat > "$STUB_BIN/gh" <<EOF
#!/usr/bin/env bash
if [ "\$1 \$2" = "repo view" ]; then
  "$STUBS/gh" "\$@" | sed "s|buvis/claude-git-ferry|\$STUB_REPO_NAME|g"
else
  exec "$STUBS/gh" "\$@"
fi
EOF
  chmod +x "$STUB_BIN/gh"

  for repo in acme/widget buvis/claude-git-ferry; do
    : > "$GH_STUB_LOG"
    STUB_REPO_NAME="$repo" GH_STUB_MASTER_FAIL=1 GH_STUB_BRANCH_FAIL=1 GH_STUB_DEFAULT_BRANCH=master run bash "$SCRIPT"
    [ "$status" -eq 0 ]
    grep -qxF -- "=== GitHub State for $repo ===" <<< "$output"

    # Guard against passing vacuously: each kind of call was logged.
    for call in "issue list" "pr list" "pr view" "release list" "run list" "run view"; do
      grep -q -- "^$call " "$GH_STUB_LOG"
    done

    offenders=$(grep -vE -- "^(repo view|auth status)( |$)" "$GH_STUB_LOG" | grep -vE -- "--repo $repo( |$)" || true)
    echo "gh calls without --repo $repo:"
    echo "$offenders"
    [ -z "$offenders" ]
  done
}

@test "github-state: every issue and pr list call asks for open items" {
  export GH_STUB_LOG="$TEST_TEMP_DIR/gh-calls.log"
  PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  # Four issue lists and one pr list; an empty log must not pass.
  [ "$(grep -cE -- "^(issue|pr) list " "$GH_STUB_LOG")" -eq 5 ]
  [ "$(grep -E -- "^(issue|pr) list " "$GH_STUB_LOG" | grep -cE -- "--state open( |$)")" -eq 5 ]
}

@test "github-state: master failure query asks for failure status on master" {
  export GH_STUB_LOG="$TEST_TEMP_DIR/gh-calls.log"
  GH_STUB_DEFAULT_BRANCH=master PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  query=$(grep -E -- "^run list .*--branch master( |$)" "$GH_STUB_LOG")
  [ "$(grep -cE -- "--status failure( |$)" <<< "$query")" -eq 1 ]
}

# Wraps the gh stub so a test picks the failed-job list (STUB_JOBS) and the log
# every job returns (STUB_JOB_LOG). Every other call reaches the real stub.
wrap_run_view() {
  make_stub_path
  printf '%s\n' \
    '#!/usr/bin/env bash' \
    'case "$1 $2 $3" in' \
    '  "run view --job") printf "%s\n" "$STUB_JOB_LOG" ;;' \
    '  "run view "*) printf "%s\n" "$STUB_JOBS" ;;' \
    '  *) exec "$STUB_REAL_GH" "$@" ;;' \
    'esac' > "$STUB_BIN/gh"
  chmod +x "$STUB_BIN/gh"
  export STUB_REAL_GH="$STUBS/gh"
}

@test "github-state: at most 3 failed jobs get logs" {
  wrap_run_view
  export STUB_JOBS=$'1 one\n2 two\n3 three\n4 four\n5 five'
  export STUB_JOB_LOG="##[error] boom"
  GH_STUB_MASTER_FAIL=1 GH_STUB_DEFAULT_BRANCH=master run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(grep -c -- "^--- job: " <<< "$output")" -eq 3 ]
  grep -qxF -- "--- job: one ---" <<< "$output"
  grep -qxF -- "--- job: two ---" <<< "$output"
  grep -qxF -- "--- job: three ---" <<< "$output"
}

@test "github-state: failed job-list fetch says so and the report continues" {
  GH_STUB_JOBS_FAIL=1 GH_STUB_MASTER_FAIL=1 GH_STUB_DEFAULT_BRANCH=master PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(grep -cxF -- "(could not fetch logs)" <<< "$output")" -eq 1 ]
  grep -qxF -- "--- Latest workflow runs ---" <<< "$output"
}

@test "github-state: failed job-log fetch says so under each job and the report continues" {
  GH_STUB_LOG_FAILED_FAIL=1 GH_STUB_MASTER_FAIL=1 GH_STUB_DEFAULT_BRANCH=master PATH="$STUBS:$PATH" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  # A block runs from its header to the next section header.
  lint_block=$(awk '$0 == "--- job: lint ---" {f=1; next} /^(---|===) / {f=0} f' <<< "$output")
  test_block=$(awk '$0 == "--- job: test (ubuntu-latest) ---" {f=1; next} /^(---|===) / {f=0} f' <<< "$output")
  grep -qxF -- "(could not fetch logs)" <<< "$lint_block"
  grep -qxF -- "(could not fetch logs)" <<< "$test_block"
  grep -qxF -- "--- Latest workflow runs ---" <<< "$output"
}

@test "github-state: job log without an error marker prints only its last 100 lines" {
  wrap_run_view
  export STUB_JOBS="1 one"
  STUB_JOB_LOG=$(awk 'BEGIN { for (i = 1; i <= 150; i++) print "log line " i }')
  export STUB_JOB_LOG
  GH_STUB_MASTER_FAIL=1 GH_STUB_DEFAULT_BRANCH=master run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(grep -c -- "^log line " <<< "$output")" -eq 100 ]
  grep -qxF -- "log line 51" <<< "$output"
  grep -qxF -- "log line 150" <<< "$output"
}
