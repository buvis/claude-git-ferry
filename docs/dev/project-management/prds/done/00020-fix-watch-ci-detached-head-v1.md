---
design: skip
default_model: sonnet
model_tier_rationale: prose-only edits with exact replacement text; every check is an rg against one file
---
# watch-ci fails on a detached HEAD and drops the ntfy fallback when notify.py fails

Closed 2026-12-28: absorbed by PRD 00005, whose code is on master.

Source: agoge run 2026-12-11, findings 11 and 25 of 27 (LOW, verified and mocked, lanes walter and wendy), `docs/dev/project-management/audit-results/agoge-2026-12-11.md`. The user approved the pair as one cluster. Finding 25 was found with a mock, so treat its trigger as a suspicion.

## Problem

1. Step 1 of `skills/watch-ci/SKILL.md` runs `gh run list --branch $(git branch --show-current) --limit 5 ...`. On a detached HEAD (for example a release tag checked out to watch its CI) the substitution is empty, gh sees `--branch --limit`, and prints a usage error that does not name the cause. The error table has no detached-HEAD row.
2. Step 4 rule 1 sends the notification through `~/.claude/hooks/notify.py` whenever that file exists. Another user's file of the same name may expect stdin JSON, so the step fails and the `NTFY_URL` curl in rule 2 never runs. Likelihood unknown; it affects other users of this public plugin.

## Solution

- Step 1: replace the command with `gh run list --commit "$(git rev-parse HEAD)" --limit 5 --json databaseId,status,conclusion,workflowName,createdAt,headSha`. Replace the sentence "Pick the most recent run matching the current branch HEAD:" and the `git rev-parse HEAD` block after it with "Pick the most recent run; the list is already limited to the current commit." Before editing, confirm that `gh run list --help` documents `--commit`.
- Step 4: add to rule 1 the sentence "If it exits non-zero and rule 2 applies, fall through to rule 2; report an error only when no rule delivered the notification." Keep the closing sentence about reporting errors.

## Requirements

### Must have
- `rg -n "git branch --show-current" skills/watch-ci/SKILL.md` returns nothing.
- `rg -n -- "--commit" skills/watch-ci/SKILL.md` returns exactly one hit, in Step 1.
- `rg -n "fall through to rule 2" skills/watch-ci/SKILL.md` returns exactly one hit.
- `CHANGELOG.md` `[Unreleased]` `### Fixed` has two entries prefixed `**watch-ci**:`, one for the detached HEAD and one for the notify fallback.

### Nice to have
- None.

## Implementation

### Module: watch-ci skill
- **Location**: `skills/watch-ci/SKILL.md`, `CHANGELOG.md`
- **Responsibility**: commit-based run selection; notify fallback.
- **Exports**: none
- New symbols: none
- **Risk**: selecting by commit shows every run for the commit, not only the current branch's. That is the intent of the step. A failing hook may have acted before it failed, so the fallback can send a second notification. PRD 00005 turns the polling into a script and edits this file; match by anchor text.

### Dependencies
- watch-ci skill: No dependencies (foundation)

## Test Strategy

No runner covers SKILL.md prose (PRD 00006 plans a lint). The regression checks are the `rg` commands above plus `gh run list --help` showing `--commit`. Evidence, verbatim:

```
[11] Real gh, scratch GitHub clone, detached HEAD, SKILL command run verbatim: `gh run list --branch $(git branch --show-current) --limit 5 --json ...` -> `unknown command "5" for "gh run list"` plus the full usage text, rc=1. The same command on master works (5 runs, newest 48642784628 success 3d558646).
[25, mocked] A typical stdin-JSON hook at HOME=$SCRATCH/home-other/.claude/hooks/notify.py; the documented `python3 ~/.claude/hooks/notify.py --send "CI failure" "buvis/claude-git-ferry master" < /dev/null` -> `json.decoder.JSONDecodeError: Expecting value`, rc=1. Rule 1 wins whenever any file exists at that path, and step 4 then reports an error. The NTFY curl is never tried.
```

## Tasks

### Phase 0: Fix
- [ ] Confirm `--commit` exists, then edit Step 1 - Acceptance: `gh run list --help` output contains `--commit`; `rg -n "git branch --show-current" skills/watch-ci/SKILL.md` returns nothing; `rg -c -- "--commit" skills/watch-ci/SKILL.md` prints 1.
- [ ] Edit Step 4 rule 1 (depends on: previous task) - Acceptance: `rg -c "fall through to rule 2" skills/watch-ci/SKILL.md` prints 1.
- [ ] Add the two `### Fixed` entries under `[Unreleased]` in `CHANGELOG.md` (depends on: previous task) - Acceptance: `rg -c "^- \*\*watch-ci\*\*:" CHANGELOG.md` counts at least two hits inside `[Unreleased]`.

## Success Criteria

- The `rg` checks pass; `tests/lib/bats-core/bin/bats tests/` passes.
