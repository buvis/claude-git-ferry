---
prd: docs/dev/project-management/prds/wip/00005-watch-ci-poll-script-v1.md
review: 1
date: 2026-12-14
head_sha: 2eb93d87d9faa651de596afdf9b28fe32c1b4eca
codex_thread_id: 01a27218-42d2-7011-a396-8f152e291741
reviewers: alice,blake,bob,carl
agents:
  alice: available
  blake: available
  bob: available
  carl: available
dispatch_rows:
  bob: 237a6ee3
  carl: ff244da2
---

# Review: 00005-watch-ci-poll-script-v1

Diff range: `a8d0479bec1cbc8588cae7991a835059625f7e1b..2eb93d87d9faa651de596afdf9b28fe32c1b4eca`

codex_rung_guard: not fired

## Review Summary

Reviewed: 5 completed tasks (original plan, no rework tasks yet)
PRDs checked: 00005-watch-ci-poll-script-v1

Cycle 1, full review over the PRD's whole work range (`state.work_start_sha`).
All four reviewers ran: Alice (consensus), Blake (blind, PRD-only), Bob (codex,
doubt rubric D1-D5 + de-slop), Carl (gemini). No ledger existed on cycle 1, so
`consolidate_findings.py` ran without `--ledger`.

pack: ok

Mechanical test checks: the tautological-test detector checked 0 test functions
in 0 test files (it parses Python only; this project's tests are bats), and the
fail-first replay was skipped (no `--replay-cmd` applies to a bats suite). No
`[MECH]` findings were available to absorb.

Consolidation note (fail loud): `consolidate_findings.py` merged row R1 across
eight distinct citations in `skills/watch-ci/scripts/watch-run.sh` after suffix
stripping, which folded the separate "gh errors are swallowed" defect (raised by
all four reviewers) into the rate-limit/timeout row. That defect is restored
below as its own row R23 so the rework cannot lose it.

Decision-gate merge note (fail loud): the same under-merging left two defects
split across two refs each, which the mechanical single-voice gate would have
discarded as one-voice rows. The gate merged them on issue text plus file, as
its matching rule allows, and raised their consensus accordingly: Bob's R12
(tests/README.md coverage table) into R6, and Blake's R9 (unrecognized
conclusion collects no failure logs) into R7. R9 and R12 therefore carry
`classification: discard` with reason "merged into R7 / R6", not "single-voice":
their substance is reworked under the merged rows.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [4/4] | 🟠 | `poll_run` skips the timeout check on a rate-limit hit. The `continue` comes before the `SECONDS >= WATCH_CI_TIMEOUT_SECONDS` check. If every poll is rate limited, the loop never reaches the timeout and never emits `RESULT: timeout`. It also ignores a `completed` status that arrives in the same response. The design says a rate-limited run "still respects WATCH_CI_TIMEOUT_SECONDS". Fix: run the timeout check before the rate-limit `continue`, or restructure so both paths pass through it, and cap sleeps to the remaining budget. | skills/watch-ci/scripts/watch-run.sh:244 | 3 | ALICE, BOB, BLAKE, CARL |
| R2 | [3/4] | 🟡 | The rate-limit test cannot distinguish doubling from no doubling. With POLL=1, TIMEOUT=2 and a rate limit on call 1, a script that sleeps 1s every time also ends in `RESULT: timeout` at 2s. The test only asserts `RESULT: timeout`, so it would pass against code with no backoff. The 0-to-1 guard is untested. The README table marks branch 6 as covered on the strength of this test. Fix: stub a call log or timestamps and assert the first gap is at least 2s. | tests/watch-run.bats:576 | 2 | ALICE, BOB, CARL |
| R3 | [3/4] | 🟡 | The injection test's canary check is vacuous. The branch is `feat/$(touch;canary)`, which runs `touch` with no operand and a nonexistent `canary` command. Even if the branch were evaluated, no `canary` file would be created, so `[ ! -f .../canary ]` cannot fail. The literal `grep -qF` on the curl log does bind. The spec also asked that the fake `notify.py` receive the name as written, and only the curl path is asserted. Fix: use a ref-legal payload that creates the file, for example `feat/$(touch${IFS}canary)`, and also assert the `notify.py` args. | tests/watch-run.bats:674 | 2 | ALICE, BOB, CARL |
| R4 | [2/4] | 🟡 | No test proves the run is resolved by commit. The gh stub ignores `--commit` entirely, so the "detached HEAD resolves the run by commit" test would pass with a `--branch`-based script. Fix: make the stub fail or return `[]` when `--commit` is absent or does not equal HEAD, or log its args and assert them, and require the selected run ID on the poll. | tests/watch-run.bats:613 | 2 | ALICE, BOB |
| R5 | [1/4] | 🟠 | Timeout never calls `notify`. The `timeout` branch exits before the main flow's `notify`. The contract says `notify` takes `success\|failure\|cancelled\|timeout` and the main flow notifies on timeout and no_runs. A timed-out watch therefore sends no notification, and no test covers it. | skills/watch-ci/scripts/watch-run.sh:257 | 3 | ALICE |
| R6 | [2/4] | 🟡 | (Gate merge: Bob's R12 row on tests/README.md:187 is the same defect, so the coverage table is corrected with these tests.) These branches are untested: `cancelled`, an unrecognized conclusion, the `(unavailable: ...)` markers in `report_failure`, timeout and no_runs notification, and gh-not-installed. The stub knob `GH_STUB_LOG_FAILED_FAIL` exists but no test uses it. The PRD's own Test Strategy covers the log-fetch error case ("a log-fetch error prints an (unavailable: ...) marker"), so that gap is not optional. | tests/watch-run.bats:1 | 2 | ALICE, BOB |
| R7 | [2/4] | 🟡 | (Gate merge: Blake's R9 row on skills/watch-ci/scripts/watch-run.sh:149 is the same defect; SKILL.md's claim that failed-job output sits above the RESULT line is false in this case.) An unrecognized conclusion prints `RESULT: failure` but notifies with the raw token. Such conclusions include `skipped`, `neutral`, `timed_out` and `startup_failure`, and an empty one gives the notification "CI ". `report_failure` is also skipped, so the user gets no detail. Fix: decide the mapping explicitly and pass the same token to `notify` and the RESULT line. | skills/watch-ci/scripts/watch-run.sh:337 | 3 | ALICE, BLAKE |
| R8 | [1/4] | 🟡 | SKILL.md tells the agent to pass a Bash timeout above 900s, but the Bash tool's foreground maximum is 600000 ms (10 min). The documented default cannot be honored in the foreground. Fix: tell the agent to run it in the background, or to lower `WATCH_CI_TIMEOUT_SECONDS` to fit the tool ceiling. | skills/watch-ci/SKILL.md:16 | 4 | ALICE |
| R9 | [1/4] | 🟡 | A completed run with an unrecognized conclusion (timed_out, skipped, neutral, action_required) is reported as `RESULT: failure`, but no failure logs are collected. SKILL.md then tells the agent that failed-job output sits above the RESULT line, which isn't true in this case. | skills/watch-ci/scripts/watch-run.sh:149 | Phase 1 | BLAKE |
| R10 | [1/4] | 🟡 | Timeout and no-runs exit inside helper functions and skip the notification step required by the specified main flow. | skills/watch-ci/scripts/watch-run.sh:37 | 3 | BOB |
| R11 | [1/4] | 🟡 | Timing overrides reach Bash arithmetic without validation. Bash evaluates arithmetic expressions in these values, and invalid values can abort the script before its final `RESULT:` line. | skills/watch-ci/scripts/watch-run.sh:8 | 3 | BOB |
| R12 | [1/4] | 🟡 | The suite omits the required `cancelled` outcome and both failure-detail fetch errors. The 82% coverage table also counts the untested zero-interval guard as covered and omits the two fetch-error branches. | tests/README.md:187 | general | BOB |
| R13 | [1/4] | 🟡 | The final `elif` in `notify` can only run after `reason` has been assigned a nonempty value, so its body is dead. | skills/watch-ci/scripts/watch-run.sh:117 | 3 | BOB |
| R14 | [1/4] | 🟡 | Simplification: redundant check for GH_STUB_LOG_FAILED_FAIL in gh stub log-failed branch after line 154 already exited on it | tests/helpers/stubs/gh:157 | 1 | CARL |
| R15 | [1/4] | 🟡 | Simplification: redundant file execution test [[ -x \|\| -f ]] when python3 only requires regular file [[ -f ]] | skills/watch-ci/scripts/watch-run.sh:108 | 3 | CARL |
| R16 | [1/4] | 🟡 | Simplification: polling loop allocates and removes mktemp file each iteration instead of reusing a single temp file | skills/watch-ci/scripts/watch-run.sh:47 | 3 | CARL |
| R17 | [1/4] | 🟡 | Notification reason check `[[ -z "${NTFY_URL:-}${NTFY_TOPIC:-}" ]]` fails to report missing config when only one NTFY var is set | skills/watch-ci/scripts/watch-run.sh:123 | 3 | CARL |
| R18 | [1/4] | ⚪ | Dead condition in the gh stub: after `exit 1` on `GH_STUB_LOG_FAILED_FAIL`, the `\|\| -n "${GH_STUB_LOG_FAILED_FAIL:-}"` term can never be true. The new knobs (`GH_STUB_NO_RUNS`, `GH_STUB_NO_RUNS_ONCE`, `GH_STUB_RUN_SEQUENCE`, `GH_STUB_RUN_SEQUENCE_STATE`, `GH_STUB_RATE_LIMIT_ON_CALL`, `GH_STUB_LOG_FAILED_FAIL`, `GH_STUB_RUN_LIST_STATE`) are missing from the header comment. | tests/helpers/stubs/gh:9 | 1 | ALICE |
| R19 | [1/4] | ⚪ | The WATCH_CI_RETRY_SECONDS env var is not named in the PRD. The Risks section ("all intervals env-overridable") covers it, so Blake judged it acceptable. | skills/watch-ci/scripts/watch-run.sh:10 | Phase 1 | BLAKE |
| R20 | [1/4] | ⚪ | The SKILL.md invocation is unquoted (`${CLAUDE_SKILL_DIR}/scripts/watch-run.sh`), while the PRD shows it quoted. A skill directory path containing spaces would break it. | skills/watch-ci/SKILL.md:16 | Phase 2 | BLAKE |
| R21 | [1/4] | ⚪ | `jq` is now a hard runtime dependency of the script. It is not checked in the prerequisites block, so a missing `jq` degrades silently to `no_runs` or an eventual timeout. | skills/watch-ci/scripts/watch-run.sh:28 | Phase 1 | BLAKE |
| R22 | [1/4] | ⚪ | The skill error table omits the required missing-`gh` case. | skills/watch-ci/SKILL.md:38 | 4 | BOB |
| R23 | [4/4] | 🟠 | A `gh` transport failure is swallowed instead of reported. `resolve_run` uses `2>/dev/null \|\| echo "[]"`, so any gh failure (no remote, network error) becomes `RESULT: no_runs` with no message; `poll_run` uses `\|\| echo "{}"` and discards stderr, so a hard failure becomes a full-length poll ending in "last status: unknown". The SKILL.md row "No GitHub remote \| Stop with message" is now false. Fix: print gh's stderr or an explicit `ERROR:` line on a non-zero exit that is not a rate-limit, and retain the last nonempty status across failed or empty responses. | skills/watch-ci/scripts/watch-run.sh:215 | 3 | ALICE, BOB, BLAKE, CARL |

## Alice

Consensus lens, implementation-aware. Ran `tests/watch-run.bats` (13/13 pass)
and `shellcheck -S warning` on the script (clean); did not run the full suite.
Raised R1, R5, R23, R2, R4, R3, R6, R7, R8, R18 and the discarded-stderr nit.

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

## Blake

Blind lens, PRD-only: he never saw the diff, the file list or the review
history, and located the code himself. Raised R1 (as the rate-limit timeout
escape), R23, R9, R19, R20, R21.

What he checked and found compliant: run resolution by commit with one retry
then `no_runs`; failed-job and log sections with `(unavailable: ...)` markers;
notify rule order and fall-through, quoted branch/repo, detached-HEAD short-hash
fallback; SKILL.md free of `sleep` / `every 30 seconds` / `poll again` /
`{branch}`; `skills/watch-ci/scripts/*.sh` in the ci.yml lint list; the four
CHANGELOG entries; the tests/README.md coverage table; 13/13 bats tests pass in
his narrow run. He did not run shellcheck.

B1: fail
B2: pass
B3: pass
B4: fail
B5: fail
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

## Bob

Doubt lens (codex, static-only sandbox), carrying the D1-D5 rubric and the
de-slop pass. Raised R1, R23, R10, R11, R2, R4, R3, R12, R13, R22 and the
"last valid status is lost" aspect now folded into R23.

R1: fail
R2: fail
R3: pass
R4: fail
R6: pass
R7: fail
R8: fail
R9: fail
R10: fail
R11: pass
R12: pass
R13: pass

FIX:
- Polling can overrun the deadline — skills/watch-ci/scripts/watch-run.sh:51 — Check the deadline on every path, cap sleeps to the remaining budget, and bound polling calls to that budget.
- GitHub errors are hidden — skills/watch-ci/scripts/watch-run.sh:26 — Distinguish a successful empty list from a failed lookup and report non-rate-limit polling errors before the final outcome.
- The last valid status is lost — skills/watch-ci/scripts/watch-run.sh:68 — Retain the last nonempty status across failed or empty responses.
- Early exits skip notifications — skills/watch-ci/scripts/watch-run.sh:37 — Route timeout and no-runs through the notification step and keep the last-status line immediately before `RESULT: timeout`.
- Timing overrides enter arithmetic unchecked — skills/watch-ci/scripts/watch-run.sh:8 — Validate bounded decimal integers before use and give invalid settings an explicit diagnostic.
- The backoff test allows backoff to regress — tests/watch-run.bats:71 — Record sleep arguments and assert interval growth, the zero guard, and timeout under repeated rate limiting.
- The detached-HEAD test allows wrong selectors — tests/watch-run.bats:107 — Require the exact full HEAD SHA in `--commit` and require the selected run ID on the poll.
- The canary test cannot detect reevaluation — tests/watch-run.bats:165 — Use a valid ref whose reevaluation would create a sentinel in the test repo, and assert literal arguments on both notification paths.
- The coverage table overstates coverage — tests/README.md:187 — Add cancellation and fetch-error cases, assert a single final `RESULT:` line, and update the table to match the tested branches.
- The notification fallback has dead code — skills/watch-ci/scripts/watch-run.sh:117 — Remove the unreachable `elif` and keep the existing diagnostic.
- The missing-`gh` case is undocumented in the skill — skills/watch-ci/SKILL.md:38 — Add the missing row with the script's diagnostic.

VERIFY:
- (none)

KNOWN:
- (none)

D1: pass
D2: pass
D3: pass
D4: pass
D5: pass

## Carl

Frontend & design specialist, generalist here (no UI surface in this diff).
Backend: copilot. Raised R1, R2, R3, R23, R6 (cancelled coverage), R14, R15,
R16, R17.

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

Verdict: 23 findings
Tests: 93 passed, 0 failed, 0 skipped (suite run this cycle)
