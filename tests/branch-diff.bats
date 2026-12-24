#!/usr/bin/env bats
# Characterizes skills/catchup/scripts/branch-diff.sh — current observable behavior.

load helpers/common

SCRIPT="$BATS_TEST_DIRNAME/../skills/catchup/scripts/branch-diff.sh"

@test "branch-diff: on master prints SKIP and exits 0" {
  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"SKIP: On base branch (master), no branch diff needed"* ]]
}

@test "branch-diff: feature branch prints info, stats, log, and diff sections" {
  git checkout -q -b feature
  echo "change" > file.txt
  git add file.txt
  git commit -q -m "feature change"

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"=== Branch Info ==="* ]]
  [[ "$output" == *"=== Changed Files ==="* ]]
  [[ "$output" == *"=== Diff Stats ==="* ]]
  [[ "$output" == *"=== Commit History ==="* ]]
  [[ "$output" == *"=== Full Diff ==="* ]]
}

@test "branch-diff: detached HEAD prints SKIP and exits 0" {
  sha="$(git rev-parse HEAD)"
  git checkout -q "$sha"

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"SKIP: Detached HEAD state (commit "* ]]
}

@test "branch-diff: missing master base exits 1 with ERROR" {
  git checkout -q -b feature
  git branch -D master

  run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"ERROR: Cannot find master branch"* ]]
}

@test "branch-diff: on main-default repo's main branch prints SKIP" {
  git branch -M main

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"SKIP: On base branch (main), no branch diff needed"* ]]
}

@test "branch-diff: main-default feature branch produces a diff" {
  git branch -M main
  git checkout -q -b feature
  echo "change" > file.txt
  git add file.txt
  git commit -q -m "feature change"

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Base branch:    main"* ]]
  [[ "$output" == *"=== Full Diff ==="* ]]
}

@test "branch-diff: no merge base between HEAD and base exits 1 with ERROR" {
  # Build an unrelated-history "feature" branch (--orphan) off the same repo,
  # so git merge-base finds no common ancestor with master.
  git checkout -q --orphan feature
  git rm -qrf . >/dev/null 2>&1 || true
  echo "unrelated" > unrelated.txt
  git add unrelated.txt
  git commit -q -m "unrelated history"

  run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"ERROR: no merge base with"* ]]
}

@test "branch-diff: dead origin remote prints WARN but still completes" {
  # Set up a real remote, fetch once (so an origin/master tracking ref
  # exists locally), then remove the remote repo so the base is "stale but
  # cached" — the exact state the WARN is meant to surface.
  remote="$TEST_TEMP_DIR/remote"
  git clone -q --bare . "$remote"
  git remote add origin "$remote"
  git fetch -q origin

  git checkout -q -b feature
  echo "change" > file.txt
  git add file.txt
  git commit -q -m "feature change"

  rm -rf "$remote"

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"WARN: fetch failed, base"* ]]
  [[ "$output" == *"=== Full Diff ==="* ]]
}

@test "branch-diff: no-remote repo prints no Fetching latest line" {
  git checkout -q -b feature
  echo "change" > file.txt
  git add file.txt
  git commit -q -m "feature change"

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" != *"Fetching latest"* ]]
}

# Commit FILE with COUNT distinct lines on the current branch.
commit_lines() {
  seq -f "content of line number %05.0f in $1" 1 "$2" > "$1"
  git add "$1"
  git commit -q -m "write $1"
}

# Print the body of section NAME from $output. Full Diff is the last section,
# so its body runs to the end of the output.
section() {
  awk -v name="$1" '
    $0 == "=== " name " ===" { inside = 1; next }
    inside && name != "Full Diff" && /^=== .* ===$/ { exit }
    inside { print }
  ' <<< "$output"
}

omitted_marker() {
  echo "FULL_DIFF_OMITTED: $1 changed lines exceed BRANCH_DIFF_MAX_LINES=$2; read the diffs of the files you need"
}

@test "branch-diff: branch over the line limit omits the full diff and prints the marker" {
  unset BRANCH_DIFF_MAX_LINES
  git checkout -q -b feature
  commit_lines big.txt 5000

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Full Diff")" = "$(omitted_marker 5000 4000)" ]
  [ "$(printf '%s' "$output" | wc -c)" -lt 100000 ]
  [ "$(section "Changed Files")" = "big.txt" ]
  [ "$(section "Diff Stats")" = "$(git diff master..HEAD --stat)" ]
  [ "$(section "Commit History")" = "$(git log master..HEAD --oneline)" ]
}

@test "branch-diff: branch under the line limit still prints the full diff" {
  unset BRANCH_DIFF_MAX_LINES
  git checkout -q -b feature
  commit_lines first.txt 3
  commit_lines second.txt 5

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Full Diff")" = "$(git diff master..HEAD)" ]
  [ "$(section "Changed Files")" = $'first.txt\nsecond.txt' ]
  [ "$(section "Diff Stats")" = "$(git diff master..HEAD --stat)" ]
  [ "$(section "Commit History")" = "$(git log master..HEAD --oneline)" ]
}

@test "branch-diff: BRANCH_DIFF_MAX_LINES lowers the limit" {
  git checkout -q -b feature
  commit_lines small.txt 20

  run env BRANCH_DIFF_MAX_LINES=10 bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Full Diff")" = "$(omitted_marker 20 10)" ]

  run env BRANCH_DIFF_MAX_LINES=19 bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Full Diff")" = "$(omitted_marker 20 19)" ]

  run env BRANCH_DIFF_MAX_LINES=20 bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Full Diff")" = "$(git diff master..HEAD)" ]
}

@test "branch-diff: default limit prints 4000 changed lines and omits 4001" {
  unset BRANCH_DIFF_MAX_LINES
  git checkout -q -b feature
  commit_lines big.txt 4000

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Full Diff")" = "$(git diff master..HEAD)" ]

  commit_lines extra.txt 1

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Full Diff")" = "$(omitted_marker 4001 4000)" ]

  # The variable raises the limit too.
  run env BRANCH_DIFF_MAX_LINES=4001 bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Full Diff")" = "$(git diff master..HEAD)" ]
}

@test "branch-diff: a non-integer BRANCH_DIFF_MAX_LINES warns and keeps the default guard" {
  git checkout -q -b feature
  commit_lines big.txt 4001

  run env BRANCH_DIFF_MAX_LINES=4k bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"WARN: BRANCH_DIFF_MAX_LINES=4k is not a whole number, using 4000"* ]]
  [ "$(section "Full Diff" | tail -n 1)" = "$(omitted_marker 4001 4000)" ]
}

@test "branch-diff: changed lines are additions plus deletions since the fork point" {
  commit_lines old.txt 5
  fork="$(git rev-parse HEAD)"
  git checkout -q -b feature
  git rm -q old.txt
  git commit -q -m "remove old.txt"
  commit_lines new.txt 7

  # Commits on master after the fork do not count.
  git checkout -q master
  commit_lines later.txt 30
  git checkout -q feature

  run env BRANCH_DIFF_MAX_LINES=11 bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Full Diff")" = "$(omitted_marker 12 11)" ]
  [ "$(section "Changed Files")" = "$(git diff "$fork"..HEAD --name-only)" ]
  [ "$(section "Diff Stats")" = "$(git diff "$fork"..HEAD --stat)" ]

  run env BRANCH_DIFF_MAX_LINES=12 bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Full Diff")" = "$(git diff "$fork"..HEAD)" ]
}

@test "branch-diff: binary files count as 0 changed lines" {
  git checkout -q -b feature
  printf 'a\0b\nc\0d\n' > 9.bin
  git add 9.bin
  git commit -q -m "add binary"

  run env BRANCH_DIFF_MAX_LINES=0 bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Full Diff")" = "$(git diff master..HEAD)" ]

  commit_lines text.txt 3

  run env BRANCH_DIFF_MAX_LINES=2 bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Full Diff")" = "$(omitted_marker 3 2)" ]
}

@test "branch-diff: branch without commits has an empty full diff and no marker" {
  git checkout -q -b feature

  run env BRANCH_DIFF_MAX_LINES=0 bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "${lines[${#lines[@]}-1]}" = "=== Full Diff ===" ]
}

@test "branch-diff: blank, dashed, plussed, and edited lines all count as changed" {
  printf '%s\n' alpha '-- old comment' omega > edited.txt
  git add edited.txt
  git commit -q -m "add edited.txt"
  fork="$(git rev-parse HEAD)"
  git checkout -q -b feature

  # In-place edit: 1 deleted + 1 added. The diff shows them as "--- old
  # comment" and "+++ new comment", which look like file headers.
  printf '%s\n' alpha '++ new comment' omega > edited.txt
  # 7 added lines.
  printf '%s\n' '' '-- a' '++ b' '--- a/x' '+++ b/x' '' '-' > odd.txt
  git add edited.txt odd.txt
  git commit -q -m "edit one file and add another"

  run env BRANCH_DIFF_MAX_LINES=8 bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Full Diff")" = "$(omitted_marker 9 8)" ]

  run env BRANCH_DIFF_MAX_LINES=9 bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Full Diff")" = "$(git diff "$fork"..HEAD)" ]
}

@test "branch-diff: BRANCH_DIFF_MAX_LINES accepts an arbitrary limit" {
  limit=$((RANDOM % 50 + 5))
  count=$((limit + 1))
  echo "limit=$limit"
  git checkout -q -b feature
  commit_lines some.txt "$count"

  run env BRANCH_DIFF_MAX_LINES="$limit" bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Full Diff")" = "$(omitted_marker "$count" "$limit")" ]

  run env BRANCH_DIFF_MAX_LINES="$count" bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Full Diff")" = "$(git diff master..HEAD)" ]
}

@test "branch-diff: branch info names the current branch, base, and fork point" {
  commit_lines before.txt 2
  fork="$(git rev-parse HEAD)"
  branch="topic/login-$RANDOM"
  git checkout -q -b "$branch"
  commit_lines topic.txt 2
  git checkout -q master
  commit_lines later.txt 2
  git checkout -q "$branch"

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Branch Info")" = "Current branch: $branch
Base branch:    master
Fork point:     ${fork:0:8}" ]
}

# Publish the current repo as a bare remote and fetch it as origin.
add_origin() {
  remote="$TEST_TEMP_DIR/remote"
  git clone -q --bare . "$remote"
  git remote add origin "$remote"
  git fetch -q origin
}

@test "branch-diff: live origin remote is fetched without WARN" {
  add_origin
  stale="$(git rev-parse origin/master)"
  git checkout -q -b feature
  commit_lines feature.txt 2

  # Someone else advances master in the remote.
  other="$TEST_TEMP_DIR/other"
  git clone -q "$remote" "$other"
  git -C "$other" -c user.name=other -c user.email=other@example.com \
    commit -q --allow-empty -m "advance master"
  git -C "$other" push -q origin HEAD:master
  latest="$(git --git-dir="$remote" rev-parse master)"
  [ "$latest" != "$stale" ]

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "${output/WARN/}" = "$output" ]
  [ "$(git rev-parse origin/master)" = "$latest" ]
}

@test "branch-diff: origin/master is the base when local master differs" {
  unset BRANCH_DIFF_MAX_LINES
  add_origin
  fork="$(git rev-parse origin/master)"
  # Unpushed on master: part of the diff only when the base is origin/master.
  commit_lines unpushed.txt 2
  git checkout -q -b feature
  commit_lines feature.txt 3

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Branch Info")" = "Current branch: feature
Base branch:    origin/master
Fork point:     ${fork:0:8}" ]
  [ "$(section "Changed Files")" = $'feature.txt\nunpushed.txt' ]
  [ "$(section "Full Diff")" = "$(git diff "$fork"..HEAD)" ]
}

@test "branch-diff: full diff and marker go to stdout" {
  git checkout -q -b feature
  commit_lines small.txt 6

  run env BRANCH_DIFF_MAX_LINES=6 bash -c 'bash "$1" 2>/dev/null' _ "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Changed Files")" = "small.txt" ]
  [ "$(section "Full Diff")" = "$(git diff master..HEAD)" ]

  run env BRANCH_DIFF_MAX_LINES=5 bash -c 'bash "$1" 2>/dev/null' _ "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Changed Files")" = "small.txt" ]
  [ "$(section "Full Diff")" = "$(omitted_marker 6 5)" ]
}

@test "branch-diff: uncommitted changes are neither counted nor printed" {
  git checkout -q -b feature
  commit_lines first.txt 3
  commit_lines second.txt 5
  echo "unstaged" >> first.txt
  echo "staged" >> second.txt
  git add second.txt
  echo "untracked" > third.txt

  run env BRANCH_DIFF_MAX_LINES=8 bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Changed Files")" = $'first.txt\nsecond.txt' ]
  [ "$(section "Diff Stats")" = "$(git diff master..HEAD --stat)" ]
  [ "$(section "Full Diff")" = "$(git diff master..HEAD)" ]

  run env BRANCH_DIFF_MAX_LINES=7 bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(section "Full Diff")" = "$(omitted_marker 8 7)" ]
}
