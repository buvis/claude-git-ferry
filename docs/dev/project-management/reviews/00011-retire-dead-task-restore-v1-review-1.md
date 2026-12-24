---
prd: docs/dev/project-management/prds/wip/00011-retire-dead-task-restore-v1.md
review: 1
date: 2026-12-24
head_sha: 533de3f196afcc1fd06eb7f613db2b6fe1fec041
codex_thread_id: 01a2a87c-ba9e-79c2-a564-be975208c0e0
reviewers: alice,blake,bob
agents:
  alice: available
  blake: available
  bob: available
  carl: unavailable
dispatch_rows:
  bob: 4cd5c98f
  carl: afbe9f91
---

# Review: 00011-retire-dead-task-restore-v1

Diff range: `52cadcc52626e04ce943d3ca57038490f7e49a47..533de3f196afcc1fd06eb7f613db2b6fe1fec041`

codex_rung_guard: not fired

## Review Summary

Reviewed: 1 completed task. PRD checked: 00011-retire-dead-task-restore-v1. No Critical or High finding. The three findings are about the project capsule, an unrun lint, and changelog wording; none is in the skill or its scripts.

- Alice: available (Claude, consensus lens)
- Blake: available (Claude, blind lens, PRD only)
- Bob: available (codex, doubt and de-slop lens, inlined prompt)
- Carl: unavailable, `gemini-run` exit 1 twice, `backend=copilot model=gemini-3.8-flash`, stderr `Model "gemini-3.8-flash" is not available`. Not exit 4, so no batch latch was written.

`dev/bin/lint-plugin` was NOT run: warden blocks it on this host. It is queued in `00011-retire-dead-task-restore-v1-checks-1.json`.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [2/3] | 🟡 | Capsule committed in this range still describes the deleted task readers as live (lines 10, 15, 20). Line 84 ("do not follow catchup Phase 4") now points at the renamed Report phase. Refresh it at closeout, as the design review log already notes | docs/dev/project-management/meta/project-capsule.md:10 | general | ALICE, BOB |
| R2 | [1/3] | ⚪ | Plugin lint remains unconfirmed. Run `dev/bin/lint-plugin` in an authorized environment and require `LINT: ok`. | N/A | 1 | BOB |
| R3 | [1/3] | ⚪ | The changelog claims universal tool and store removal. The evidence covers specific environments. The PRD mandates this exact wording, so changing it requires a specification change. | CHANGELOG.md:35 | general | BOB |

## Alice

One low finding (R1).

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

No issues found. He ran `tests/load-memories.bats` (3 of 3 passed); warden also blocked his attempt at `dev/bin/lint-plugin`.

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

FIX (1): the capsule tells agents to skip Phase 4, which now produces the required report; remove the warning and update the build status (R1, medium, project-capsule.md:84).
VERIFY (1): R2, queued.
KNOWN (1): R3.

```
R1: pass
R2: pass
R3: pass
R4: fail
R6: pass
R7: pass
R8: pass
R9: pass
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

`tests/lib/bats-core/bin/bats tests/` at HEAD `533de3f`: plan 1..209, 209 ok, 0 not ok, 0 skipped, exit 0. `autopilot verify` ran the suite but cannot parse TAP counts, so the counts come from its log, `docs/dev/tmp/gate-533de3f.log`.

Verdict: 3 findings
Tests: 209 passed, 0 failed, 0 skipped (suite run this cycle)
