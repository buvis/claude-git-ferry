---
prd: docs/dev/project-management/prds/wip/00018-cap-branch-diff-size-v1.md
review: 1
date: 2026-12-24
head_sha: 78153924f93214fb74e435c46315fd3931c6362d
codex_thread_id: 01a2a90e-a7c8-7071-8b86-0cc7d521bdb6
reviewers: alice,blake,bob
agents:
  alice: available
  blake: available
  bob: available
  carl: unavailable
dispatch_rows:
  bob: f3e94747
  carl: aac90d7c
---

# Review: 00018-cap-branch-diff-size-v1

Diff range: `dba10274af875b91acde807fe1460326677365de..78153924f93214fb74e435c46315fd3931c6362d`

codex_rung_guard: not fired

## Review Summary

Reviewed: 3 completed tasks. PRD checked: 00018-cap-branch-diff-size-v1. No Critical or High finding.

- Alice: available (Claude, consensus lens)
- Blake: available (Claude, blind lens, PRD only)
- Bob: available (codex, doubt and de-slop lens, inlined prompt)
- Carl: unavailable, `gemini-run` exit 1 twice, `backend=copilot model=gemini-3.8-flash`, stderr `Model "gemini-3.8-flash" is not available`. Not exit 4, so no batch latch was written.

Notes:

- The consolidator merged two defects into R2: truncated output (Alice, Blake) and a marker match anywhere in the output (Bob only). Its row kept only Alice's words, so the R2 text here was edited to carry both.
- R5 and R11 state the same limit.
- The fail-first replay was skipped: no replay command was passed, because the suite is bats, not pytest. Alice ran the new test file against the old script by hand (R4). The tautology check covers Python only.
- `shellcheck -S warning` on the changed script and `shellcheck --shell=bash -S warning` on the changed bats file exit 0. The full CI lint step was not run this cycle; PRD 00017's review recorded a pre-existing SC2337 in `dev/bin/lint-plugin`, already deferred.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [3/3] | 🟡 | With a non-integer limit, the WARN prints inside the Full Diff section. Over the limit, that section then has two lines, although the PRD says the marker and nothing else. Move the validation up next to the fetch WARN, before "=== Branch Info ===", and drop the `tail -n 1` workaround at tests/branch-diff.bats:209 | skills/catchup/scripts/branch-diff.sh:68 | 1 | ALICE, BLAKE, BOB |
| R2 | [3/3] | 🟡 | Phase 2 does not say how to find the marker reliably. (a) It searches the entire output for `FULL_DIFF_OMITTED`, but a small branch can contain that text in its patch or commit history, including this change itself: require the marker to start the Full Diff section body. (b) It does not cover output that the Bash tool truncates or saves to a file. On very large branches, Changed Files and Diff Stats come before the marker (about 198 KB at 2000 files, per the PRD's figures), so the model may not see it: tell it to read the saved output to the end. Harness truncation behaviour was not measured | skills/catchup/SKILL.md:64 | 2 | ALICE, BLAKE, BOB |
| R3 | [2/3] | 🟡 | Line 10 still says "On a clearly huge branch, fall back to a stat-only pass", but the new Phase 2 marker branch says to read the diffs and full files of the files that matter most. A model can follow line 10 and read no diffs. Delete that sentence and let Phase 2 own the huge-branch case | skills/catchup/SKILL.md:10 | 2 | ALICE, BLAKE |
| R4 | [2/3] | ⚪ | Five new tests pass against the pre-change script (I ran the new test file against it in a scratch copy): under-limit (:150, a PRD-required regression guard), no-commits (:253), branch info (:301), live origin fetch (:326) and origin/master base (:347). The last three cover untouched behaviour, beyond the three tests the PRD names | tests/branch-diff.bats:301 | 1 | ALICE, BOB |
| R5 | [2/3] | ⚪ | The guard counts changed lines, not bytes, so a few very long lines (minified or generated files) still print in full. This matches the PRD contract; record it as a follow-up, with no change required here | skills/catchup/scripts/branch-diff.sh:72 | 1 | ALICE, BLAKE |
| R6 | [1/3] | 🟡 | `BRANCH_DIFF_MAX_LINES accepts an arbitrary limit` adds no coverage beyond the "lowers the limit" and "default limit" tests, and `$RANDOM` makes it nondeterministic. Delete it and its mention at tests/README.md:73 | tests/branch-diff.bats:285 | 1 | ALICE |
| R7 | [1/3] | 🟡 | A failed `git diff --numstat` is masked by successful `awk` execution. The guard can print the entire diff after a failed count. Enable `pipefail` for the counting pipeline and test failure propagation. | skills/catchup/scripts/branch-diff.sh:72 | 1 | BOB |
| R8 | [1/3] | 🟡 | Digit-only limits beyond Bash's integer range pass validation. The comparison then reports an integer error and falls through to the full diff. Reject out-of-range values and apply the documented fallback. | skills/catchup/scripts/branch-diff.sh:67 | 1 | BOB |
| R9 | [1/3] | 🟡 | Both zero-limit checks use zero changed lines. Treating zero as the default would pass both. Add a one-line text change with limit zero and assert omission. | tests/branch-diff.bats:242 | 1 | BOB |
| R10 | [1/3] | 🟡 | The live-origin test removes `WARN` from the output and compares the result with the original. Replace this indirect absence check with `[[ "$output" != *WARN* ]]`. | tests/branch-diff.bats:343 | 1 | BOB |
| R11 | [1/3] | ⚪ | A single very long line or a large metadata section can still exhaust the context budget. The PRD specifies a changed-line threshold and requires all metadata sections to remain. A byte budget is outside scope. | skills/catchup/scripts/branch-diff.sh:72 | general | BOB |
| R12 | [1/3] | ⚪ | Model adherence to selective file reading remains an attended operator check. The PRD explicitly assigns the headless catchup run to the agoge follow-up. | skills/catchup/SKILL.md:67 | general | BOB |

## Alice

Six findings (R1 to R6).

```
R1: pass
R2: fail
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

Four findings (R1, R2, R3, R5).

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

FIX (7): R1, R2, R4, R7, R8, R9, R10.
VERIFY (0).
KNOWN (2): R11, R12.

```
R1: fail
R2: fail
R3: pass
R4: fail
R6: pass
R7: fail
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

`tests/lib/bats-core/bin/bats tests/` at HEAD `7815392`: plan 1..241, 241 ok, 0 not ok, 0 skipped, exit 0. `autopilot review-stage` ran the suite but cannot parse TAP counts, so the counts come from its log, `docs/dev/tmp/gate-00018c1.log`.

Verdict: 12 findings
Tests: 241 passed, 0 failed, 0 skipped (suite run this cycle)
