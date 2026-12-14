#!/usr/bin/env bats
# Characterizes skills/prune-worktrees/scripts/list-worktree-states.sh's
# worktree-table mode: TSV shape and the `state` decision table (first
# matching row wins), the stale threshold, the base override, the
# merge-tree fallback, and the not-a-git-repo error.

load helpers/common
load helpers/worktree-fixtures

bats_require_minimum_version 1.5.0

SCRIPT="$BATS_TEST_DIRNAME/../skills/prune-worktrees/scripts/list-worktree-states.sh"
HEADER=$'path\tbranch\tstate\tahead\tbehind\tdirty\tlast_commit_date\tgc_safe\treason'

# Keep common.bash's repo init, then build one worktree per state on top.
eval "common_$(declare -f setup)"
setup() {
  common_setup
  build_worktree_fixtures
}

list_states() {
  bash "$SCRIPT" "$@"
}

# Print column $2 of every data row whose branch column equals $1 exactly.
field_for_branch() {
  printf '%s\n' "$output" | awk -F'\t' -v b="$1" -v c="$2" 'NR > 1 && $2 == b { print $c }'
}

# Fail unless exactly one data row has branch $1 and its state is $2.
assert_state() {
  local got
  got="$(field_for_branch "$1" 3)"
  if [ "$got" != "$2" ]; then
    echo "branch '$1': want state '$2', got '$got'" >&2
    echo "$output" >&2
    return 1
  fi
}

# Fail unless the path column of branch $1's row is absolute and names dir $2.
assert_path() {
  local got
  got="$(field_for_branch "$1" 1)"
  [[ "$got" == /* ]] || { echo "branch '$1': path '$got' is not absolute" >&2; return 1; }
  [ "$(cd "$got" && pwd -P)" = "$(cd "$2" && pwd -P)" ] ||
    { echo "branch '$1': path '$got' is not '$2'" >&2; return 1; }
}

git_supports_merge_tree() {
  local v major minor
  v="$(git --version | awk '{print $3}')"
  major="${v%%.*}"
  minor="${v#*.}"
  minor="${minor%%.*}"
  [ "$major" -gt 2 ] || { [ "$major" -eq 2 ] && [ "$minor" -ge 38 ]; }
}

@test "list-worktree-states: prints the exact header and one nine-column row per worktree" {
  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "$HEADER" ]
  # header + main, merged, merge-ready, conflict, stale, detached, dirty
  [ "${#lines[@]}" -eq 8 ]
  [ -z "$(printf '%s\n' "$output" | awk -F'\t' 'NF != 9')" ]
  # orphan-candidate has no worktree, so it gets no row in this mode.
  [ -z "$(field_for_branch orphan-candidate 3)" ]
}

@test "list-worktree-states: classifies each fixture tree by the first matching decision-table row" {
  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_state master main
  assert_state merged merged
  assert_state merge-ready merge-ready
  assert_state stale stale
  assert_state dirty dirty
  assert_state "(detached)" detached
}

@test "list-worktree-states: path column is the absolute directory of each worktree" {
  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_path master "$TEST_TEMP_DIR"
  assert_path merged "$TEST_TEMP_DIR/wt-merged"
  assert_path merge-ready "$TEST_TEMP_DIR/wt-merge-ready"
  assert_path conflict "$TEST_TEMP_DIR/wt-conflict"
  assert_path "(detached)" "$TEST_TEMP_DIR/wt-detached"
}

@test "list-worktree-states: conflict tree is conflict when merge-tree exists, merge-ready below git 2.38" {
  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  if git_supports_merge_tree; then
    assert_state conflict conflict
  else
    assert_state conflict merge-ready
  fi
  # The clean ahead branch is never reported as a conflict.
  assert_state merge-ready merge-ready
}

@test "list-worktree-states: GIT_FERRY_FORCE_NO_MERGE_TREE=1 reports the conflict tree merge-ready" {
  GIT_FERRY_FORCE_NO_MERGE_TREE=1 run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_state conflict merge-ready
  # Only conflict prediction is switched off; the other rows still apply.
  assert_state merge-ready merge-ready
  assert_state stale stale
  assert_state merged merged
  assert_state dirty dirty
}

@test "list-worktree-states: an empty GIT_FERRY_FORCE_NO_MERGE_TREE keeps conflict prediction on" {
  git_supports_merge_tree || skip "git below 2.38 has no merge-tree prediction"
  GIT_FERRY_FORCE_NO_MERGE_TREE= run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_state conflict conflict
}

@test "list-worktree-states: a dirty tree whose branch would otherwise be merged is dirty" {
  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_state dirty dirty

  # Same branch, change removed: it now falls through to row 4.
  rm "$TEST_TEMP_DIR/wt-dirty/dirty.txt"
  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_state dirty merged

  # A tracked edit makes the clean merged tree dirty as well.
  printf 'edited\n' >> "$TEST_TEMP_DIR/wt-merged/shared.txt"
  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_state merged dirty
}

@test "list-worktree-states: earlier rows win over dirty, dirty wins over later rows" {
  printf 'x\n' > "$TEST_TEMP_DIR/main-untracked.txt"
  printf 'x\n' > "$TEST_TEMP_DIR/wt-detached/detached-untracked.txt"
  printf 'x\n' > "$TEST_TEMP_DIR/wt-stale/stale-untracked.txt"
  printf 'x\n' > "$TEST_TEMP_DIR/wt-merge-ready/ready-untracked.txt"

  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_state master main
  assert_state "(detached)" detached
  assert_state stale dirty
  assert_state merge-ready dirty
}

@test "list-worktree-states: --stale-days above the commit age reports the stale tree merge-ready" {
  run --separate-stderr list_states --stale-days 100000
  [ "$status" -eq 0 ]
  assert_state stale merge-ready
  assert_state merged merged
}

@test "list-worktree-states: GIT_FERRY_WORKTREE_STALE_DAYS sets the threshold, --stale-days overrides it" {
  GIT_FERRY_WORKTREE_STALE_DAYS=100000 run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_state stale merge-ready

  GIT_FERRY_WORKTREE_STALE_DAYS=100000 run --separate-stderr list_states --stale-days 14
  [ "$status" -eq 0 ]
  assert_state stale stale

  GIT_FERRY_WORKTREE_STALE_DAYS=14 run --separate-stderr list_states --stale-days 100000
  [ "$status" -eq 0 ]
  assert_state stale merge-ready
}

@test "list-worktree-states: --base classifies branches against the given branch" {
  run --separate-stderr list_states --base merge-ready
  [ "$status" -eq 0 ]
  # merge-ready is its own base now: no commits ahead, so merged.
  assert_state merge-ready merged
  # Against merge-ready, which never touched shared.txt, conflict merges clean.
  assert_state conflict merge-ready
  assert_state master main
  assert_state merged merged
  assert_state dirty dirty
}

@test "list-worktree-states: a repo with only the primary worktree prints the header and one main row" {
  repo="$TEST_TEMP_DIR/solo"
  git init -q "$repo"
  git -C "$repo" config user.email "test@example.com"
  git -C "$repo" config user.name "Test"
  git -C "$repo" commit -q --allow-empty -m init
  git -C "$repo" branch -M trunk
  cd "$repo" || return 1

  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  [ "${#lines[@]}" -eq 2 ]
  [ "${lines[0]}" = "$HEADER" ]
  assert_state trunk main
  assert_path trunk "$repo"
}

@test "list-worktree-states: outside a git repository exits 1 with a stderr message and no TSV" {
  nonrepo="$BATS_TEST_TMPDIR/not-a-repo"
  mkdir -p "$nonrepo"
  cd "$nonrepo" || return 1

  GIT_CEILING_DIRECTORIES="$BATS_TEST_TMPDIR" run --separate-stderr list_states
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  [ -n "$stderr" ]
  lower="$(printf '%s' "$stderr" | tr '[:upper:]' '[:lower:]')"
  [[ "$lower" == *git* || "$lower" == *repo* ]]
}
