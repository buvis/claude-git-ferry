---
prd: docs/dev/project-management/prds/wip/00017-fix-project-path-encoding-v1.md
review: 1
date: 2026-12-24
head_sha: 382d001805138b6df395707b73aed3de5e1be141
codex_thread_id: 01a2a8ee-74c2-7100-8f83-a98002a11abb
reviewers: alice,blake,bob
agents:
  alice: available
  blake: available
  bob: available
  carl: unavailable
dispatch_rows:
  bob: 0ae4b924
  carl: 21b600ae
---

# Review: 00017-fix-project-path-encoding-v1

Diff range: `811dfa377b32cff18ef37a3be8daf54074e7135a..382d001805138b6df395707b73aed3de5e1be141`

codex_rung_guard: not fired

## Review Summary

Reviewed: 1 completed task. PRD checked: 00017-fix-project-path-encoding-v1. No Critical or High finding.

- Alice: available (Claude, consensus lens)
- Blake: available (Claude, blind lens, PRD only)
- Bob: available (codex, doubt and de-slop lens, inlined prompt)
- Carl: unavailable, `gemini-run` exit 1 twice, `backend=copilot model=gemini-3.8-flash`, stderr `Model "gemini-3.8-flash" is not available`. Not exit 4, so no batch latch was written.

Notes:

- R2 and R5 are the same defect: SC2337 at `dev/bin/lint-plugin:178` and `:181`, a file this PRD does not touch, already in the batch deferred JSON. The PRD's shellcheck success criterion is therefore not met with the local shellcheck. The changed script and the changed bats file are clean.
- R6 was confirmed by reading `check_links.py` line 36 in buvis/agent-skills: it encodes only `/` and `.`.
- The pipe characters inside the R4 cell were reworded so that the table parses.
- The fail-first replay was skipped: no replay command was passed, because the suite is bats, not pytest. The tautology check covers Python test functions only, so it says nothing about the bats tests.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [3/3] | ⚪ | The encoding depends on the locale. Under C/POSIX, sed turns each byte of a non-ASCII character into its own `-` (probed: `é` gives 2 dashes, against 1 under en_US.UTF-8), so such paths still miss silently there. This is not a regression, and the PRD mandates this expression, so record the limit rather than change it. | skills/catchup/scripts/load-memories.sh:8 | 1 | ALICE, BLAKE, BOB |
| R2 | [1/3] | 🟡 | Success criterion does not hold here: the first `shellcheck` command of the CI "Lint shell scripts" step exits 1 (ShellCheck 0.12.0, SC2337 twice). The second (`tests/*.bats`) is clean. The file is outside this PRD's locations, so the warnings are probably older than this change (inference). The CI runner's ShellCheck version was not checked | dev/bin/lint-plugin:178 | general | BLAKE |
| R3 | [1/3] | 🟡 | The decoy restores `_` only in the project basename. If the scratch path contains `_`, the decoy misses the actual legacy directory and cannot detect reads from it. | tests/load-memories.bats:55 | 1 | BOB |
| R4 | [1/3] | ⚪ | Under bash 3.2, a failing non-final `[[ ]]` does not fail the test (errexit behaviour probed with /bin/bash). The positive `fact.md` and `note.md` asserts in the underscore test are then inert, and a script that prints nothing would pass it. It still catches the old encoding through the final `stale.md` assert, and local bats uses bash 5.3. Append an or-false guard to the non-final `[[ ]]` asserts. The rest of the suite uses the same pattern, and I did not check which bash the macOS CI job uses. | tests/load-memories.bats:60 | 1 | ALICE |
| R5 | [1/3] | ⚪ | KNOWN, settled deferral: the PRD criterion "shellcheck commands exit 0" is not met locally, because SC2337 fires at lines 178 and 181 of a file this diff does not change. The changed script and bats file lint clean. | dev/bin/lint-plugin:178 | general | ALICE |
| R6 | [1/3] | ⚪ | Outside this repo and PRD scope: `project_memory_dir` in buvis/agent-skills (skills/review-prd-backlog/scripts/check_links.py, line 36) has the same defect, since it encodes only `/` and `.`. Record it as a follow-up there. | N/A | general | ALICE |
| R7 | [1/3] | ⚪ | Very long paths may still miss: from model knowledge, not verified here, Claude Code cuts project directory names over about 200 characters and adds a hash suffix, which this expression does not do. The PRD does not require it | skills/catchup/scripts/load-memories.sh:8 | general | BLAKE |
| R8 | [1/3] | ⚪ | The encoder processes each line separately, leaving embedded newlines unchanged. This violates the stated rule for non-alphanumeric characters. | skills/catchup/scripts/load-memories.sh:8 | 1 | BOB |

## Alice

Four findings (R1, R4, R5, R6).

```
R1: pass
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

Three findings (R1, R2, R7).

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

FIX (2): R3, R8.
VERIFY (1): R1, not queued: command shape (it describes a comparison and names no single project verification command).
KNOWN (0).

```
R1: fail
R2: pass
R3: pass
R4: pass
R6: pass
R7: pass
R8: pass
R9: fail
R10: pass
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

`tests/lib/bats-core/bin/bats tests/` at HEAD `382d001`: plan 1..226, 226 ok, 0 not ok, 0 skipped, exit 0. `autopilot review-stage` ran the suite but cannot parse TAP counts, so the counts come from its log, `docs/dev/tmp/gate-00017c1.log`.

Verdict: 8 findings
Tests: 226 passed, 0 failed, 0 skipped (suite run this cycle)
