---
prd: docs/dev/project-management/prds/wip/00015-fix-github-state-output-v1.md
review: 1
date: 2026-12-24
head_sha: 45e73c08a9cf1be9e1b60bbbd404a4636d7ab2e2
codex_thread_id: 01a2a8ca-f38c-7050-af42-c05f55a58266
reviewers: alice,blake,bob
agents:
  alice: available
  blake: available
  bob: available
  carl: unavailable
dispatch_rows:
  bob: 31d59586
  carl: e3d2853e
---

# Review: 00015-fix-github-state-output-v1

Diff range: `80d234d8bfe5acb9c072e82438457baa19304381..45e73c08a9cf1be9e1b60bbbd404a4636d7ab2e2`

codex_rung_guard: not fired

## Review Summary

Reviewed: 8 completed tasks. PRD checked: 00015-fix-github-state-output-v1. No Critical or High finding.

- Alice: available (Claude, consensus lens)
- Blake: available (Claude, blind lens, PRD only)
- Bob: available (codex, doubt and de-slop lens, inlined prompt)
- Carl: unavailable, `gemini-run` exit 1 twice, `backend=copilot model=gemini-3.8-flash`, stderr `Model "gemini-3.8-flash" is not available`. Not exit 4, so no batch latch was written.

Notes:

- R3 and R10 are the same defect at two locations; the script kept them apart because the cited files differ. R16 and R18 are also one defect, which PRD 00003 (on hold) owns.
- R4 and R17: the shellcheck success criterion is not met locally. The `-S warning` run reports only SC2337 at `dev/bin/lint-plugin:178` and `:181`, a file this PRD does not touch; the warning is already in the batch deferred JSON. The changed script, stub and bats file are clean.
- Pipe characters inside the R5 and R6 cells were reworded so that the table parses.
- The fail-first replay was skipped: no replay command was passed, because the suite is bats, not pytest. The tautology check covered 0 test functions for the same reason.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [3/3] | 🟡 | Current-branch block is untested for fixes 2 and 3: restoring the old jq field order and `read` order there, or the old `--log-failed` excerpt with `--repo` added, keeps the tests green (checked by reading, not by running). The PRD requires both blocks. Give the branch fixture a workflow name with spaces, then assert the whole `Run` line and a `--- job:` header under the branch failures | tests/github-state.bats:173 | 3 | ALICE, BLAKE, BOB |
| R2 | [3/3] | 🟡 | CHANGELOG has six `**catchup**:` bullets under `### Fixed` for these fixes; the PRD must-have and the task 8 contract require one entry for all six | CHANGELOG.md:22 | 8 | ALICE, BLAKE, BOB |
| R3 | [2/3] | 🟡 | New log-helper behaviors have no test: the 3-job cap (a PRD requirement), both `(could not fetch logs)` paths (including surviving `set -e`) and the last-100-lines fallback. This puts github-state.sh at 78%, below the README's 80% target. The stub knobs `GH_STUB_JOBS_FAIL` and `GH_STUB_LOG_FAILED_FAIL` already cover the two failure paths | skills/catchup/scripts/github-state.sh:116 | 4 | ALICE, BLAKE |
| R4 | [2/3] | 🟡 | PRD success criterion "shellcheck commands exit 0" is not met with the local shellcheck: SC2337 at lines 178 and 181 of a file this diff does not change (pre-existing). The changed script, stub and bats file raise no warnings | dev/bin/lint-plugin:178 | general | ALICE, BLAKE |
| R5 | [1/3] | 🟡 | Simplification: `[ -n "$job_id" ] or continue` cannot fire, because an empty `$jobs` already returns above and each jq line starts with a `databaseId`. Delete it, along with branch 23 in the tests/README.md table | skills/catchup/scripts/github-state.sh:117 | 4 | ALICE |
| R6 | [1/3] | 🟡 | Simplification: the new empty-conclusion branch repeats the query-or-raw `if/else` used by `repo view`. Replace the six lines with `jq -c '.[0].conclusion = ""' "$FIX/runs.json"` piped to `jq -r "${query:-.}"` | tests/helpers/stubs/gh:156 | 1 | ALICE |
| R7 | [1/3] | 🟡 | Fix 6 passes `--repo OWNER/REPO` with no host (`nameWithOwner` omits it), so gh uses its default host instead of the git remote's. On GitHub Enterprise with more than one configured host, the data calls can hit github.com and print `?` or `(none)`, or read a same-named repo, under a correct-looking header. The PRD's own wording asks for this form. Inferred from `gh help environment`, not run against a GHE host. | skills/catchup/scripts/github-state.sh:23 | 6 | BLAKE |
| R8 | [1/3] | 🟡 | A failed `git branch --show-current` now terminates the survey silently under `set -e`. Handle command failure explicitly and retain the fallback for successful empty output. | skills/catchup/scripts/github-state.sh:28 | 2 | BOB |
| R9 | [1/3] | 🟡 | Both stub job logs contain only two lines. Printing the entire log or using `tail -100` passes the excerpt assertions. Add surrounding lines and assert the 25-before and 2-after boundaries. | tests/helpers/stubs/gh:209 | 4 | BOB |
| R10 | [1/3] | 🟡 | New log handling leaves both fetch failures, the three-job limit and the marker-free fallback untested. Add regression cases for branches 20, 22, 25 and 26, then update the documented 78% coverage. | tests/README.md:106 | 4 | BOB |
| R11 | [1/3] | 🟡 | The master-failure stub also matches branches such as `master-backup`. Reuse the existing branch argument parser and compare the extracted value exactly. | tests/helpers/stubs/gh:151 | 1 | BOB |
| R12 | [1/3] | 🟡 | The job fixture ignores the requested run ID. Both failure blocks can retrieve the same run's jobs without failing a test. Give runs 9101 and 9001 distinct jobs and assert each block's run ID and excerpts. | tests/helpers/stubs/gh:222 | 4 | BOB |
| R13 | [1/3] | 🟡 | The default and current branch blocks duplicate the changed query, field parsing and log dispatch. Extract a shared `print_branch_failures` function and retain the existing current-branch guard. | skills/catchup/scripts/github-state.sh:135 | general | BOB |
| R14 | [1/3] | ⚪ | Unspecified additions: a new output line `(no failed jobs listed)`, a fourth stub knob `GH_STUB_NO_FAILED_JOBS`, an extra bats test, and a new function `print_failed_job_logs` although the PRD says "New symbols: none". `GH_STUB_EMPTY_REVIEW` also changes `run list`, beyond its described `pr view` role. | skills/catchup/scripts/github-state.sh:112 | 3 | BLAKE |
| R15 | [1/3] | ⚪ | The re-enumerated table marks branch 11 (default branch prints `(none)`) as covered, but neither cited test asserts `(none)`; both check only headers. This contradicts the file's own definition of "Covered". | tests/README.md:94 | general | BLAKE |
| R16 | [1/3] | ⚪ | Fail-open error path, probably older than this PRD: if `gh run list` fails (network, expired token, rate limit), both failure blocks print `(none)`, which reads as green CI. The PRD assigns `(unavailable: ...)` markers to PRD 00003, which has not landed here. | skills/catchup/scripts/github-state.sh:137 | general | BLAKE |
| R17 | [1/3] | ⚪ | Cannot statically verify the ShellCheck success criterion. Run both commands from the CI `Lint shell scripts` step and confirm exit 0, including the reported pre-existing SC2337 warning. | .github/workflows/ci.yml | general | BOB |
| R18 | [1/3] | ⚪ | Existing `gh` failure fallbacks can still report unavailable data as empty results. PRD 00003 owns that behavior and remains on hold. | skills/catchup/scripts/github-state.sh:135 | general | BOB |

## Alice

Six findings (R1 to R6).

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

Eight findings (R1 to R4, R7, R14, R15, R16).

```
B1: fail
B2: pass
B3: pass
B4: pass
B5: pass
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
```

## Bob

FIX (8): R1, R2, R8, R9, R10, R11, R12, R13.
VERIFY (1): R17, not queued, because it names two commands by reference and not one exact command. Its check ran during this review (see Notes).
KNOWN (1): R18.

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

`tests/lib/bats-core/bin/bats tests/` at HEAD `45e73c0`: plan 1..218, 218 ok, 0 not ok, 0 skipped, exit 0. `autopilot review-stage` ran the suite but cannot parse TAP counts, so the counts come from its log, `docs/dev/tmp/gate-00015c1.log`.

Verdict: 18 findings
Tests: 218 passed, 0 failed, 0 skipped (suite run this cycle)
