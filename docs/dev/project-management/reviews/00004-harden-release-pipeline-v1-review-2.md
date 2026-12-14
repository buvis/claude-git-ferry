---
prd: docs/dev/project-management/prds/wip/00004-harden-release-pipeline-v1.md
review: 2
date: 2026-12-14
head_sha: 37a6bbbe1e60a2f689c224063f1dabb4485c9c9b
codex_thread_id: 01a271d4-6f6e-7c33-ab37-f8327695c109
reviewers: alice,blake,bob,carl
agents:
  alice: available
  blake: available
  bob: available
  carl: available
dispatch_rows:
  bob: f8ba4d77
  carl: bd92434f
---

# Review: 00004-harden-release-pipeline-v1

Diff range: `88643c4c50b42ff48c6033263b11652fbe54c22a..37a6bbbe1e60a2f689c224063f1dabb4485c9c9b`

codex_rung_guard: not fired

## Review Summary

Reviewed: 8 completed tasks (3 original-plan, 5 cycle-1 rework tasks)
PRDs checked: 00004-harden-release-pipeline-v1

Cycle 2, incremental review scoped to the rework commits since cycle 1
(`--since 88643c4`), with Bob resuming his cycle-1 codex thread
(`--resume-thread 01a271d4`). The cycle-1 🔴 blocker (R2, dated CHANGELOG
headings) is **resolved and confirmed**: all four reviewers verified the new
`opens()` predicate, and Carl ran `dev/bin/print-release-notes 0.5.2`, `0.5.1`
and `0.1.0` directly against the real CHANGELOG.md with output.

Pack: ok. Consolidation: `consolidate_findings.py` (script, not model-side).

Test gate: `review-stage`'s own run produced a non-counts line ("counts
unavailable"), and `autopilot verify` exited 3 at the same HEAD for the same
reason: `dev/bin/release-checks` emits bats TAP output with no PASS/FAIL/SKIP
summary line for the parser to read. The counts below were read from the TAP
plan and result lines of the verify run's own log
(`docs/dev/tmp/gate-37a6bbb.log`: `1..80`, 80 `ok`, zero `not ok`, zero skips,
exit 0). Stated plainly because the counts were derived from the log, not
parsed by the gate.

### Consolidation caveats (fail loud)

`consolidate_findings.py` merged two groups after line-suffix stripping, and
the second merge folds four genuinely distinct findings into one row:

- **R1** absorbed Blake's `tests/README.md:195`, Bob's `tests/README.md:202`
  and Carl's `tests/README.md:189`. All three name the same defect (the stale
  branch-coverage table), so this merge is correct and the `[4/4]` cell is real.
- **R2** absorbed four distinct test-quality defects that all cite
  `tests/print-release-notes.bats`:
  1. the duplicated inventory `sed` expression that never calls the extractor
     (ALICE :356, BOB :352) — the row's own text;
  2. **the two `mapfile -t` uses requiring Bash 4, which breaks the release
     gate on macOS Bash 3.2** (ALICE :395, BOB :356) — Bob raised this at 🟠,
     and it is the reason this row carries 🟠 severity;
  3. the dated-prefix regression test that also passes against the pre-change
     extractor (BOB :324);
  4. the untested `ENVIRON["HEADING"]` hardening from cycle-1 R3 (ALICE, no
     line).
  Each is tracked explicitly in the rework scope; none is dropped because of
  the merge.

### Auto-dismissed (ledger)

- [BLAKE] ⚪ The shellcheck gate is a fixed file list, not "all *.sh under skills/**/scripts/ and dev/bin/". It lists only the catchup and review-deps-prs script globs, so future skill script directories need manual additions. It matches the CI list exactly (.github/workflows/ci.yml:32-41), which is what the PRD's "same file set CI lints" requires. It omits lib/resolve-base.sh, as CI does. | File: dev/bin/release-checks:24 — single-voice; the design's Review log already settled this deliberately
- [BLAKE] ⚪ The bats gate runs before the shellcheck gate ... Nothing is skipped silently. | File: dev/bin/release-checks:10 — matched the cycle-1 `safe.bareRepository` ledger entry on file alone. **This dismissal is a mismatch**: Blake's note reports no defect at all (it confirms the gate ordering and fails loudly), while the ledger entry it matched is Carl's unrelated sandbox failure. Recorded here rather than left silent; nothing is lost, because the dismissed note raises no issue.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [4/4] | 🟠 | tests/README.md was not re-enumerated for the rework, although the design lists it under Module placement and names four counters to update. The `dev/bin/print-release-notes` table (tests/README.md:189-202) still describes the removed `grep -qxF` / `$0 == heading` branches ("No line equals `## [<version>]` exactly", "exact full-line equality"). It still reports "8/8 = 100%". The Summary row (:221) and the prose at :223 are stale too. The dated-suffix whitelist, the repeated-heading guard, the exit-9 not-found signal, the trailing newline and the real-CHANGELOG test are missing. The awk-read-failure branch is not listed as uncovered. The table now misdescribes the code and claims coverage of branches that no longer exist. The same drift is what let the cycle-1 blocker ship. | tests/README.md:189 | 5 | ALICE, BLAKE, BOB, CARL |
| R2 | [2/4] | 🟠 | Test-quality cluster in the new bats cases (four distinct defects, see Consolidation caveats): the real-CHANGELOG inventory test duplicates test 7's `sed` expression and never calls the extractor, so it binds only to its own copy (:356, :395); both inventory tests use `mapfile -t`, which needs Bash 4 while macOS ships Bash 3.2, so the release gate goes red for a maintainer on the system shell (:356, :395); the dated-prefix regression test also passes against the pre-change extractor, so it does not pin the new behaviour (:324); and the `ENVIRON["HEADING"]` hardening has no test at all, so a revert to `awk -v` goes unnoticed. | tests/print-release-notes.bats:356 | 5 | ALICE, BOB |
| R3 | [1/4] | 🟡 | The extractor accepts more than the PRD's stated "## [X.Y.Z]" heading. It also opens on "## [X.Y.Z] - YYYY-MM-DD" (and whitespace-only trailing text). This is needed because the real CHANGELOG uses dated headings (CHANGELOG.md:14-74), so it is justified. The PRD text does not mention it, and the unspecified behaviour is a small scope extension. | dev/bin/print-release-notes:36 | 2 | BLAKE |
| R4 | [1/4] | 🟡 | The rewritten not-found diagnostic still echoes embedded newlines from the version argument, breaking the one-line stderr contract | dev/bin/print-release-notes:51 | 4 | BOB |
| R5 | [1/4] | 🟡 | `set +e` and `set -e` toggle error handling around the awk call. A guarded assignment can capture the same status while keeping error handling enabled | dev/bin/print-release-notes:33 | 4 | BOB |
| R6 | [1/4] | ⚪ | The header comment of the bats file still says "newest section ends at EOF, every other section ends at the next heading" and "Exact-string heading match" (tests/print-release-notes.bats:4-7). This is backwards, and the dated-heading predicate is not described. The cycle-1 discard reason was "the R2 rework rewrites this header comment anyway". Only the script header was rewritten, so that reason no longer holds. | tests/print-release-notes.bats:7 | 5 | ALICE |
| R7 | [1/4] | ⚪ | No rework commit records direct-invocation evidence for the cycle-1 R5 negative cases. It is closed by recording the three runs in the task completion note. | dev/bin/release-checks:10 | 8 | ALICE |
| R8 | [1/4] | ⚪ | The extra `shellcheck --shell=bash -S warning tests/*.bats` and the tests/helpers files go beyond the PRD's literal file set. They mirror CI, so this is acceptable. | dev/bin/release-checks:30 | 3 | BLAKE |
| R9 | [1/4] | ⚪ | Prior finding R5 remains open in the supplied completion record. The green preflight run does not record the three required negative checks | dev/bin/release-checks:10 | 8 | BOB |
| R10 | [1/4] | ⚪ | Both dispatch logs record two completions for each cycle-1 reviewer ID, with conflicting elapsed times | docs/dev/project-management/autopilot/ledger/dispatch-metrics.jsonl:48 | general | BOB |

## Cycle-1 blocker: resolved

The cycle-1 🔴 (R2) is fixed and independently confirmed this cycle:

- `opens()` (dev/bin/print-release-notes:52-59) accepts the bare heading, a
  whitespace-only suffix and ` - YYYY-MM-DD`, and rejects `-draft` / ` - draft`.
- `!found &&` prevents a repeated identical heading from re-opening a section.
- Carl ran the script against the real `CHANGELOG.md` for 0.5.2, 0.5.1 and
  0.1.0 and got section bodies, where cycle 1 got exit 1 for every release.
- New bats cases 64-71 cover dated open, dated-at-EOF, shorter-prefix
  rejection, spaced draft, the real-CHANGELOG inventory, repeated headings, the
  single trailing newline, and every released version extracting.

## Carl's `safe.bareRepository` report (recurrence)

Carl's own `dev/bin/release-checks` run again exited 1 on `not ok 72` and
`not ok 80` in `tests/resolve-base.bats`
(`fatal: cannot use bare repository ... (safe.bareRepository is 'explicit')`),
while this session's gate run at the same HEAD was 80 ok / 0 not ok / exit 0.
Same cause as cycle 1 (the reviewer sandbox's git setting against PRD 00002's
bare fixture remotes), already a settled discard; Carl did not re-raise it as a
finding this cycle. Every `print-release-notes` test (47-71) passed in his run.

## Alice

[ALICE] 🟠 tests/README.md was not re-enumerated for the rework, although the design lists it under Module placement and names four counters to update. | File: tests/README.md:189 | Task: 5
[ALICE] 🟡 The real-CHANGELOG inventory test copies test 7's `sed` expression and never calls the script, so it binds only to its own copy. | File: tests/print-release-notes.bats:356 | Task: 5
[ALICE] 🟡 The `ENVIRON["HEADING"]` hardening has no test; a revert to `awk -v` would go unnoticed. | File: tests/print-release-notes.bats | Task: 5
[ALICE] 🟡 Both `mapfile -t` uses need Bash 4, while macOS ships Bash 3.2; the release gate now runs these tests. | File: tests/print-release-notes.bats:395 | Task: 5
[ALICE] ⚪ The bats header comment is still backwards about which section ends at EOF and omits the dated-heading predicate. | File: tests/print-release-notes.bats:7 | Task: 5
[ALICE] ⚪ No rework commit records direct-invocation evidence for the negative release-checks cases. | File: dev/bin/release-checks:10 | Task: 8

Alice verified every cycle-1 finding against the code: R1, R2/R2b, R6, R7
resolved; R3 resolved in code but untested; R4 resolved; R5 still unevidenced.
She ran no tests, using the supplied gate result.

R1: fail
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

## Blake

[BLAKE] 🟡 tests/README.md coverage table is stale against the script: rows 3 and 4 still describe exact full-line matching, the dated/draft/repeated-heading branches have no row, and the "8 branches, 100%" figure undercounts. Documentation drift only; the tests themselves cover the branches. | File: tests/README.md:195 | Task: 2
[BLAKE] 🟡 The extractor accepts more than the PRD's stated heading form (dated and whitespace-suffixed headings). Justified by the real CHANGELOG, but unspecified in the PRD. | File: dev/bin/print-release-notes:36 | Task: 2
[BLAKE] ⚪ The extra `tests/*.bats` shellcheck pass and the helper files go beyond the PRD's literal file set; they mirror CI, so acceptable. | File: dev/bin/release-checks:30 | Task: 3

Blake ran `tests/print-release-notes.bats` narrowly: 25 tests, all pass. He
checked the error cases (missing version, empty or whitespace-only section,
missing file, wrong argument count) exit 1 with one stderr line and empty
stdout, and confirmed the absent CHANGELOG entry is correct per the PRD's
scope note. No functional defects found. Two further low notes of his were
auto-dismissed against the ledger (see above).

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

## Bob

[BOB] 🟠 The two new inventory tests use `mapfile`, which is unavailable in macOS Bash 3.2. Running the release gate with that shell fails in the test suite | File: tests/print-release-notes.bats:356 | Task: 5
[BOB] 🟡 The rework adds an awk error branch, but the coverage table still reports 8/8 and omits that branch | File: tests/README.md:202 | Task: 4
[BOB] 🟡 The new dated-prefix test passes against the prior extractor because that extractor rejects the shorter version and the full dated heading alike | File: tests/print-release-notes.bats:324 | Task: 5
[BOB] 🟡 The inventory fixture tests a copy of the `sed` expression and never calls the extractor, so it cannot detect disagreement on tab-delimited dates or drift in the real-file test | File: tests/print-release-notes.bats:352 | Task: 5
[BOB] 🟡 The rewritten not-found diagnostic still echoes embedded newlines from the version argument, breaking the one-line stderr contract | File: dev/bin/print-release-notes:51 | Task: 4
[BOB] 🟡 `set +e` and `set -e` toggle error handling around the awk call. A guarded assignment can capture the same status while keeping error handling enabled | File: dev/bin/print-release-notes:33 | Task: 4
[BOB] ⚪ Prior finding R5 remains open in the supplied completion record. The green preflight run does not record the three required negative checks | File: dev/bin/release-checks:10 | Task: 8
[BOB] ⚪ Both dispatch logs record two completions for each cycle-1 reviewer ID, with conflicting elapsed times | File: docs/dev/project-management/autopilot/ledger/dispatch-metrics.jsonl:48 | Task: general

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

FIX:
- Bash 3.2 cannot run the inventory tests — tests/print-release-notes.bats:356 — Replace both `mapfile` calls with a checked `sed` capture and a Bash 3.2-compatible `read` loop.
- Coverage still describes the old extractor — tests/README.md:202 — Re-enumerate the branches, record the uncovered awk error path, and update the summary totals.
- The dated-prefix regression test passes on the old extractor — tests/print-release-notes.bats:324 — Assert that the same fixture rejects `0.5` and extracts `0.5.0`.
- The inventory fixture cannot detect extractor or parser drift — tests/print-release-notes.bats:352 — Share one inventory parser between the two tests and assert the extractor returns the exact tab-delimited section body from the fixture.
- Multiline arguments break the stderr contract — dev/bin/print-release-notes:51 — Reject newline-containing version arguments before heading construction. Assert exit 1, empty stdout, and one stderr line.
- The awk call changes shell-wide error handling — dev/bin/print-release-notes:33 — Initialize `awk_status=0` and capture failure with `NOTES=$(...) || awk_status=$?`.

VERIFY:
- Close prior finding R5 by recording the result of `bash dev/bin/release-checks` in three isolated cases. Force one Bats test to fail, omit ShellCheck from `PATH` while keeping the other tools available, and rename `tests/`. Confirm each run exits nonzero and emits the corresponding diagnostic.

KNOWN:
- Duplicate terminal dispatch rows belong to Autopilot telemetry and do not affect the release hook or extractor.

D1: pass
D2: pass
D3: pass
D4: pass
D5: pass

## Carl

Backend: copilot, model gemini-3.8-flash (via `gemini-run.sh`), exit 0, non-empty output.

[CARL] 🟡 Branch coverage table in tests/README.md was not updated during rework and still documents obsolete pre-rework branches | File: tests/README.md:189 | Task: 2

Carl ran the extractor against the real CHANGELOG.md for 0.5.2, 0.5.1 and
0.1.0 (all extracted), ran the full gate (80 tests; only the two sandbox-only
`resolve-base` failures), ran `tests/print-release-notes.bats` alone (all
pass), ran both shellcheck invocations clean, and probed the empty-section and
command-substitution edge cases.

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

## Verification-check queue

None queued. Bob's single VERIFY item is a multi-step manual procedure across
three isolated checkouts, not one exact runnable command, so it is not queued
("not queued: command shape"). It stays an ordinary finding (R7/R9) and is
classified normally. No doubt lens with FIX/VERIFY/KNOWN buckets other than
Bob ran this cycle (Eve inactive, `doubt_reviewer: codex`, guard not fired).

## Mechanical test checks

No `[MECH]` findings. The tautological-shape detector checked 0 test functions
in 0 files, and the fail-first replay did not run: `--replay-cmd` was not
passed because this project's suite is bats, not pytest, and
`replay_tests_against_base.py` only reads Python test files. Stated plainly
rather than read as a clean replay. Carl's and Bob's own analysis supplies the
fail-first evidence gap for the new bats cases: two of them (the dated-prefix
test and the inventory test) are reported to pass against the pre-change code,
and both are folded into R2.

## Carried-forward checks

None. Cycle 1 queued no verification checks
(`00004-harden-release-pipeline-v1-checks-1.json` does not exist), so nothing
was carried forward.

Verdict: 10 findings
Tests: 80 passed, 0 failed, 0 skipped (suite run this cycle)
