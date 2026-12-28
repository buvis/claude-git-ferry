---
design: skip
default_model: sonnet
model_tier_rationale: the limit, the lookup order and the gap texts are given word for word; every rule has a named test
---
# catchup loads too much from one file and too little from memory and engram

Source: agoge run 2026-12-25, findings 9 and 11 (MEDIUM, verified) and 18 (LOW, mocked), `docs/dev/project-management/audit-results/agoge-2026-12-25.md`.

## Problem

1. The diff guard counts lines only. One changed line of 10 MB (a minified or generated file) prints 10 MB into the session. `skills/catchup/scripts/branch-diff.sh:73-78`.
2. `skills/catchup/scripts/load-memories.sh:8` builds the name of the memory folder from the working directory. In a subfolder or in a worktree nothing is found, and nothing is said. The recorded rules of the project are then ignored. Checked on 2026-12-28 on this machine: 43 worktrees have a project folder of their own, and none of them holds a memory folder. The memory is with the main checkout.
3. `skills/catchup/scripts/related-context.sh:91-108` gives up when one of its two queries fails, and before that when `engram index` fails. In a repo that engram does not know, the index call and the repo query always fail, so the hits from the other repos are never shown.

## Solution

1. **Byte limit.** After the line check, measure the diff: `git diff "$FORK_POINT"..HEAD | wc -c`. Above `BRANCH_DIFF_MAX_BYTES` (default 400000), print this in place of the diff:

   ```
   FULL_DIFF_OMITTED: 10000412 diff bytes exceed BRANCH_DIFF_MAX_BYTES=400000; read the diffs of the files you need
   ```

   A value that is not a whole number gives the same kind of warning as the line limit, and 400000. In `skills/catchup/SKILL.md`, extend the rule for an omitted diff: check the size of a single file's diff with `wc -c` before it is read, and read only a part when it is above the same limit.
2. **Memory folder.** With an argument: as today. Without one, try these folders in order and use the first that has a memory folder:
   1. The parent of `git rev-parse --path-format=absolute --git-common-dir`, only when the last part of that path is `.git`. That is the main checkout, also for a worktree.
   2. `git rev-parse --show-toplevel`.
   3. The working directory.

   A git call that fails (no repo, or an old git) skips its candidate. The output format does not change.
3. **Related context.** Handle each engram call on its own. A failed call prints one line before the hits:

   ```
   Gap: engram index failed; hits can be out of date.
   Gap: repo query failed; hits are from other repos only.
   Gap: portfolio query failed; hits are from this repo only.
   ```

   When both queries of a pass fail, print the line of today, "Related context: engram unavailable (index or query failed).", and nothing else. The rest of the output keeps its form, also "no prior art found". Each gap line appears at most once, also when a second, wider pass runs. The exit code stays 0. In the skill, say that the output can start with `Gap:` lines and that they are pasted too.

## Requirements

### Must have
- A branch with one 1 MB line prints the marker with the byte count and no diff. A branch under both limits prints the same bytes as today.
- From a subfolder and from a linked worktree, `load-memories.sh` prints the memories of the main checkout. A project that has a memory folder only for the working directory still loads it.
- With a repo query that fails and a portfolio query that has a hit, the hit is printed after the gap line. The same holds the other way round.
- With an index call that fails and queries that work, the hits are printed after the gap line.

### Nice to have
- None.

## Implementation

### Module: branch diff limit
- **Location**: `skills/catchup/scripts/branch-diff.sh`, `tests/branch-diff.bats`
- **Responsibility**: bound the diff by lines and by bytes.
- **Exports**: `BRANCH_DIFF_MAX_BYTES`
- New symbols: `BRANCH_DIFF_MAX_BYTES`
- **Risk**: an honest diff of long lines above 400 kB is now left out. The marker tells the agent what to do. Other sections (names, stats, log) have no limit.

### Module: memory lookup
- **Location**: `skills/catchup/scripts/load-memories.sh`, `tests/load-memories.bats`
- **Responsibility**: find the memories of the project from any folder of it.
- **Exports**: none
- New symbols: none
- **Risk**: how the host names the folders is not documented. The order keeps today's folder as the last choice. A project that keeps separate memories for a subfolder now gets those of the main checkout.

### Module: related context gaps
- **Location**: `skills/catchup/scripts/related-context.sh`, `tests/related-context.bats`, `skills/catchup/SKILL.md`, `tests/README.md`, `CHANGELOG.md`
- **Responsibility**: show what was found and say what was not asked.
- **Exports**: the three gap lines
- New symbols: none
- **Risk**: two existing tests change on purpose: "related-context: failing index or either scope's query yields the failed line" and "related-context: a failing query in the widened pass yields the failed line". Split them into the new cases below; keep a case where both queries fail.

### Dependencies
- branch diff limit: No dependencies (foundation)
- memory lookup: No dependencies (foundation)
- related context gaps: No dependencies (foundation)

## Test Strategy

Bats with the existing engram stub (`ENGRAM_STUB_FAIL_SUBCMD`, `ENGRAM_STUB_FAIL_SCOPE`); no network, no real engram. The index call of engram uses the repo scope when no scope is given, and exits 1 with "not inside a registered repo" in an unknown repo (read in its source on 2026-12-28).

New cases, by name:

- "branch-diff: one long line over the byte limit omits the full diff and prints the marker"
- "branch-diff: a non-integer BRANCH_DIFF_MAX_BYTES warns and keeps the default guard"
- "load-memories: a subfolder of the repo loads the memories of the repo root"
- "load-memories: a linked worktree loads the memories of the main checkout"
- "load-memories: a memory folder of the working directory is used when the main checkout has none"
- "related-context: a failing repo query prints a gap line and the portfolio hits"
- "related-context: a failing portfolio query prints a gap line and the repo hits"
- "related-context: a failing index prints a gap line and the hits"
- "related-context: two failing queries yield only the failed line"

## Tasks

### Phase 0: Foundation
- [ ] Add the two branch diff cases, watch them fail, and apply the byte limit (no deps) - Acceptance: `tests/lib/bats-core/bin/bats tests/branch-diff.bats` passes.
- [ ] Add the three memory cases, watch the first two fail, and apply the lookup order (no deps) - Acceptance: `tests/lib/bats-core/bin/bats tests/load-memories.bats` passes; no existing case changed.
- [ ] Replace the two old failure cases by the four new ones, watch the first three fail, and apply the gap lines (no deps) - Acceptance: `tests/lib/bats-core/bin/bats tests/related-context.bats` passes.

### Phase 1: Core
- [ ] Apply the two skill text changes (depends on: Phase 0) - Acceptance: `rg -n "BRANCH_DIFF_MAX_BYTES|Gap:" skills/catchup/SKILL.md` returns a hit for each.
- [ ] Update the three tables of `tests/README.md` and `CHANGELOG.md` `[Unreleased]` `### Fixed`: extend the bullet about large branches with the byte limit, extend the bullet about project memories with subfolders and worktrees, and extend the first Related context bullet with the gap lines (depends on: previous task) - Acceptance: `rg -n "BRANCH_DIFF_MAX_BYTES" CHANGELOG.md tests/README.md` returns a hit in each file; `rg -n "^- \*\*catchup\*\*: .*worktree" CHANGELOG.md` returns a hit.

## Success Criteria

- The nine named tests pass; `tests/lib/bats-core/bin/bats tests/` passes; `shellcheck -S warning skills/catchup/scripts/branch-diff.sh skills/catchup/scripts/load-memories.sh skills/catchup/scripts/related-context.sh` exits 0.
