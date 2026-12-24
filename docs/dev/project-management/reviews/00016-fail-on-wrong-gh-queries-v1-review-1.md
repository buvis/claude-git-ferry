---
head_sha: eab51f05c857205b49ad5c197541ccba9c6c47c5
reviewers: fanout
---

## Fanout

[ALICE] 🟡 Row 6 claims the rate-limit 0-guard (watch-run.sh:65) is covered, but no test runs it | File: tests/README.md | Task: 00016
[ALICE] 🟡 The 60s backoff cap (watch-run.sh:67) has no test and no row | File: tests/README.md | Task: 00016
[ALICE] 🟡 The unparseable search result path (list-dep-prs.sh:48) has no test and no row | File: tests/README.md | Task: 00016
[ALICE] ⚪ --status failure on the current-branch failure query is unasserted (the PRD requires only the master query) | File: tests/github-state.bats | Task: 00016

### Fixed in eab51f0

- ntfy curl failure branch was missing from the watch-run.sh table.
- Unparseable repo list exit was missing from the list-dep-prs.sh table and the summary.

### Rubric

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

_engine: workflow (dimensions 4, confirmed 0; diff passed inline without some unchanged context lines, so the engine flags it truncated); delta over 1301dbd..eab51f0 by autopilot:alice_

Verdict: 4 findings
Tests: 224 passed, 0 failed, 0 skipped (full bats run at 1301dbd; eab51f0 changes only tests/README.md)
codex_rung_guard: not fired
