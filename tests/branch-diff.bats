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
