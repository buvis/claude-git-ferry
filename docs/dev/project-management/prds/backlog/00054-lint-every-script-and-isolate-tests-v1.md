---
design: skip
default_model: sonnet
model_tier_rationale: exact paths, exact predicates and named tests; the new test isolation fails loudly in the whole suite when it is wrong
eligibility: git grep -q enter_main_default_clone HEAD -- tests/resolve-base.bats
---
# The release gate skips four scripts, and tests depend on the gh of the machine

Source: agoge run 2026-12-25, findings 4 (HIGH, the part that is not the SC2337 error) and 23 (LOW, mocked), `docs/dev/project-management/audit-results/agoge-2026-12-25.md`; triage stubs 00031, 00032 and 00038; findings R3, R5 and R9 of `docs/dev/project-management/reviews/00006-plugin-consistency-lint-v1-review-2.md`; finding R6 of `docs/dev/project-management/reviews/00004-harden-release-pipeline-v1-review-2.md`.

## Problem

1. `dev/bin/release-checks` lints a fixed list of paths. It leaves out the shared library, the watch-ci script and the prune-worktrees script. The list in `.github/workflows/ci.yml` leaves out the shared library and the prune-worktrees script. Each new skill makes the gap larger.
2. `dev/bin/lint-plugin` accepts a script reference with `..` in it, so a skill can point at a file outside its own scripts folder. It also hides a script that it cannot read: the scan runs in a process substitution, and its exit status is lost.
3. Tests that do not stub gh call the gh of the machine. With a gh that answers `gh repo view`, 59 tests fail; an exported `GH_REPO` does the same. A release can be blocked by the environment.
4. Three tests of `tests/print-release-notes.bats` prove less than they say. The inventory test never calls the extractor. The test for a shorter version prefix also passes with the code before the dated headings. Nothing tests that the heading goes through the environment and not through `awk -v`. The header comment and the table in `tests/README.md` describe code that is gone.

The SC2337 error of finding 4 and the bash 3.2 failures of finding 12 are fixed by pull request 4 of this repo. This PRD starts after that merge.

## Solution

1. In both lists, replace the skill paths with two globs: `lib/*.sh skills/*/scripts/*.sh`. Checked on 2026-12-28: shellcheck at warning level finds nothing in those files.
2. In `dev/bin/lint-plugin`:
   - In the forward check, before the test for a missing file: when `"/$name/"` matches `*/../*`, add `VIOLATION: script-ref: SKILL/SKILL.md reference scripts/NAME leaves the scripts folder` and go to the next reference.
   - In the reverse check, for each discovered file that is not readable (`[ -r ... ]`), add `VIOLATION: script-ref: SKILL/scripts/FILE cannot be read`.
   - In the header comment, write the pattern that the code uses: `[A-Za-z0-9_./-]+`.
3. Test isolation. Add an executable stub `tests/helpers/default-stubs/gh` that prints `gh is not stubbed in this test` on stderr and exits 1. In `setup` of `tests/helpers/common.bash`, put that folder first on `PATH` and unset `GH_REPO` and `GH_HOST`. A test that needs an answer puts `tests/helpers/stubs` before it, as today. `tests/list-worktree-states.bats` builds on the same setup, so it needs no change. The setup of `tests/related-context.bats` runs earlier, in its file setup, and keeps its own stub folder on the path.
4. Release notes tests:
   - The inventory test writes its fixture as the changelog of a fixture repo and runs the extractor for each parsed version (exit 0, body as expected) and for `0.5.1` (exit 1).
   - The shorter-prefix test gets a second section, `## [0.5] - 2026-01-01` with the body `Body for 0.5.`, below the first one, and expects exactly that body for `0.5`. The code before the dated headings fails it.
   - New case: a version argument that holds a backslash. With the changelog heading `## [1.0\t]` and that same argument, the body is found. With `awk -v` it is not.
   - Correct the header comment: the newest section ends at the next heading, the oldest at the end of the file, and a heading matches with or without a date.
   - Write the `dev/bin/print-release-notes` table in `tests/README.md` again from the code, with rows for the date suffix, the repeated heading, exit status 9, and the awk read failure (uncovered), and correct its Summary row.

## Requirements

### Must have
- A new script under `lib/` or a skill's `scripts/` folder is linted by the release gate and by CI without an edit of either list.
- A reference to `scripts/../run.sh` and an unreadable script are each one violation, and the count at the end is right.
- With a gh first on the machine's path that answers every call with exit 0, the suite gives the same result as without it.
- Each of the three corrected release notes tests fails on the code that it guards against.

### Nice to have
- None.

## Implementation

### Module: lint lists
- **Location**: `dev/bin/release-checks`, `.github/workflows/ci.yml`
- **Responsibility**: lint every shipped script.
- **Exports**: none
- New symbols: none
- **Risk**: a later script with a warning now blocks a release. That is the purpose.

### Module: plugin lint
- **Location**: `dev/bin/lint-plugin`, `tests/lint-plugin.bats`
- **Responsibility**: no reference leaves the scripts folder, no scan fails in silence.
- **Exports**: two new violation texts, given above
- New symbols: none
- **Risk**: the script must stay clean under bash 3.2: no mapfile, no expansion of an empty array.

### Module: test isolation
- **Location**: `tests/helpers/default-stubs/gh`, `tests/helpers/common.bash`
- **Responsibility**: no test reaches the gh of the machine by accident.
- **Exports**: none
- New symbols: `tests/helpers/default-stubs/gh`, `GH_REPO`, `GH_HOST`
- **Risk**: a test that passed only through the machine's gh now fails. Fix it with an explicit stub, not by removing the isolation.

### Module: release notes tests
- **Location**: `tests/print-release-notes.bats`, `tests/README.md`
- **Responsibility**: tests that fail when the extractor is wrong, and a table that matches the code.
- **Exports**: none
- New symbols: none
- **Risk**: none for users; test code only.

### Dependencies
- lint lists: No dependencies (foundation)
- plugin lint: No dependencies (foundation)
- test isolation: No dependencies (foundation)
- release notes tests: Depends on [test isolation]

## Test Strategy

Premise for all tasks: pull request 4 is merged. Check: `rg -n "^ *mapfile" dev/bin/lint-plugin` returns nothing. If it returns a line, stop and report.

New cases, by name. The two lint cases copy a fixture of `tests/fixtures/lint-plugin/` to the temp folder and change the copy there, so no new fixture folder is needed:

- "lint-plugin: a reference that leaves the scripts folder is a violation"
- "lint-plugin: an unreadable script is a violation, not a clean lint"
- "print-release-notes: a backslash in the version is matched as text"

## Tasks

### Phase 0: Foundation
- [ ] Replace the skill paths with the two globs in both lists (no deps) - Acceptance: `rg -n "lib/\*\.sh" dev/bin/release-checks .github/workflows/ci.yml` returns one hit per file; `rg -n "skills/catchup/scripts" dev/bin/release-checks .github/workflows/ci.yml` returns nothing.
- [ ] Add the default gh stub and the setup lines (no deps) - Acceptance: in a scratch folder make a gh that prints `{}` and exits 0, put it first on the path, and run `tests/lib/bats-core/bin/bats tests/branch-diff.bats tests/related-context.bats tests/list-worktree-states.bats`: all pass. The same command fails before the change.

### Phase 1: Core
- [ ] Add the two lint cases, watch them fail, and apply the edits of `dev/bin/lint-plugin` (depends on: Phase 0) - Acceptance: `tests/lib/bats-core/bin/bats tests/lint-plugin.bats` passes; `dev/bin/lint-plugin` prints `LINT: ok`; `/bin/bash dev/bin/lint-plugin` prints the same on macOS.
- [ ] Correct the three release notes tests and the header comment (depends on: Phase 0) - Acceptance: `tests/lib/bats-core/bin/bats tests/print-release-notes.bats` passes; in a scratch copy, a change of the extractor to `awk -v heading=` makes the backslash case fail, and the removal of its date rule makes the shorter-prefix case fail.

### Phase 2: Record
- [ ] Write the print-release-notes table again, add rows for the two lint cases, and correct the Summary rows of `tests/README.md`. No changelog entry: nothing that a user installs changes (depends on: Phase 1) - Acceptance: `rg -n "full-line equality|fixed-string" tests/README.md` returns nothing; `rg -n "leaves the scripts folder" tests/README.md` returns a hit.

## Success Criteria

- `dev/bin/release-checks` exits 0 on this machine. It only checks; it releases nothing.
