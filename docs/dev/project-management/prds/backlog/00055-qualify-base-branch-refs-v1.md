---
design: skip
default_model: sonnet
model_tier_rationale: exact ref names and exact output line given; each wrong edit breaks a named test
eligibility: git grep -q enter_main_default_clone HEAD -- tests/resolve-base.bats
---
# A tag named like the base branch changes the base of catchup

Source: triage stubs 00026 and 00028; finding R5 of `docs/dev/project-management/reviews/00002-dynamic-default-branch-v1-review-2.md`. Found again by the agoge run of 2026-12-25.

## Problem

1. Git resolves `origin/master` as a tag before it looks at remote branches. In a repo with a tag of that name:
   - `lib/resolve-base.sh:18` reads the default branch with `--short`. Git then prints the longer form, and the resolver returns `remotes/origin/master` as the branch name (checked on 2026-12-28).
   - `lib/resolve-base.sh:31` and `lib/resolve-base.sh:35` accept the tag as proof that a remote branch exists.
   - `skills/catchup/scripts/branch-diff.sh:50` checks the full name but gives the short name to `git merge-base`, so the diff starts at the tag.
2. When there is no common commit, `skills/catchup/scripts/branch-diff.sh:50` stops before it prints the base. `skills/catchup/SKILL.md` covers only the other error text, so the agent goes on with an empty base.
3. The first test of `tests/resolve-base.bats` and its precedence test point the remote default at `main`, which a later rule finds too. With the first rule switched off, all nine tests still pass (checked on 2026-12-28).

## Solution

1. Resolver: `git symbolic-ref refs/remotes/origin/HEAD` without `--short`, and strip `refs/remotes/origin/`. Tier 3 checks `refs/remotes/origin/main` and `refs/remotes/origin/master`.
2. Branch diff: keep the label of the base as it is, and carry the full name beside it: `refs/remotes/origin/NAME` or `refs/heads/NAME`. Use the full name in `git merge-base`. Print it on a new line of the Branch Info block, after `Base branch:`:

   ```
   Base ref:       refs/remotes/origin/main
   ```

3. Skill: `$BASE` becomes the value after `Base ref:`, in the log line and in Phase 2. The call of `related-context.sh` keeps the value after `Base branch:`. When `branch-diff.sh` was skipped on the default branch, `$BASE` is the current branch, as today. When the script exits non-zero with any `ERROR:` line, there is no base: skip the log line and Phase 2, and note the gap. That replaces the sentence that names one error text only, and the row for that text in the error table.
4. Tests: in the first test and in the precedence test, the remote default is `trunk`, and the expected answer is `trunk`.

## Requirements

### Must have
- With a tag named `origin/master` on another commit, the resolver prints `master`, and the diff starts at the fork point from the remote branch.
- A repo that has only a tag named `origin/main`, and a local branch `master`, resolves to `master`.
- `Base branch:` keeps its value and its place. `Base ref:` is a full name.
- With the first rule of the resolver switched off, at least two tests fail.
- The skill text names no single error text as the only reason for a missing base.

### Nice to have
- None.

## Implementation

### Module: base branch resolver
- **Location**: `lib/resolve-base.sh`, `tests/resolve-base.bats`
- **Responsibility**: the default branch name, whatever tags exist.
- **Exports**: `resolve_base_branch` (same contract)
- New symbols: none
- **Risk**: `github-state.sh`, `related-context.sh` and `list-worktree-states.sh` use the same function. Their contract does not change.

### Module: branch diff and skill text
- **Location**: `skills/catchup/scripts/branch-diff.sh`, `skills/catchup/SKILL.md`, `tests/branch-diff.bats`, `tests/README.md`, `CHANGELOG.md`
- **Responsibility**: one base for the script and for the commands that the skill runs.
- **Exports**: the new output line `Base ref:`
- New symbols: none
- **Risk**: pull request 4 changes `tests/resolve-base.bats` too. Start after its merge.

### Dependencies
- base branch resolver: No dependencies (foundation)
- branch diff and skill text: Depends on [base branch resolver]

## Test Strategy

Premise: pull request 4 is merged. Check: `rg -n "enter_main_default_clone" tests/resolve-base.bats` returns a hit. If not, stop and report.

New cases, by name:

- "resolve-base: a tag named origin/master does not change the name that tier 1 returns"
- "resolve-base: a tag named origin/main is not a remote branch"
- "branch-diff: a tag named like the base does not move the fork point"
- "branch-diff: branch info names the full base ref"

## Tasks

### Phase 0: Foundation
- [ ] Change the two existing resolver tests to `trunk`, add the two tag cases, watch the tag cases fail, and apply edit 1 (no deps) - Acceptance: `tests/lib/bats-core/bin/bats tests/resolve-base.bats` passes; in a scratch copy with tier 1 switched off, at least two tests fail.

### Phase 1: Core
- [ ] Add the two branch diff cases, watch them fail, and apply edit 2 (depends on: Phase 0) - Acceptance: `tests/lib/bats-core/bin/bats tests/branch-diff.bats` passes.
- [ ] Apply edit 3 to the skill (depends on: previous task) - Acceptance: `rg -n "Base ref:" skills/catchup/SKILL.md` returns a hit; `rg -n "ERROR: Cannot find <name> branch" skills/catchup/SKILL.md` returns nothing.

### Phase 2: Record
- [ ] Update the resolver and branch diff tables of `tests/README.md`; in `CHANGELOG.md` `[Unreleased]` `### Fixed`, extend the catchup bullet about the real default branch: a tag with the name of the base branch no longer changes the base (depends on: Phase 1) - Acceptance: `rg -n "Base ref" tests/README.md` returns a hit; `rg -n "^- \*\*catchup\*\*: .*a tag with the name" CHANGELOG.md` returns one hit in `[Unreleased]`.

## Success Criteria

- The four named tests pass; `tests/lib/bats-core/bin/bats tests/` passes; `shellcheck -S warning lib/resolve-base.sh skills/catchup/scripts/branch-diff.sh` exits 0.
