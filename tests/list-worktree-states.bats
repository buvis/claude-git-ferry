#!/usr/bin/env bats
# Characterizes skills/prune-worktrees/scripts/list-worktree-states.sh's
# worktree-table mode: TSV shape and the `state` decision table (first
# matching row wins), the stale threshold, the base override, the
# merge-tree fallback, and the not-a-git-repo error. Also characterizes the
# --orphans branch listing.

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

# Fail unless branch $1's row has gc_safe column $2.
assert_gc_safe() {
  local got
  got="$(field_for_branch "$1" 8)"
  if [ "$got" != "$2" ]; then
    echo "branch '$1': want gc_safe '$2', got '$got'" >&2
    echo "$output" >&2
    return 1
  fi
}

# Fail unless branch $1's row has reason column $2.
assert_reason() {
  local got
  got="$(field_for_branch "$1" 9)"
  if [ "$got" != "$2" ]; then
    echo "branch '$1': want reason '$2', got '$got'" >&2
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

# Add a worktree for new branch $1, started at $2, in a folder that does not
# follow the fixtures' wt-<branch> naming.
add_topic_worktree() {
  git -C "$TEST_TEMP_DIR" worktree add -q -b "$1" "$TEST_TEMP_DIR/tree-$1" "$2"
}

# In branch $1's topic tree, write $3 to file $2 and commit it, dated $4
# days ago (default: now).
commit_in_topic() {
  local dir="$TEST_TEMP_DIR/tree-$1" when
  printf '%s\n' "$3" > "$dir/$2"
  git -C "$dir" add "$2"
  when="@$(( $(date +%s) - ${4:-0} * 86400 )) +0000"
  GIT_AUTHOR_DATE="$when" GIT_COMMITTER_DATE="$when" git -C "$dir" commit -q -m "$1 change"
}

# Whole days since the stale fixture's last commit.
stale_age_days() {
  echo $(( ( $(date +%s) - $(git -C "$TEST_TEMP_DIR" log -1 --format=%ct stale) ) / 86400 ))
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
  # The primary worktree is the first data row.
  [ "$(printf '%s\n' "${lines[1]}" | cut -f3)" = main ]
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

@test "list-worktree-states: classifies neutral-named branches from their git history" {
  # Started before base's later commit, no commits of its own: merged.
  add_topic_worktree topic-a merged
  # Ahead of base with a commit 40 days old: stale at the default 14 days.
  add_topic_worktree topic-b master
  commit_in_topic topic-b b.txt "old work" 40
  # Ahead of base with a fresh commit to a new file: merge-ready.
  add_topic_worktree topic-c master
  commit_in_topic topic-c c.txt "new work"
  # Otherwise merged, but with a staged-only change: dirty.
  add_topic_worktree topic-d master
  printf 'staged\n' > "$TEST_TEMP_DIR/tree-topic-d/d.txt"
  git -C "$TEST_TEMP_DIR/tree-topic-d" add d.txt

  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_state topic-a merged
  assert_state topic-b stale
  assert_state topic-c merge-ready
  assert_state topic-d dirty
}

@test "list-worktree-states: ahead, behind, dirty, and last_commit_date columns describe each tree" {
  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  # merge-ready has one commit of its own; merged has none and lacks base's
  # later "base change" commit.
  [ "$(field_for_branch merge-ready 4)" = 1 ]
  [ "$(field_for_branch merged 4)" = 0 ]
  [ "$(field_for_branch merged 5)" = 1 ]
  # The dirty column tells the dirty tree apart from the clean ones.
  [ -n "$(field_for_branch dirty 6)" ]
  [ "$(field_for_branch merged 6)" = "$(field_for_branch merge-ready 6)" ]
  [ "$(field_for_branch dirty 6)" != "$(field_for_branch merged 6)" ]
  # The backdated stale commit and the fresh merge-ready commit differ.
  [ -n "$(field_for_branch stale 7)" ]
  [ "$(field_for_branch stale 7)" != "$(field_for_branch merge-ready 7)" ]
}

@test "list-worktree-states: path column is the absolute directory of each worktree" {
  # A worktree outside the primary folder, its folder named unlike its branch.
  git -C "$TEST_TEMP_DIR" worktree add -q -b feature-x "$BATS_TEST_TMPDIR/elsewhere" master
  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_path feature-x "$BATS_TEST_TMPDIR/elsewhere"
  assert_state feature-x merged
  assert_path master "$TEST_TEMP_DIR"
  assert_path merged "$TEST_TEMP_DIR/wt-merged"
  assert_path merge-ready "$TEST_TEMP_DIR/wt-merge-ready"
  assert_path conflict "$TEST_TEMP_DIR/wt-conflict"
  assert_path "(detached)" "$TEST_TEMP_DIR/wt-detached"
}

@test "list-worktree-states: conflict tree is conflict when merge-tree exists, merge-ready below git 2.38" {
  # Both start before base rewrote line 1 of shared.txt.
  # topic-clash rewrites line 1 too: a real content conflict.
  add_topic_worktree topic-clash merged
  commit_in_topic topic-clash shared.txt $'clash-line1\nline2\nline3'
  # topic-apart edits line 3 of the same file: merges clean.
  add_topic_worktree topic-apart merged
  commit_in_topic topic-apart shared.txt $'line1\nline2\napart-line3'

  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  if git_supports_merge_tree; then
    assert_state conflict conflict
    assert_state topic-clash conflict
  else
    assert_state conflict merge-ready
    assert_state topic-clash merge-ready
  fi
  # Clean ahead branches are never reported as a conflict.
  assert_state merge-ready merge-ready
  assert_state topic-apart merge-ready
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
  GIT_FERRY_FORCE_NO_MERGE_TREE="" run --separate-stderr list_states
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

  # A staged-only change, with no edit left in the work tree, is dirty too.
  printf 'staged\n' > "$TEST_TEMP_DIR/wt-dirty/staged.txt"
  git -C "$TEST_TEMP_DIR/wt-dirty" add staged.txt
  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_state dirty dirty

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
  age="$(stale_age_days)"
  run --separate-stderr list_states --stale-days $((age + 5))
  [ "$status" -eq 0 ]
  assert_state stale merge-ready
  assert_state merged merged

  # Just below the commit age, the same tree is stale again.
  run --separate-stderr list_states --stale-days $((age - 5))
  [ "$status" -eq 0 ]
  assert_state stale stale

  # A commit made today is not stale even at a one-day threshold.
  run --separate-stderr list_states --stale-days 1
  [ "$status" -eq 0 ]
  assert_state merge-ready merge-ready
  assert_state stale stale
}

@test "list-worktree-states: GIT_FERRY_WORKTREE_STALE_DAYS sets the threshold, --stale-days overrides it" {
  age="$(stale_age_days)"
  GIT_FERRY_WORKTREE_STALE_DAYS=$((age + 5)) run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_state stale merge-ready

  GIT_FERRY_WORKTREE_STALE_DAYS=$((age - 5)) run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_state stale stale

  GIT_FERRY_WORKTREE_STALE_DAYS=$((age + 5)) run --separate-stderr list_states --stale-days $((age - 5))
  [ "$status" -eq 0 ]
  assert_state stale stale

  GIT_FERRY_WORKTREE_STALE_DAYS=$((age - 5)) run --separate-stderr list_states --stale-days $((age + 5))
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

@test "list-worktree-states: the main fixture is not gc-safe, reason primary-worktree" {
  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_gc_safe master no
  assert_reason master primary-worktree
}

@test "list-worktree-states: the detached fixture is not gc-safe, reason detached-head" {
  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_gc_safe "(detached)" no
  assert_reason "(detached)" detached-head
}

@test "list-worktree-states: the dirty fixture is not gc-safe, reason uncommitted-changes" {
  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_gc_safe dirty no
  assert_reason dirty uncommitted-changes
}

@test "list-worktree-states: the merged fixture is gc-safe, reason merged-into-base" {
  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_gc_safe merged yes
  assert_reason merged merged-into-base
  # Not every row is gc-safe just because one is.
  assert_gc_safe master no
}

@test "list-worktree-states: the stale fixture is not gc-safe, reason unmerged-commits-stale" {
  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_gc_safe stale no
  assert_reason stale unmerged-commits-stale
}

@test "list-worktree-states: the conflict fixture is not gc-safe, reason predicted-conflict when merge-tree is available" {
  git_supports_merge_tree || skip "git below 2.38 has no merge-tree prediction"
  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_gc_safe conflict no
  assert_reason conflict predicted-conflict
}

@test "list-worktree-states: the merge-ready fixture is not gc-safe, reason unmerged-commits on a true non-conflicting ahead tree" {
  git_supports_merge_tree || skip "git below 2.38 has no merge-tree prediction"
  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_gc_safe merge-ready no
  assert_reason merge-ready unmerged-commits
}

@test "list-worktree-states: GIT_FERRY_FORCE_NO_MERGE_TREE=1 reports the merge-ready fixture not gc-safe, reason conflict-prediction-unavailable" {
  GIT_FERRY_FORCE_NO_MERGE_TREE=1 run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_gc_safe merge-ready no
  assert_reason merge-ready conflict-prediction-unavailable
  # The gate only swaps the reason; other fixtures' rows are unaffected.
  assert_reason merged merged-into-base
  assert_gc_safe merged yes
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

# --orphans mode: merged branches that no worktree has checked out.

ORPHAN_HEADER=$'branch\tlast_commit_date'

# Print the branch column of every --orphans data row, sorted.
orphan_branches() {
  printf '%s\n' "$output" | awk -F'\t' 'NR > 1 { print $1 }' | LC_ALL=C sort
}

# Print the last_commit_date column of the --orphans row for branch $1.
orphan_date() {
  printf '%s\n' "$output" | awk -F'\t' -v b="$1" 'NR > 1 && $1 == b { print $2 }'
}

# Fail unless the --orphans rows name exactly the branches given (any order).
assert_orphans() {
  local want got
  want="$(printf '%s\n' "$@" | LC_ALL=C sort)"
  got="$(orphan_branches)"
  if [ "$got" != "$want" ]; then
    printf 'want orphans:\n%s\ngot:\n%s\n' "$want" "$got" >&2
    echo "$output" >&2
    return 1
  fi
}

@test "list-worktree-states --orphans: prints the two-column header and one row for the merged branch with no worktree" {
  branches_before="$(git -C "$TEST_TEMP_DIR" branch --format='%(refname)')"
  trees_before="$(git -C "$TEST_TEMP_DIR" worktree list --porcelain)"

  run --separate-stderr list_states --orphans
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "$ORPHAN_HEADER" ]
  [ "${#lines[@]}" -eq 2 ]
  [ -z "$(printf '%s\n' "$output" | awk -F'\t' 'NF != 2')" ]
  assert_orphans orphan-candidate
  [ "$(orphan_date orphan-candidate)" = "$(git -C "$TEST_TEMP_DIR" log -1 --format=%cI orphan-candidate)" ]
  # No gc_safe/reason columns and no worktree-table states leak in.
  [[ "$output" != *merged-into-base* && "$output" != *primary-worktree* ]]

  # Pure read: no branch or worktree was deleted or added.
  [ "$(git -C "$TEST_TEMP_DIR" branch --format='%(refname)')" = "$branches_before" ]
  [ "$(git -C "$TEST_TEMP_DIR" worktree list --porcelain)" = "$trees_before" ]
}

@test "list-worktree-states --orphans: lists merged branches named like checked-out or base branches, never those branches" {
  # Near-miss names: share a prefix with a checked-out branch or the base.
  git -C "$TEST_TEMP_DIR" branch merged-old merged
  git -C "$TEST_TEMP_DIR" branch master-old master
  git -C "$TEST_TEMP_DIR" branch dirty-copy master
  git -C "$TEST_TEMP_DIR" branch feature/orphan master
  # Prefixes of a checked-out branch or the base: no worktree of their own.
  git -C "$TEST_TEMP_DIR" branch merge master
  git -C "$TEST_TEMP_DIR" branch dirt master
  git -C "$TEST_TEMP_DIR" branch maste master

  run --separate-stderr list_states --orphans
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "$ORPHAN_HEADER" ]
  [ "${#lines[@]}" -eq 9 ]
  # master is the base; merged and dirty are merged but checked out.
  assert_orphans dirt dirty-copy feature/orphan maste master-old merge merged-old orphan-candidate
}

@test "list-worktree-states --orphans: a branch without a worktree is listed only when merged into base" {
  # Unmerged and without a worktree: same shape as an orphan, but ahead.
  add_topic_worktree orphan-unmerged master
  commit_in_topic orphan-unmerged u.txt "unmerged work"
  git -C "$TEST_TEMP_DIR" worktree remove "$TEST_TEMP_DIR/tree-orphan-unmerged"
  git -C "$TEST_TEMP_DIR" rev-parse --verify -q refs/heads/orphan-unmerged >/dev/null

  run --separate-stderr list_states --orphans
  [ "$status" -eq 0 ]
  assert_orphans orphan-candidate
}

@test "list-worktree-states --orphans: removing a worktree turns its merged branch into an orphan, not its ahead branch" {
  run --separate-stderr list_states --orphans
  [ "$status" -eq 0 ]
  assert_orphans orphan-candidate

  git -C "$TEST_TEMP_DIR" worktree remove "$TEST_TEMP_DIR/wt-merged"
  git -C "$TEST_TEMP_DIR" worktree remove "$TEST_TEMP_DIR/wt-merge-ready"

  run --separate-stderr list_states --orphans
  [ "$status" -eq 0 ]
  [ "${#lines[@]}" -eq 3 ]
  # merged now has no worktree; merge-ready has none either but is ahead.
  assert_orphans merged orphan-candidate
}

@test "list-worktree-states --orphans: last_commit_date is each branch's own last commit date" {
  # An older commit on base, branched off, then base moves on. Its author
  # date differs from its committer date; the column is the committer date.
  GIT_AUTHOR_DATE="2026-09-01T08:00:00Z" GIT_COMMITTER_DATE="2026-10-01T12:00:00Z" \
    git -C "$TEST_TEMP_DIR" commit -q --allow-empty -m "old base commit"
  git -C "$TEST_TEMP_DIR" branch aged-orphan
  git -C "$TEST_TEMP_DIR" commit -q --allow-empty -m "newer base commit"

  run --separate-stderr list_states --orphans
  [ "$status" -eq 0 ]
  assert_orphans aged-orphan orphan-candidate
  [ "$(orphan_date aged-orphan)" = "$(git -C "$TEST_TEMP_DIR" log -1 --format=%cI aged-orphan)" ]
  [[ "$(orphan_date aged-orphan)" == 2026-10-01T* ]]
  [ "$(orphan_date aged-orphan)" != "$(git -C "$TEST_TEMP_DIR" log -1 --format=%aI aged-orphan)" ]
  [ "$(orphan_date orphan-candidate)" = "$(git -C "$TEST_TEMP_DIR" log -1 --format=%cI orphan-candidate)" ]
  [ "$(orphan_date aged-orphan)" != "$(orphan_date orphan-candidate)" ]
}

@test "list-worktree-states --orphans: --base picks which branches count as merged" {
  # ready-orphan sits on merge-ready's tip: merged into merge-ready, not master.
  git -C "$TEST_TEMP_DIR" branch ready-orphan merge-ready

  run --separate-stderr list_states --orphans
  [ "$status" -eq 0 ]
  assert_orphans orphan-candidate

  branches_before="$(git -C "$TEST_TEMP_DIR" branch --format='%(refname)')"
  trees_before="$(git -C "$TEST_TEMP_DIR" worktree list --porcelain)"

  run --separate-stderr list_states --orphans --base merge-ready
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "$ORPHAN_HEADER" ]
  # orphan-candidate is not merged into merge-ready; merged is checked out.
  assert_orphans ready-orphan

  # Pure read with --base too: no branch or worktree was deleted or added.
  [ "$(git -C "$TEST_TEMP_DIR" branch --format='%(refname)')" = "$branches_before" ]
  [ "$(git -C "$TEST_TEMP_DIR" worktree list --porcelain)" = "$trees_before" ]
}

@test "list-worktree-states --orphans: the base branch is excluded even when no worktree has it checked out" {
  # ahead-base: master plus one commit, with no worktree left.
  add_topic_worktree ahead-base master
  commit_in_topic ahead-base ahead.txt "ahead"
  git -C "$TEST_TEMP_DIR" worktree remove "$TEST_TEMP_DIR/tree-ahead-base"

  run --separate-stderr list_states --orphans --base ahead-base
  [ "$status" -eq 0 ]
  # master is merged into ahead-base but checked out in the primary tree.
  assert_orphans orphan-candidate
  [ "${#lines[@]}" -eq 2 ]
}

@test "list-worktree-states --orphans: without --base, merged means merged into the repo's default branch, not master" {
  repo="$BATS_TEST_TMPDIR/trunk-repo"
  git init -q "$repo"
  git -C "$repo" config user.email "test@example.com"
  git -C "$repo" config user.name "Test"
  git -C "$repo" commit -q --allow-empty -m init
  git -C "$repo" branch -M trunk
  # master forks at init and gets a commit trunk lacks; no worktree keeps it.
  git -C "$repo" branch master
  git -C "$repo" worktree add -q "$BATS_TEST_TMPDIR/trunk-repo-master" master
  git -C "$BATS_TEST_TMPDIR/trunk-repo-master" commit -q --allow-empty -m "master only"
  git -C "$repo" worktree remove "$BATS_TEST_TMPDIR/trunk-repo-master"
  git -C "$repo" branch master-merged master
  # trunk gets a commit master lacks.
  git -C "$repo" commit -q --allow-empty -m "trunk only"
  git -C "$repo" branch trunk-merged
  # origin/HEAD names trunk as the default branch (no network needed).
  git -C "$repo" update-ref refs/remotes/origin/trunk trunk
  git -C "$repo" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/trunk
  cd "$repo" || return 1

  run --separate-stderr list_states --orphans
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "$ORPHAN_HEADER" ]
  # Merged into trunk: trunk-merged. master and master-merged hold a commit
  # trunk lacks, so neither is merged into the default branch.
  assert_orphans trunk-merged
}

@test "list-worktree-states --orphans: the primary tree's non-base branch is never an orphan, an unchecked-out master is" {
  # The primary tree leaves master for a topic branch at the same commit.
  git -C "$TEST_TEMP_DIR" switch -q -c primary-topic
  # ahead-base: master plus one commit, with no worktree left.
  add_topic_worktree ahead-base master
  commit_in_topic ahead-base ahead.txt "ahead"
  git -C "$TEST_TEMP_DIR" worktree remove "$TEST_TEMP_DIR/tree-ahead-base"

  run --separate-stderr list_states --orphans --base ahead-base
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "$ORPHAN_HEADER" ]
  # primary-topic is merged but checked out in the primary tree. master is
  # merged, is not the base, and no worktree has it checked out.
  assert_orphans master orphan-candidate
}

@test "list-worktree-states --orphans: lists only local branches, never tags or remote-tracking refs" {
  # Refs on a commit merged into base, none of them a local branch.
  git -C "$TEST_TEMP_DIR" tag light-tag master
  git -C "$TEST_TEMP_DIR" tag -a -m "release" annotated-tag master
  git -C "$TEST_TEMP_DIR" update-ref refs/remotes/origin/remote-only master

  run --separate-stderr list_states --orphans
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "$ORPHAN_HEADER" ]
  assert_orphans orphan-candidate
  [[ "$output" != *light-tag* && "$output" != *annotated-tag* && "$output" != *remote-only* ]]
}

@test "list-worktree-states --orphans: a branch merged into base by a merge commit is an orphan" {
  # feature-merged has its own commit, then base merges it with --no-ff.
  add_topic_worktree feature-merged master
  commit_in_topic feature-merged feature.txt "feature work"
  git -C "$TEST_TEMP_DIR" worktree remove "$TEST_TEMP_DIR/tree-feature-merged"
  git -C "$TEST_TEMP_DIR" merge -q --no-ff -m "merge feature-merged" feature-merged
  # The branch tip is a second parent, not on base's first-parent line.
  [ "$(git -C "$TEST_TEMP_DIR" rev-parse master^2)" = "$(git -C "$TEST_TEMP_DIR" rev-parse feature-merged)" ]

  run --separate-stderr list_states --orphans
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "$ORPHAN_HEADER" ]
  assert_orphans feature-merged orphan-candidate
}

@test "list-worktree-states: a worktree whose directory was deleted is prunable" {
  # Delete the directory behind git's back: the worktree entry is now prunable.
  rm -rf "$TEST_TEMP_DIR/wt-merge-ready"

  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_state merge-ready prunable
  assert_gc_safe merge-ready no
  assert_reason merge-ready directory-missing
  [ -z "$(field_for_branch merge-ready 4)" ]
  [ -z "$(field_for_branch merge-ready 5)" ]
  [ -z "$(field_for_branch merge-ready 6)" ]
  [ -z "$(field_for_branch merge-ready 7)" ]
}

@test "list-worktree-states --orphans: never prunes a worktree whose directory was deleted" {
  # Delete the directory behind git's back: the worktree entry is now prunable.
  rm -rf "$TEST_TEMP_DIR/wt-merge-ready"
  trees_before="$(git -C "$TEST_TEMP_DIR" worktree list --porcelain)"
  [[ "$trees_before" == *prunable* ]]
  branches_before="$(git -C "$TEST_TEMP_DIR" branch --format='%(refname)')"

  run --separate-stderr list_states --orphans
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "$ORPHAN_HEADER" ]
  # merge-ready is ahead of base, so it is not an orphan either way.
  assert_orphans orphan-candidate

  # The stale entry is still registered; no branch changed.
  [ "$(git -C "$TEST_TEMP_DIR" worktree list --porcelain)" = "$trees_before" ]
  [ "$(git -C "$TEST_TEMP_DIR" branch --format='%(refname)')" = "$branches_before" ]
}

@test "list-worktree-states --orphans: a repo with no orphan branches prints only the header and exits 0" {
  repo="$TEST_TEMP_DIR/solo"
  git init -q "$repo"
  git -C "$repo" config user.email "test@example.com"
  git -C "$repo" config user.name "Test"
  git -C "$repo" commit -q --allow-empty -m init
  git -C "$repo" branch -M trunk
  # A merged branch that is checked out is still not an orphan.
  git -C "$repo" worktree add -q -b spare "$BATS_TEST_TMPDIR/solo-spare" trunk
  cd "$repo" || return 1

  run --separate-stderr list_states --orphans --base trunk
  [ "$status" -eq 0 ]
  [ "${#lines[@]}" -eq 1 ]
  [ "${lines[0]}" = "$ORPHAN_HEADER" ]
}

@test "list-worktree-states --orphans: outside a git repository exits 1 with a stderr message and no TSV" {
  nonrepo="$BATS_TEST_TMPDIR/not-a-repo"
  mkdir -p "$nonrepo"
  cd "$nonrepo" || return 1

  GIT_CEILING_DIRECTORIES="$BATS_TEST_TMPDIR" run --separate-stderr list_states --orphans
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  [ -n "$stderr" ]
  lower="$(printf '%s' "$stderr" | tr '[:upper:]' '[:lower:]')"
  [[ "$lower" == *git* || "$lower" == *repo* ]]
}

@test "list-worktree-states: a --base that resolves to nothing exits 1 with a stderr message, not a raw git error" {
  run --separate-stderr list_states --base does-not-exist-anywhere
  [ "$status" -eq 1 ]
  [[ "$stderr" == *"does-not-exist-anywhere"* ]]
}

@test "list-worktree-states --orphans: a --base that resolves to nothing exits 1 with a stderr message" {
  run --separate-stderr list_states --orphans --base does-not-exist-anywhere
  [ "$status" -eq 1 ]
  [[ "$stderr" == *"does-not-exist-anywhere"* ]]
}

@test "list-worktree-states: a repo whose only worktree is primary is unaffected by an unresolved default base" {
  repo="$TEST_TEMP_DIR/solo-no-base"
  git init -q "$repo"
  git -C "$repo" config user.email "test@example.com"
  git -C "$repo" config user.name "Test"
  git -C "$repo" commit -q --allow-empty -m init
  git -C "$repo" branch -M trunk
  cd "$repo" || return 1

  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_state trunk main
}

@test "list-worktree-states: a non-decimal --stale-days value exits 2, never reaches arithmetic" {
  run --separate-stderr list_states --stale-days "1; echo pwned"
  [ "$status" -eq 2 ]
  [[ "$stderr" == *stale-days* ]]
}

@test "list-worktree-states: --stale-days with no value exits 2 with a stderr message" {
  run --separate-stderr list_states --stale-days
  [ "$status" -eq 2 ]
  [[ "$stderr" == *stale-days* ]]
}

@test "list-worktree-states: ancestry uses the worktree's actual HEAD, not a short name a tag can shadow" {
  # topic-tag is ahead of base with non-conflicting content, so it should
  # classify as merge-ready. A tag of the same name pointing at base must
  # not cause the branch's own ancestry check to resolve to the tag instead.
  add_topic_worktree topic-tag master
  commit_in_topic topic-tag tag-collision.txt "unmerged work"
  git -C "$TEST_TEMP_DIR" tag topic-tag master

  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_state topic-tag merge-ready
  assert_gc_safe topic-tag no
}

@test "list-worktree-states: an untracked file is dirty even when status.showUntrackedFiles=no is configured" {
  git -C "$TEST_TEMP_DIR" config status.showUntrackedFiles no
  printf 'x\n' > "$TEST_TEMP_DIR/wt-merge-ready/untracked-only.txt"

  run --separate-stderr list_states
  [ "$status" -eq 0 ]
  assert_state merge-ready dirty
}
