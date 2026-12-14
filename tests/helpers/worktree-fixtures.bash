#!/usr/bin/env bash

# Bats test helper library
# Sourced by bats test suites

# Build, inside $TEST_TEMP_DIR, one worktree per lifecycle state (main,
# merged, merge-ready, conflict, stale, detached, dirty) plus one orphan
# branch with no worktree. Call from each bats test's own setup(), after
# the repo in $TEST_TEMP_DIR has been initialized.
build_worktree_fixtures() {
  # Base content shared by the merge-ready and conflict fixtures below.
  printf 'line1\nline2\nline3\n' > "$TEST_TEMP_DIR/shared.txt"
  git -C "$TEST_TEMP_DIR" add shared.txt
  git -C "$TEST_TEMP_DIR" commit -q -m "add shared.txt"

  # merged: branch with no new commits relative to base.
  git -C "$TEST_TEMP_DIR" branch merged
  git -C "$TEST_TEMP_DIR" worktree add -q "$TEST_TEMP_DIR/wt-merged" merged

  # merge-ready: branch ahead of base editing a different file (no conflict).
  git -C "$TEST_TEMP_DIR" branch merge-ready
  git -C "$TEST_TEMP_DIR" worktree add -q "$TEST_TEMP_DIR/wt-merge-ready" merge-ready
  printf 'other content\n' > "$TEST_TEMP_DIR/wt-merge-ready/other.txt"
  git -C "$TEST_TEMP_DIR/wt-merge-ready" add other.txt
  git -C "$TEST_TEMP_DIR/wt-merge-ready" commit -q -m "merge-ready change"

  # conflict: branch ahead of base editing the same line base also changes
  # after the branch point.
  git -C "$TEST_TEMP_DIR" branch conflict
  git -C "$TEST_TEMP_DIR" worktree add -q "$TEST_TEMP_DIR/wt-conflict" conflict
  printf 'branch-line1\nline2\nline3\n' > "$TEST_TEMP_DIR/wt-conflict/shared.txt"
  git -C "$TEST_TEMP_DIR/wt-conflict" commit -q -am "conflict branch change"

  # base change on master, after the conflict branch point, same line.
  printf 'base-line1\nline2\nline3\n' > "$TEST_TEMP_DIR/shared.txt"
  git -C "$TEST_TEMP_DIR" commit -q -am "base change"

  # stale: branch ahead of base, backdated beyond the default 14-day
  # threshold, with content that does not conflict with base.
  git -C "$TEST_TEMP_DIR" branch stale
  git -C "$TEST_TEMP_DIR" worktree add -q "$TEST_TEMP_DIR/wt-stale" stale
  printf 'stale content\n' > "$TEST_TEMP_DIR/wt-stale/stale.txt"
  git -C "$TEST_TEMP_DIR/wt-stale" add stale.txt
  GIT_AUTHOR_DATE="2026-11-01T00:00:00Z" GIT_COMMITTER_DATE="2026-11-01T00:00:00Z" \
    git -C "$TEST_TEMP_DIR/wt-stale" commit -q -m "stale change"

  # detached: worktree checked out at a detached commit.
  git -C "$TEST_TEMP_DIR" worktree add -q --detach "$TEST_TEMP_DIR/wt-detached" master

  # dirty: worktree with an uncommitted change on disk.
  git -C "$TEST_TEMP_DIR" branch dirty
  git -C "$TEST_TEMP_DIR" worktree add -q "$TEST_TEMP_DIR/wt-dirty" dirty
  printf 'uncommitted change\n' > "$TEST_TEMP_DIR/wt-dirty/dirty.txt"

  # orphan candidate: branch fully merged into base, with no worktree.
  git -C "$TEST_TEMP_DIR" branch orphan-candidate master
}
