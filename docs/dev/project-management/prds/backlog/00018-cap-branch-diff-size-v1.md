---
design: skip
default_model: opus
model_tier_rationale: a threshold contract across a script and the skill prose that consumes it
---
# On a large feature branch catchup loads the full diff twice plus every changed file

Source: agoge run 2026-12-11, finding 7 of 27 (MEDIUM, verified, lane peggy), `docs/dev/project-management/audit-results/agoge-2026-12-11.md`.

## Problem

`skills/catchup/scripts/branch-diff.sh` always prints the full diff, which is 96% of its output. `skills/catchup/SKILL.md` line 10 says to fall back to a stat-only pass on a clearly huge branch, but that cannot happen once the script has printed everything. Phase 2 then runs the same full diff again and reads every changed file in full. At 2000 files with 100,000 added lines the script prints 5,340,806 bytes, and the skill directs about 15,207,806 bytes in total. Time is not the cost (0.3 s); context is. On a long refactor branch catchup floods or overflows the context window. The cost grows with branch size.

## Solution

Add a size guard to the script and stop Phase 2 from repeating what the script printed.

- In `branch-diff.sh`, after `FORK_POINT` is set, compute `CHANGED=$(git diff --numstat "$FORK_POINT"..HEAD | awk '{a+=$1; d+=$2} END {print a+d+0}')` (binary files show `-` and count as 0).
- Read the limit from `BRANCH_DIFF_MAX_LINES`, default `4000` (a guess; tune after use).
- If `CHANGED` is greater than the limit, print `=== Full Diff ===`, then one line `FULL_DIFF_OMITTED: <CHANGED> changed lines exceed BRANCH_DIFF_MAX_LINES=<limit>; read the diffs of the files you need`, and nothing else for that section. Otherwise print the diff as today. Keep the Changed Files, Diff Stats and Commit History sections in both cases.
- In `skills/catchup/SKILL.md`, find the block under the `## Phase 2` heading (PRD 00002 rewrites its commands first, so do not match its current text). Replace the two-command block with: use the diff `branch-diff.sh` already printed; do not run the full `git diff` again. If the output contains `FULL_DIFF_OMITTED`, read the full diff only for the files the stats show matter most (`git diff <fork>..HEAD -- <path>`), and read changed files in full only for those. Keep the blast-radius paragraph.

## Requirements

### Must have
- For a branch with 5,000 added lines, the output has `FULL_DIFF_OMITTED: 5000 changed lines exceed BRANCH_DIFF_MAX_LINES=4000` and its byte size is under 100,000.
- For a branch under the limit the output is unchanged: it still has `=== Full Diff ===` followed by the diff.
- With `BRANCH_DIFF_MAX_LINES=10`, a 20-line branch prints the marker.
- `rg -n "full diff, don't sample" skills/catchup/SKILL.md` returns nothing (the repeated full-diff command is gone).
- `CHANGELOG.md` `[Unreleased]` `### Fixed` has an entry prefixed `**catchup**:` saying large branches no longer load the full diff.

### Nice to have
- None.

## Implementation

### Module: branch-diff script
- **Location**: `skills/catchup/scripts/branch-diff.sh`
- **Responsibility**: size guard and marker.
- **Exports**: env knob `BRANCH_DIFF_MAX_LINES`; output marker `FULL_DIFF_OMITTED`
- New symbols: `BRANCH_DIFF_MAX_LINES`, `FULL_DIFF_OMITTED`, `CHANGED`
- **Risk**: the 4000-line default is a guess. A guard that is too low hides diffs a user wants. PRD 00002 also edits this script (base branch detection, a fetch warning); match by anchor text.

### Module: catchup skill
- **Location**: `skills/catchup/SKILL.md`
- **Responsibility**: Phase 2 reads what the script printed and handles the omitted case.
- **Exports**: none
- New symbols: none
- **Risk**: the model must read the marker. This PRD does not check that, and it is not a task for the implementor: one headless catchup run on a branch over the limit is an attended follow-up for the operator (listed in the follow-ups of the agoge report).

### Module: tests and changelog
- **Location**: `tests/branch-diff.bats`, `tests/README.md`, `CHANGELOG.md`
- **Responsibility**: regression tests and the user-visible note.
- **Exports**: none
- New symbols: `branch-diff: branch over the line limit omits the full diff and prints the marker`, `branch-diff: branch under the line limit still prints the full diff`, `branch-diff: BRANCH_DIFF_MAX_LINES lowers the limit`

### Dependencies
- branch-diff script: No dependencies (foundation)
- catchup skill: Depends on [branch-diff script]
- tests and changelog: Depends on [branch-diff script, catchup skill]

## Test Strategy

Evidence, from scratch repos, each with a master commit, a scratch bare origin and a `feature/big` branch of new files at 50 lines each. Run twice per size, outputs byte-identical. Real git, so verified.

```
200 files, 10,000 added lines: 524,404 B total output, 11,616 lines; Full Diff section 504,318 B (96.2%); Changed Files 4,223 B; Diff Stats 15,660 B; 0.10 s, 0.11 s.
2000 files, 100,000 added lines: 5,340,806 B, 116,016 lines; Full Diff 5,142,518 B (96.3%); Changed Files 42,023 B; Diff Stats 156,062 B; 0.30 s, 0.27 s.
About 53 bytes of output per added line. The script has no size guard.
Phase 2 on the same branches: `git diff $(git merge-base origin/master HEAD)..HEAD | wc -c` = 504,300 B and 5,142,500 B (the same diff again). `--name-only -z | xargs -0 cat | wc -c` = 462,500 B and 4,724,500 B.
Total load the skill directs: 1,491,204 B at 200 files and 15,207,806 B at 2000 files.
Not measured: how the Claude Code Bash tool truncates output of this size.
```

## Tasks

### Phase 0: Guard
- [ ] Add the three named tests; watch the first and third fail - Acceptance: `tests/lib/bats-core/bin/bats tests/branch-diff.bats -f "line limit"` fails on the unmodified script.
- [ ] Add the guard and marker to `branch-diff.sh` (depends on: previous task) - Acceptance: `tests/lib/bats-core/bin/bats tests/branch-diff.bats -f "line limit"` passes; `rg -n "FULL_DIFF_OMITTED" skills/catchup/scripts/branch-diff.sh` returns a hit.

### Phase 1: Skill and record
- [ ] Rewrite the Phase 2 block in `skills/catchup/SKILL.md` as described, keeping the blast-radius paragraph (depends on: Phase 0) - Acceptance: `rg -n "FULL_DIFF_OMITTED" skills/catchup/SKILL.md` returns a hit; `rg -n "full diff, don't sample" skills/catchup/SKILL.md` returns nothing.
- [ ] Add the `### Fixed` entry and re-enumerate the branch-diff table in `tests/README.md` (depends on: previous task) - Acceptance: `rg -n "^- \*\*catchup\*\*: .*diff" CHANGELOG.md` returns a hit in `[Unreleased]`.

## Success Criteria

- The named tests pass; `tests/lib/bats-core/bin/bats tests/` passes; the two `shellcheck` commands of the "Lint shell scripts" step in `.github/workflows/ci.yml` exit 0.
