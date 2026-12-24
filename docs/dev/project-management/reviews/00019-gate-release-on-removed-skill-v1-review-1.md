---
prd: docs/dev/project-management/prds/wip/00019-gate-release-on-removed-skill-v1.md
review: 1
date: 2026-12-24
head_sha: 5e7e9cb12a146306ca9eb5c5ee560552f403ee8d
codex_thread_id: 01a2a926-b29f-7df1-84ca-0ba4ded262de
reviewers: alice,blake,bob
agents:
  alice: available
  blake: available
  bob: available
  carl: unavailable
dispatch_rows:
  bob: bd200bdb
  carl: 2f28ccd2
---

# Review: 00019-gate-release-on-removed-skill-v1

Diff range: `723a229fde54fe280bcd7b87c0008e2e8e914fe5..5e7e9cb12a146306ca9eb5c5ee560552f403ee8d`

codex_rung_guard: not fired

## Review Summary

Reviewed: 2 completed tasks. PRD checked: 00019-gate-release-on-removed-skill-v1. No Critical or High finding.

- Alice: available (Claude, consensus lens)
- Blake: available (Claude, blind lens, PRD only)
- Bob: available (codex, doubt and de-slop lens, inlined prompt)
- Carl: unavailable, `gemini-run` exit 1 twice, `backend=copilot model=gemini-3.8-flash`, stderr `Model "gemini-3.8-flash" is not available`. Not exit 4, so no batch latch was written.

Notes:

- The consolidator printed the section-boundary defect as two rows, one from Bob and one from Alice, for the same line. They were merged by hand into R2, which raises its consensus. All later refs moved up by one.
- The fail-first replay was skipped: no replay command was passed, because the suite is bats, not pytest. The tautology check covers Python only.
- `shellcheck -S warning dev/bin/release-checks` and `shellcheck --shell=bash -S warning tests/release-checks.bats` exit 0. The CI lint command is red on R1, which predates this PRD.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [3/3] | 🟡 | PRD success criterion "the two shellcheck commands exit 0" is still unmet: SC2337 at dev/bin/lint-plugin:178 and :181 makes the CI command exit 1. This predates the diff and is already recorded in the deferred file; dev/bin/release-checks and tests/release-checks.bats are clean | dev/bin/lint-plugin:178 | general | ALICE, BLAKE, BOB |
| R2 | [2/3] | 🟡 | The changelog parser ends `[Unreleased]` at any `## ` heading and accepts `[Unreleased]` prefixes, while the PRD contract and release-plugin end the section at `## [`. A non-bracketed `## ` line before `### Removed` would be refused. Match the exact opening heading and stop at the next `## [` as specified. Add regression tests for both boundaries. | dev/bin/release-checks:14 | 1 | ALICE, BOB |
| R3 | [1/3] | 🟡 | `env -u TEST_TEMP_DIR` is dead setup repeated 13 times: nothing under dev/ reads the variable, and the temp repo has no nested bats suite. Simplify to `run "$SCRIPT"` / `run --separate-stderr "$SCRIPT"` (all 12 tests still pass without it in a /tmp copy; the pattern was carried over from tests/print-release-notes.bats) | tests/release-checks.bats:49 | 1 | ALICE |
| R4 | [1/3] | 🟡 | The gate passes any skill deletion when [Unreleased] already has an unrelated `### Removed` heading. CHANGELOG.md:43 has one now, so an accidental delete would ship in the next release. The code matches the spec text, so this is a PRD gap (requiring the removed skill's name under the heading would close it). | dev/bin/release-checks:13 | general | BLAKE |
| R5 | [1/3] | 🟡 | Four pass-through tests also pass against the original script. Pair each with a control that requires the removal error while retaining the existing pass-through assertions. | tests/release-checks.bats:39 | 1 | BOB |
| R6 | [1/3] | 🟡 | Git already supports filtering deletions. Replace the `--name-status` and awk pipeline with `--diff-filter=D --name-only`, retaining `--no-renames` and the pathspec. | dev/bin/release-checks:12 | 1 | BOB |
| R7 | [1/3] | ⚪ | The one-line joining of multiple removed paths (`${removed//$'\n'/ }`) is untested: replacing it with plain `$removed` in a /tmp copy leaves all 12 tests green. Assert the exact stderr string in the two-removals test | tests/release-checks.bats:180 | 1 | ALICE |
| R8 | [1/3] | ⚪ | Branch 8 (`tests/` missing) is listed as uncovered, but `assert_passed_removal_gate` drives it and asserts its message, which counts as "Covered" under the README's own Method definition (tests/README.md:11). Mark it covered (7/12, 58%, and update the summary rows) or state the exception in Method | tests/README.md:321 | 2 | ALICE |
| R9 | [1/3] | ⚪ | The pass-through tests require the message of a later gate (`tests/ directory not found`), so rewording or reordering that gate breaks them, although the PRD wants these tests independent of the later gates. | tests/release-checks.bats:41 | 1 | BLAKE |
| R10 | [1/3] | ⚪ | The shellcheck list in release-checks omits skills/watch-ci/scripts/*.sh, which ci.yml lints, so the release gate is weaker than CI (outside this PRD's change). | dev/bin/release-checks:37 | general | BLAKE |
| R11 | [1/3] | ⚪ | The Git pathspec also matches nested `SKILL.md` files. The PRD explicitly prescribes this pathspec, so narrowing it requires a contract change. | dev/bin/release-checks:12 | 1 | BOB |
| R12 | [1/3] | ⚪ | A failed `git describe` silently skips the gate even when Git encounters an error unrelated to missing tags. The PRD explicitly prescribes suppressing these errors. | dev/bin/release-checks:11 | 1 | BOB |

## Alice

Five findings (R1, R2, R3, R7, R8).

```
R1: fail
R2: pass
R3: pass
R4: pass
R6: pass
R7: pass
R8: pass
R9: pass
R10: pass
R11: pass
R12: pass
R13: pass
```

## Blake

Four findings (R1, R4, R9, R10).

```
B1: pass
B2: pass
B3: pass
B4: pass
B5: pass
B6: pass
B7: pass
B8: pass
B9: pass
B10: pass
B11: pass
B12: pass
B13: pass
B14: pass
B15: pass
B16: pass
B17: pass
B18: pass
B19: pass
```

## Bob

FIX (3): R2, R5, R6.
VERIFY (0).
KNOWN (3): R1, R11, R12.

```
R1: fail
R2: fail
R3: pass
R4: pass
R6: pass
R7: pass
R8: pass
R9: fail
R10: fail
R11: pass
R12: pass
R13: pass
```

D1: pass
D2: pass
D3: pass
D4: pass
D5: pass

## Carl

Did not run. See Review Summary.

## Test evidence

`tests/lib/bats-core/bin/bats tests/` at HEAD `5e7e9cb`: plan 1..253, 253 ok, 0 not ok, 0 skipped, exit 0. `autopilot review-stage` ran the suite but cannot parse TAP counts, so the counts come from its log, `docs/dev/tmp/gate-00019c1.log`. `autopilot verify` was not run again, because it reads the same output with the same parser.

Verdict: 12 findings
Tests: 253 passed, 0 failed, 0 skipped (suite run this cycle)
