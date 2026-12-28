---
design: skip
default_model: opus
model_tier_rationale: destructive blast radius - the change widens what counts as merged and decides which worktrees may be deleted
---
# prune-worktrees deletes ignored files and removes a worktree on a stale check

Source: agoge run 2026-12-25, findings 2 (HIGH, verified), 5 (MEDIUM, verified), 7 (MEDIUM, unverified), 14 and 15 (LOW, verified), `docs/dev/project-management/audit-results/agoge-2026-12-25.md`; triage stubs 00040, 00041 and 00042; findings R1, R3, R9 and R10 of `docs/dev/project-management/reviews/00007-prune-worktrees-v1-review-2.md`. All of it is in a skill that no release holds yet.

## Problem

`skills/prune-worktrees/scripts/list-worktree-states.sh` marks a merged worktree with `gc_safe` yes, and the skill then removes it. Eight defects, the first with a loss that cannot be undone:

1. Ignored files. `skills/prune-worktrees/scripts/list-worktree-states.sh:108` runs `git status` without `--ignored`, and `git worktree remove` does not refuse ignored files. Checked on 2026-12-28 in a scratch repo: a merged worktree with an ignored .env file and a node_modules folder was removed with exit 0 and no message. The only copy of the .env file was gone.
2. The base. `skills/prune-worktrees/scripts/list-worktree-states.sh:51-52` takes the local base branch when it exists. After a pull request is merged on GitHub, the local branch is behind and the work still reads as unmerged.
3. No output names the base, but step 4 of `skills/prune-worktrees/SKILL.md` tells the agent to use "the same base".
4. The check before removal is weak: it tests ancestry with a short name that a tag can shadow, it does not see that another branch is checked out now, and it has no command at all for an orphan branch.
5. `skills/prune-worktrees/scripts/list-worktree-states.sh:73` reads `git for-each-ref` through a process substitution. When that command fails, the user sees an empty table and exit 0: "nothing to clean".
6. The skill puts branch names and paths into shell commands with no quoting rule. Git accepts a branch name such as `fix$(>X)`.
7. One pass leaves work behind: the branches of the removed worktrees are not offered, and an entry whose folder is gone stays.
8. A stale limit of 08 passes the check and then stops the script in the middle of the table; 010 is read as 8. A failed `git log` gives an empty date and exit 0.

## Solution

**Script.**

1. Resolve two base refs, once, before the header is printed: `refs/heads/BASE` and `refs/remotes/origin/BASE`. A base given with `--base` must exist as one of the two, else the message and the exit code of today. A base that the resolver found may be missing only when no row needs one, as today. The main one is the origin ref when the local ref is missing or is an ancestor of it; else it is the local ref. A tip is merged when it is an ancestor of the main ref, or else of the other one. The columns ahead and behind, the conflict test and the rest use the ref that decided "merged", and the main ref in every other case.
2. Add a last column, base, to both tables: the full name of the ref that was used, for example `refs/remotes/origin/main`. It is empty for the rows that need no base (main, detached, prunable).
3. A merged row gets `gc_safe` yes only when both hold. The name test comes first:
   - The path and the branch hold no single quote and no control character. Else `gc_safe` is no and the reason is unquotable-name.
   - `git -C PATH status --porcelain --ignored` prints nothing. Else `gc_safe` is no and the reason is ignored-files.
   The state column stays merged in both cases.
4. Orphans: run `git for-each-ref` for each base ref into a variable before the header is printed, and exit 1 with a message on stderr when it fails. A branch merged into either ref is listed once. A branch whose name holds a single quote is left out and named on stderr.
5. Read the stale limit in base 10 (`10#`). Capture the output of `git log` first and exit 1 with a message when it fails.

**Skill text.** In `skills/prune-worktrees/SKILL.md`:

1. Step 1: when the repo has a remote named origin, run `git fetch --quiet origin` first. If it fails, go on and say that the base can be old. Describe the base column and the two new reasons.
2. Step 2: for each row with the reason ignored-files, run `git -C 'PATH' status --porcelain --ignored`, show the entries, and print the command `git worktree remove 'PATH'` for the user to run after they saved what they need. The agent does not run it: the rule "never remove a row that is not safe" stays as it is.
3. Step 4, new text for the check: "Immediately before each removal run the script of step 1 again. Remove the worktree only when its row still has the same path, the same branch and gc_safe yes. Delete an orphan branch only when a fresh --orphans run still lists it. Otherwise keep it and say what changed." The `git merge-base` command goes away.
4. Step 4: put every path and branch in single quotes, as in `git worktree remove 'PATH'` and `git branch -d 'BRANCH'`. A value that holds a single quote is never put into a command.
5. After the removals run `--orphans` once more and offer the branches that were not offered before. When the table had a prunable row, name the missing folder and offer `git worktree prune -v`. It deletes only the entry, not a file. Do not offer it when the folder can be on a disk that is not mounted now.
6. Step 5: when git refuses `git branch -d` for a branch that is merged on origin only, say that the local base branch is behind and that the branch can go after `git pull --ff-only`.

## Requirements

### Must have
- A merged worktree with an ignored file, or with an ignored folder that holds a file, has the state merged, `gc_safe` no and the reason ignored-files. Without the file the same row has `gc_safe` yes.
- With the local base behind origin and the tip merged on origin only, the row is merged and its base column is the origin ref. With the local base ahead of origin and the tip merged locally only, the row is merged and its base column is the local ref.
- A tag with the name of the base branch, or with the name of an orphan branch, changes no row.
- A failing `git for-each-ref` gives exit 1, a message, and no header.
- `--stale-days 08` means 8 days and `--stale-days 010` means 10 days.
- `rg -n "merge-base" skills/prune-worktrees/SKILL.md` returns nothing.
- The skill still forbids `--force`, `-D` and the removal of a row that is not safe.

### Nice to have
- None.

## Implementation

### Module: worktree state script
- **Location**: `skills/prune-worktrees/scripts/list-worktree-states.sh`
- **Responsibility**: classify worktrees and orphan branches; it reads only.
- **Exports**: ten columns per worktree and three per orphan. The last one is new in both.
- New symbols: none
- **Risk**: node_modules and build folders make many merged trees "not safe". The user then gets a ready command per tree and decides with the list in view. A third value for `gc_safe` ("ask") was not chosen: the skill's rule is that only a provably safe row is removed. An origin ref that is old can only miss a merge; it cannot invent one, unless the remote branch was force pushed. A squash merge is still not seen.

### Module: prune skill text
- **Location**: `skills/prune-worktrees/SKILL.md`
- **Responsibility**: show, confirm, check again, remove, finish the pass.
- **Exports**: none
- New symbols: none
- **Risk**: prose; the script is the guard and git's own refusals are the second one.

### Module: prune tests and record
- **Location**: `tests/list-worktree-states.bats`, `tests/README.md`, `CHANGELOG.md`
- **Responsibility**: regression tests, a branch table (the script has none today), the changelog.
- **Exports**: none
- New symbols: none
- **Risk**: the header constants and the column counts in the existing tests change (9 to 10, and 2 to 3). No other assertion of an existing test may change.

### Dependencies
- worktree state script: No dependencies (foundation)
- prune skill text: Depends on [worktree state script]
- prune tests and record: Depends on [worktree state script]

## Test Strategy

Bats on the fixtures of `tests/helpers/worktree-fixtures.bash`; no network. Make the origin refs with `git update-ref`. Make `git for-each-ref` fail with a stub git, first on `PATH`, that exits 1 for that subcommand and hands everything else to the real git.

New cases, by name:

- "list-worktree-states: a merged tree with an ignored file is not gc-safe, reason ignored-files"
- "list-worktree-states: a tip merged on origin only is merged, base column names the origin ref"
- "list-worktree-states: a tip merged on the local base only is merged, base column names the local ref"
- "list-worktree-states: a tag named like the base changes no row"
- "list-worktree-states: an unknown --base exits before any output, also with the main worktree only"
- "list-worktree-states: a path with a single quote is not gc-safe, reason unquotable-name"
- "list-worktree-states: a stale limit with a leading zero is read in base 10"
- "list-worktree-states: a failing git log exits 1 with a message"
- "list-worktree-states --orphans: a failing for-each-ref exits 1 and prints no header"
- "list-worktree-states --orphans: a branch merged on origin only is listed with the origin ref"
- "list-worktree-states --orphans: a branch that shares its name with a tag is listed once"

Evidence of 2026-12-28 for defect 1, in a scratch repo:

```
git -C wt status --porcelain --untracked-files=all     (no output)
git -C wt status --porcelain --ignored                 !! .env   !! node_modules/   !! sub/
git worktree remove wt                                 rc=0, the folder is gone
```

## Tasks

### Phase 0: Data loss
- [ ] Add the ignored-files case and the unquotable-name case, watch them fail, and apply rule 3 of the script (no deps) - Acceptance: `tests/lib/bats-core/bin/bats tests/list-worktree-states.bats -f "gc-safe"` passes.

### Phase 1: Core
- [ ] Add the base cases (origin only, local only, tag, unknown base), watch the first and the last fail, and apply rules 1 and 2 (depends on: Phase 0) - Acceptance: `tests/lib/bats-core/bin/bats tests/list-worktree-states.bats` passes; only header constants and column counts changed in the old cases.
- [ ] Add the three orphan cases, watch the failing one fail, and apply rule 4 (depends on: previous task) - Acceptance: `tests/lib/bats-core/bin/bats tests/list-worktree-states.bats -f "orphans"` passes.
- [ ] Add the stale limit case and the `git log` case, watch them fail, and apply rule 5 (depends on: previous task) - Acceptance: the two named cases pass.
- [ ] Apply the six edits of the skill text (depends on: previous task) - Acceptance: `rg -n "merge-base" skills/prune-worktrees/SKILL.md` returns nothing; `rg -n "ignored-files|unquotable-name|git worktree prune -v" skills/prune-worktrees/SKILL.md` returns a hit for each; `rg -n "git worktree remove '|git branch -d '" skills/prune-worktrees/SKILL.md` returns a hit for each.

### Phase 2: Record
- [ ] Add a branch table for `list-worktree-states.sh` and its Summary row to `tests/README.md`. In `CHANGELOG.md` `[Unreleased]`, extend the existing `### Added` bullet of the skill: a worktree that holds ignored files is never removed. Add no `### Fixed` bullet: no release holds this skill (depends on: Phase 1) - Acceptance: `rg -n "list-worktree-states.sh" tests/README.md` returns a hit; `rg -n "prune-worktrees.*ignored files" CHANGELOG.md` returns one hit.

## Success Criteria

- The eleven named tests pass; `tests/lib/bats-core/bin/bats tests/` passes; `shellcheck -S warning skills/prune-worktrees/scripts/list-worktree-states.sh` exits 0.
