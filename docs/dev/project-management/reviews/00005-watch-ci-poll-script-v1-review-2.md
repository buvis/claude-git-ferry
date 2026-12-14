---
prd: docs/dev/project-management/prds/wip/00005-watch-ci-poll-script-v1.md
review: 2
date: 2026-12-14
head_sha: f96b6c010092569b592a0eec1d564326a6249128
codex_thread_id: 01a27218-42d2-7011-a396-8f152e291741
reviewers: alice,blake,bob,carl
agents:
  alice: available
  blake: available
  bob: available
  carl: available
dispatch_rows:
  bob: e7930ad3
  carl: fc89a538
---

# Review: 00005-watch-ci-poll-script-v1

Diff range: `2eb93d87d9faa651de596afdf9b28fe32c1b4eca..f96b6c010092569b592a0eec1d564326a6249128`

codex_rung_guard: not fired

## Review Summary

Reviewed: 7 completed tasks (5 original-plan plus the two cycle-1 `[D1]` rework tasks).
PRDs checked: 00005-watch-ci-poll-script-v1

Cycle 2, **incremental** review scoped to the rework since cycle 1's
`head_sha` (`2eb93d87`). All four reviewers ran: Alice (consensus, with the
prior-findings addendum), Blake (blind, PRD-only), Bob (codex, doubt rubric
D1-D5 + de-slop, resumed on his cycle-1 codex thread), Carl (gemini, copilot
backend). The settled-decisions ledger was passed to consolidation with
`--ledger-dismiss BLAKE`; two Blake re-raises were auto-dismissed (section
below).

pack: ok

Mechanical test checks: the tautological-test detector parses Python only and
this project's tests are bats, so it checked 0 test functions; the fail-first
replay was skipped (no `--replay-cmd` applies to a bats suite). No `[MECH]`
findings were available to absorb.

Carry-forward: cycle 1 wrote no verification-check queue file
(`00005-watch-ci-poll-script-v1-checks-1.json` does not exist), so nothing was
carried forward.

Consolidation note (fail loud): `consolidate_findings.py` merged citations that
matched only after suffix stripping on three rows — R1 (watch-run.sh:165 ~ :166
~ :168 ~ :53), R2 (watch-run.sh:88 ~ :64) and R4 (tests/README.md:186 ~ :253).
R1's merge folded Carl's narrower notify-ordering observation (watch-run.sh:53)
and Blake's "failure details collected for any unrecognized conclusion"
(watch-run.sh:166) into the RESULT-contract row; both are sub-parts of the same
unrecognized-conclusion handling, so the merge is accepted rather than split.

Carl environment note (fail loud): Carl's own `bats tests/*.bats` run reported
`not ok 72` and `not ok 80` in `tests/resolve-base.bats`, both failing on
`fatal: cannot use bare repository ... (safe.bareRepository is 'explicit')`.
That is Carl's sandbox git configuration, not a product defect: the gate run for
this cycle at the same HEAD passed all 104 tests (log
`docs/dev/tmp/gate-f96b6c0.log`, zero `not ok` lines). No finding was raised
from it.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [4/4] | 🟠 | An unrecognized conclusion now prints the raw token as the RESULT line (`RESULT: skipped`, `RESULT: timed_out`, `RESULT: unknown`). The PRD and design doc say the last stdout line is always exactly one of `success\|failure\|cancelled\|timeout\|no_runs`, and exit is non-zero for all but success. SKILL.md branches only on those five values, so any other token has no defined action. `RESULT: timed_out` also looks like `RESULT: timeout`. The cycle 1 fix asked for an explicit mapping, not pass-through. Fix: map every non-success, non-cancelled conclusion to `failure` for the RESULT line and for `notify`, and print the raw conclusion on its own line above RESULT (for example `conclusion: skipped`). Then change the assertion at tests/watch-run.bats:326 to `RESULT: failure` plus the raw-conclusion line. | skills/watch-ci/scripts/watch-run.sh:165 | 6 | ALICE, BLAKE, BOB, CARL |
| R2 | [3/4] | 🟠 | In the rate-limited branch, `continue` precedes the status parse, so a `completed` status in the same response is dropped (cycle 1 R1, second sentence). The non-rate-limit `sleep "$interval"` at line 88 is not capped to the remaining budget, so the timeout can overshoot by up to one poll interval (30s by default). | skills/watch-ci/scripts/watch-run.sh:88 | 6 | ALICE, BLAKE, BOB |
| R3 | [2/4] | 🟡 | The test "a transient run-view failure retains the last seen status" is tautological. It fails only on call 2. Calls 3 onward return `in_progress` again and polling continues (`POLL=0`, `TIMEOUT=1`), so the final iteration always sees a good `in_progress`. The same assertion passes against the pre-rework code, which printed `${status_val:-unknown}` from the last iteration, so it cannot catch a lost `last_status`. Fix: make every `run view` call from call 2 onward fail (for example a `GH_STUB_VIEW_FAIL_FROM_CALL=2` knob) so the timeout line can only get `in_progress` from the retained variable. | tests/watch-run.bats:261 | 7 | ALICE, BOB |
| R4 | [2/4] | 🟡 | The cycle 1 findings R6 and R12 said to correct the coverage table, and tests/README.md was not touched. Rows 1 (gh missing), 11 (cancelled) and 12 (unrecognized conclusion) still say "(none) / no", although tests now exist. Row 6 still claims the 0-guard is covered, which no test proves. The table has no rows for the timeout notification, the two `(unavailable: ...)` markers, or the run-list and run-view error reporting. The "14/17 = 82%" figure and the summary row at tests/README.md:253 are therefore wrong. | tests/README.md:186 | 7 | ALICE, BLAKE |
| R5 | [1/4] | 🟠 | The `SKILL.md` RESULT table covers only the five documented values, so the script's extra RESULT tokens have no defined action in the skill. | skills/watch-ci/SKILL.md:25 | 2 | BLAKE |
| R6 | [1/4] | 🟡 | The script adds an undeclared env var, `WATCH_CI_RETRY_SECONDS`. The spec's new symbols are only `watch-run.sh`, `WATCH_CI_POLL_SECONDS` and `WATCH_CI_TIMEOUT_SECONDS`. The 10s retry delay is hardcoded in the spec. | skills/watch-ci/scripts/watch-run.sh:10 | 1 | BLAKE |
| R7 | [1/4] | 🟡 | Beyond the spec's "optional notification on completion", the script notifies on timeout (line 54) and on cancelled (line 160), and a notification failure line is printed. The spec does not say to notify on timeout. The `CHANGELOG.md` also carries extra Fixed entries beyond the required three (lines 20-22). | skills/watch-ci/scripts/watch-run.sh:54 | general | BLAKE |
| R8 | [1/4] | 🟡 | The `SKILL.md` error table says "No GitHub remote: Stop with message", but the script has no remote check. When `gh run list` fails for lack of a remote, `resolve_run` only logs the error to stderr, retries, and ends in `RESULT: no_runs`. The agent sees "no CI run found" and not a no-remote message. The prerequisite check only covers gh missing or unauthenticated. | skills/watch-ci/scripts/watch-run.sh:23 | 2 | BLAKE |
| R9 | [1/4] | 🟡 | Lookup and polling still discard the `gh` exit status. A failed command with empty stderr stays silent, a successful command with a warning is labeled failed, and two failed lookups still produce `RESULT: no_runs`. | skills/watch-ci/scripts/watch-run.sh:27 | 3 | BOB |
| R10 | [1/4] | 🟡 | A genuinely empty run lookup still exits before notifying, and the rework adds no test for the required `no_runs` notification. | skills/watch-ci/scripts/watch-run.sh:43 | 3 | BOB |
| R11 | [1/4] | 🟡 | The backoff test uses whole-second call timestamps, so a slow runner can pass it with an undoubled sleep. It also never starts at zero, although the coverage table marks the zero guard as covered. | tests/watch-run.bats:84 | 2 | BOB |
| R12 | [1/4] | 🟡 | The exact-commit test now checks the lookup selector, but the stub still accepts any poll ID. The test passes if the watcher ignores the selected run ID. | tests/helpers/stubs/gh:185 | 2 | BOB |
| R13 | [1/4] | 🟡 | The commit mismatch guard checks for an empty argument and for inequality. Inequality already detects an empty argument because the enclosing guard requires a nonempty expected SHA. | tests/helpers/stubs/gh:132 | 1 | BOB |
| R14 | [1/4] | ⚪ | The test "a run-list query for the wrong commit reports no_runs" passes against a `--branch`-based script too: the stub returns `[]` for anything but the exact commit, so it exercises the stub, not the script. The positive test at tests/watch-run.bats:~131 is the one that binds. Also, the `run view` stub ignores the run id, so "require the selected run ID on the poll" from cycle 1 R4 is not enforced. | tests/watch-run.bats:144 | 7 | ALICE |
| R15 | [1/4] | ⚪ | The backoff test compares `date +%s` values truncated to whole seconds. A no-doubling script that sleeps 1s can straddle a second boundary and show a gap of 2, so the test can pass against a regression some of the time. It cannot fail on correct code. Use sub-second timestamps or the stub's own sleep log. | tests/helpers/stubs/gh:191 | 7 | ALICE |
| R16 | [1/4] | ⚪ | Rule 1's stderr is discarded (`2>/dev/null`). Hook failures show only as the generic "notify.py exited non-zero". | skills/watch-ci/scripts/watch-run.sh:117 | 1 | BLAKE |
| R17 | [1/4] | ⚪ | Both dispatch metrics copies record two successful completion rows with different durations for each of the same two dispatch IDs. | docs/dev/project-management/autopilot/dispatch-metrics.jsonl:66 | general | BOB |

### Auto-dismissed (ledger)

- [BLAKE] 🟠 The final RESULT line can carry values outside the spec's closed set `success|failure|cancelled|timeout|no_runs`. The catch-all case prints `RESULT: $token` for any other conclusion (`skipped`, `neutral`, `timed_out`, `action_required`, `unknown`). A consumer that branches on the five documented values gets no match. | File: skills/watch-ci/scripts/watch-run.sh:164 — merged into R7 at the decision gate; reworked there
- [BLAKE] ⚪ The condition `[[ -x ... || -f ... ]]` is redundant, since `-x` implies the file exists. | File: skills/watch-ci/scripts/watch-run.sh:116 — single-voice

(Note: the first auto-dismissal is the same defect Alice, Bob and Carl raised
independently this cycle, so it survives in the table as R1 at [4/4]. The ledger
filter is Blake-only and removed only his duplicate wording, not the finding.)

## Alice

Incremental review, cycle 2, of the rework since 2eb93d87. Alice ran
`tests/watch-run.bats` (24 tests pass) and did not run shellcheck or the full
suite.

Prior findings:

- R1 (rate-limit skips timeout): resolved. The timeout check now runs at the top of each loop pass (watch-run.sh:52) and the rate-limit sleep is capped to the remaining budget. A `completed` status arriving with a rate-limit warning is still ignored (watch-run.sh:64-73), which is minor because real gh does not return data with a rate-limit error.
- R5 (timeout never notifies): resolved (watch-run.sh:54), with a test at tests/watch-run.bats:~275.
- R23 (gh transport failures swallowed): mostly resolved. `ERROR: gh run list failed:` and `ERROR: gh run view failed:` are printed and `last_status` is retained. A hard `run view` failure still polls for the full timeout and prints one ERROR line per poll.
- R2 (backoff test): resolved. The test records call timestamps and asserts a gap of at least 2s. The 0-to-1 guard is still untested.
- R3 (canary test): resolved. The payload `feat/$(touch${IFS}canary)` would create the file, the cwd is `TEST_TEMP_DIR`, and the `notify.py` args are asserted.
- R4 (resolved by commit): partly resolved — see R14.
- R6 (untested branches): partly resolved. Tests added for cancelled, unrecognized conclusion, both `(unavailable: ...)` markers, timeout notification and gh-not-installed; tests/README.md was not updated (R4).
- R7 (unrecognized conclusion): "same token to notify and RESULT" is done, but the chosen mapping breaks the RESULT contract (R1).

Findings: R1, R3, R4, R14, R15, R2 (see the consolidated table).

R1: pass
R2: fail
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

## Blake

Blind lens, PRD-only. Blake read `skills/watch-ci/scripts/watch-run.sh`,
`skills/watch-ci/SKILL.md`, `.github/workflows/ci.yml`, `tests/README.md` and
`CHANGELOG.md`, and ran `tests/watch-run.bats` once (24 pass). He did not rerun
the full suite.

Met: run resolution by `--commit` with a 10s retry; poll interval and timeout
from the env vars; rate-limit backoff doubling with a 60s cap; notification rule
order with quoted repo/branch variables and `notify.py` falling through to ntfy;
`ci.yml` shellcheck step lists the script; `tests/README.md` has a coverage
table; `SKILL.md` carries no sleep or poll-loop text and no `{branch}`
placeholder; `CHANGELOG.md` has the Changed entry and the three required Fixed
entries.

Findings: R1 (auto-dismissed as his wording, survives at [4/4]), R5, R6, R7, R8,
R16, plus the "failure details collected for any unrecognized conclusion" and
"sleep not capped by remaining timeout" observations merged into R1 and R2, and
the `[[ -x || -f ]]` redundancy auto-dismissed as a settled single-voice call.

B1: fail
B2: fail
B3: pass
B4: pass
B5: fail
B6: fail
B7: fail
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

## Bob

Doubt lens (codex, resumed on the cycle-1 thread), rubric D1-D5 plus de-slop.

Findings: R1, R2, R9, R10, R11, R12, R13, R17 and the rate-limit status-drop
part merged into R2.

FIX:

- The fallback emits unsupported outcomes — skills/watch-ci/scripts/watch-run.sh:168 — Map unrecognized conclusions to `failure` for both notification and `RESULT`, retain the raw conclusion in a diagnostic, and update the test and changelog.
- Ordinary sleeps and blocking polls can exceed the deadline — skills/watch-ci/scripts/watch-run.sh:88 — Apply the remaining budget to both sleep paths and polling calls. Test a stalled poll and an interval longer than the budget.
- Rate-limit warnings discard valid responses — skills/watch-ci/scripts/watch-run.sh:64 — Process valid status and completion data before applying backoff to the next poll.
- Error handling infers failure from stderr — skills/watch-ci/scripts/watch-run.sh:27 — Preserve the exit status, report failures even with empty stderr, and reserve `no_runs` for a successful empty lookup.
- Notification output can displace the last-status line — skills/watch-ci/scripts/watch-run.sh:53 — Notify first, then print the last status immediately before `RESULT: timeout`.
- The empty lookup skips notification — skills/watch-ci/scripts/watch-run.sh:43 — Notify before returning `no_runs` and assert the notification payload in Bats.
- Backoff coverage depends on runner timing — tests/watch-run.bats:84 — Assert the sleep arguments directly, exercise the zero guard, and update the coverage table.
- The status-retention test allows recovery to hide the regression — tests/watch-run.bats:261 — Return one valid status followed only by errors until timeout, then assert the error and retained status.
- The poll ID is unchecked — tests/helpers/stubs/gh:185 — Require the fixture's selected run ID in the exact-commit test.
- The commit mismatch guard is redundant — tests/helpers/stubs/gh:132 — Keep only the inequality against the required SHA.

VERIFY:

- Duplicate dispatch completions — Compare `ended_at` for IDs `237a6ee3` and `ff244da2` with their original dispatch completion records before correcting either metrics copy.

KNOWN:

- (none)

R1: fail
R2: fail
R3: pass
R4: fail
R6: pass
R7: pass
R8: pass
R9: fail
R10: fail
R11: pass
R12: pass
R13: pass

D1: pass
D2: pass
D3: pass
D4: pass
D5: pass

## Carl

Gemini (copilot backend). Carl read the context, diff and pack, ran
`tests/watch-run.bats` and `bats tests/*.bats`, ran shellcheck on
`watch-run.sh` (clean), and inspected the gh stub and `tests/README.md`.

One finding:

[CARL] 🟡 notify timeout runs after the last-status print, allowing notification diagnostics to separate last status from the RESULT line | File: skills/watch-ci/scripts/watch-run.sh:53 | Task: 3

(Merged into R1 by suffix-stripped citation matching; see the consolidation note
above. His `bats tests/*.bats` failures in `tests/resolve-base.bats` are a
sandbox git-config artefact, see the Carl environment note.)

R1: pass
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

Verdict: 17 findings
Tests: 104 passed, 0 failed, 0 skipped (suite run this cycle)
