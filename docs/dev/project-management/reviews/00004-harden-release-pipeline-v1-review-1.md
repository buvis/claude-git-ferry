---
prd: docs/dev/project-management/prds/wip/00004-harden-release-pipeline-v1.md
review: 1
date: 2026-12-14
head_sha: 88643c4c50b42ff48c6033263b11652fbe54c22a
codex_thread_id: 01a271d4-6f6e-7c33-ab37-f8327695c109
reviewers: alice,blake,bob,carl
agents:
  alice: available
  blake: available
  bob: available
  carl: available
dispatch_rows:
  bob: 3d97ba95
  carl: bb049975
---

# Review: 00004-harden-release-pipeline-v1

Diff range: `2e5e460facb03c37aa3b42cb27f6104569214564..88643c4c50b42ff48c6033263b11652fbe54c22a`

codex_rung_guard: not fired

## Review Summary

Reviewed: 3 completed tasks (original plan, no rework tasks yet)
PRDs checked: 00004-harden-release-pipeline-v1

Cycle 1, full review over the PRD's whole work range. `state.work_start_sha` was
absent when this session entered the review gate (the build gate never captured
it); it was reconstructed as `2e5e460` — the batch's own `catchup_head_sha`, and
the commit immediately preceding this PRD's first work commit (`4a916f5`) — and
written to state before staging. Recorded here because the range was derived,
not read.

Pack: ok. Consolidation: `consolidate_findings.py` (script, not model-side).

### Consolidation caveats (fail loud)

`consolidate_findings.py` merged four groups of citations only after line-suffix
stripping, and two of those merges fold genuinely distinct findings together:

- **R2** absorbed Bob's separate `dev/bin/print-release-notes:29` finding ("a
  repeated version heading bypasses the stop check, so the extractor merges two
  sections into one release note"). That is a different defect from the dated-
  heading blocker. Its consensus cell therefore counts three of four reviewers
  partly by merge,
  and the repeated-heading defect is tracked explicitly in the rework scope below.
- **R5** absorbed Carl's `dev/bin/release-checks:19` finding (release-checks
  exits 1 under `safe.bareRepository=explicit` because two `resolve-base.bats`
  tests fail). That is unrelated to Alice's "could not verify Task 3 manually"
  note. Adjudicated separately below.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [4/4] | 🟡 | Final output drops the trailing newline: `printf '%s' "$TRIMMED"` where the design contract (docs/dev/project-management/designs/00004-harden-release-pipeline-v1-design.md, Interfaces & contracts) says `printf '%s\n' "$TRIMMED"`. The design says stdout should be clean text pipeable into `gh release create --notes-file -`, and the task text calls the contract verbatim. Fix: print with `'%s\n'`. No bats test pins it, because bats `$output` strips trailing newlines. Add a case that captures raw stdout (for example `[ "$(wc -c < out)" ...]` or `run --separate-stderr` plus a file redirect) and checks it ends in a newline. | dev/bin/print-release-notes:48 | 2 | ALICE, BLAKE, BOB, CARL |
| R2 | [3/4] | 🔴 | `print-release-notes` cannot extract any real CHANGELOG section. It opens a section only on exact full-line equality with `## [<version>]` (the `grep -qxF` and the awk `$0 == heading` check). Every real heading in CHANGELOG.md carries a date suffix, for example `## [0.5.2] - 2026-12-10` (CHANGELOG.md:14, :20, :26, :62). So `print-release-notes 0.5.2` takes the "no CHANGELOG section for version" exit 1 branch for every released version. I traced this by inspection and could not run the script, because the warden hook blocks it as an unknown command. The bats tests only use bare `## [X.Y.Z]` fixture headings, so they never see this. The tests also pin the wrong behavior: the "near-match draft heading" test treats a suffix after `]` as a non-match. The spec says the section runs "between `## [X.Y.Z]` and the next `## [`", which implies prefix matching, as the claude-plugins `[Unreleased]` pattern does. The publish step and the backfill that this tool exists for would fail on the real file. | dev/bin/print-release-notes:21 | 1 | BLAKE, BOB, CARL |
| R3 | [2/4] | 🟡 | `awk -v heading="$HEADING"` interprets backslash escapes in the value (`\t`, `\053`, and so on). So "never interpreted as a pattern" is not strictly true for a version containing a backslash. It fails closed: grep passes, awk mismatches, and the result is a "section is empty" error with exit 1, never wrong output. Hardening: pass the heading via `ENVIRON["HEADING"]` (export it for the awk call). Semver never contains a backslash, so this is optional. | dev/bin/print-release-notes:34 | 2 | ALICE, BOB |
| R4 | [2/4] | 🟡 | `.github/workflows/ci.yml` lints a fixed list that omits `dev/bin/release-checks` and `dev/bin/print-release-notes`. The new local gate lints them and CI does not, so CI will not catch shellcheck regressions in these two files. The PRD says "same file set CI lints", and the design accepts the duplication. Adding the two files to the CI list would keep the two lists in step. | .github/workflows/ci.yml:32 | 3 | ALICE, BLAKE |
| R5 | [2/4] | 🟡 | I could not verify the Task 3 manual cases by direct invocation: shadowing shellcheck off PATH, renaming tests/, and flipping a bats test to fail. The review sandbox (warden) blocks executing the scripts. I checked them by reading dev/bin/release-checks:10-32, which matches the design contract verbatim (the tests/ check is unconditional and first, and the file list is the CI list plus the two new files). The task completion note should state which cases were verified by direct invocation. | dev/bin/release-checks:10 | 3 | ALICE, CARL |
| R6 | [1/4] | 🟠 | The test suite gives false assurance for the real use case. No test uses the repo's actual dated heading format `## [X.Y.Z] - YYYY-MM-DD`. The README coverage table (tests/README.md:195-196) claims 100% of branches covered while the real input format is untested. Commit 3f867ea ("full-line heading match") appears to have introduced this regression. | tests/print-release-notes.bats:236 | 0 | BLAKE |
| R7 | [1/4] | 🟠 | Test suite only exercises synthetic undated headings, missing Keep a Changelog dated headings and masking real-repo extraction failure | tests/print-release-notes.bats:29 | 1 | CARL |
| R8 | [1/4] | 🟡 | A `grep` read error produces its own diagnostic followed by a misleading version-not-found message | dev/bin/print-release-notes:22 | 2 | BOB |
| R9 | [1/4] | 🟡 | The unknown-version and empty-section tests accept any one-line error, and the fixtures leave trimming of leading and trailing spaces or tabs untested | tests/print-release-notes.bats:42 | 1 | BOB |
| R10 | [1/4] | 🟡 | The fixture helper uses two random values for uniqueness that Bats already provides through its per-test temporary directory | tests/print-release-notes.bats:20 | 1 | BOB |
| R11 | [1/4] | ⚪ | The header comment contradicts the tests and the README. It says "newest section ends at EOF, every other section ends at the next heading". The tests at tests/print-release-notes.bats:101 and :116 (and the README table) have it the other way: newest ends at the next heading, oldest ends at EOF. The design doc contains the same error. Fix the comment. | tests/print-release-notes.bats:7 | 1 | ALICE |
| R12 | [1/4] | ⚪ | `release-checks` hardcodes `skills/catchup/scripts/*.sh` and `skills/review-deps-prs/scripts/*.sh`. The spec says "all `*.sh` under `skills/**/scripts/`". A new skill with scripts would silently go unlinted. The current files are all covered. | dev/bin/release-checks:25 | 2 | BLAKE |
| R13 | [1/4] | ⚪ | The supplied green preflight run covers the success path. The required negative runs and fail-first replay need separate evidence | N/A | general | BOB |

## Orchestrator verification of R2 (the blocker)

Not taken on reviewer word. Run directly in this session:

```
$ rg -n '^## \[' CHANGELOG.md
8:## [Unreleased]
14:## [0.5.2] - 2026-12-10
20:## [0.5.1] - 2026-10-25
...
$ dev/bin/print-release-notes 0.5.2
Error: no CHANGELOG section for version 0.5.2
exit=1
```

R2 is **confirmed**. Every released version in this repo's own CHANGELOG is
unreachable by the tool the PRD exists to ship. `[Unreleased]` is the only
heading the extractor can match, and it is the one version a release never
needs. The design doc itself (Interfaces & contracts, and the Review log's
dispatch-3 blocker) specified exact full-line equality and verified the heading
format only for the bracket content, never for a trailing date — so three design
dispatches and three implementation tasks all missed it.

## Carl's `safe.bareRepository` report (R5 merge residue)

Carl's run of `dev/bin/release-checks` exited 1 with
`not ok 64` and `not ok 72` in `tests/resolve-base.bats`
(`fatal: cannot use bare repository ... (safe.bareRepository is 'explicit')`).
This session's own gate run of the same command at the same HEAD was green:
**72 ok, 0 not ok, 0 skipped, exit 0** (`docs/dev/tmp/gate-88643c4.log`). The
difference is the reviewer sandbox's `safe.bareRepository=explicit` git setting,
not repo state. It is a real latent fragility in `tests/resolve-base.bats`
(shipped by PRD 00002, which creates bare fixture remotes), but it is not a
defect of 00004's diff and not reproducible under this cycle's gate.
Disposition: discarded, single-voice, reason recorded in the ledger.

## Alice

[ALICE] 🟡 Final output drops the trailing newline: `printf '%s' "$TRIMMED"` where the design contract says `printf '%s\n' "$TRIMMED"`. | File: dev/bin/print-release-notes:48 | Task: 2
[ALICE] 🟡 Dropping the trailing newline is also not recorded as a deliberate deviation. The script also departs from the contract in two other ways: `grep -qxF` instead of `grep -qF`, and the `$# -ne 1` check instead of `${1:?}`. Those two look like improvements. | File: dev/bin/print-release-notes:12 | Task: 2
[ALICE] ⚪ The header comment contradicts the tests and the README about which section ends at EOF. | File: tests/print-release-notes.bats:7 | Task: 1
[ALICE] ⚪ `awk -v heading="$HEADING"` interprets backslash escapes in the value; fails closed. | File: dev/bin/print-release-notes:34 | Task: 2
[ALICE] ⚪ `.github/workflows/ci.yml` lints a fixed list that omits the two new scripts. | File: .github/workflows/ci.yml:32 | Task: 3
[ALICE] ⚪ Could not verify the Task 3 manual cases by direct invocation (warden blocks execution); checked by reading `dev/bin/release-checks:10-32`. | File: dev/bin/release-checks:10 | Task: 3

Alice's own verification run: `tests/lib/bats-core/bin/bats tests/` — 72 tests,
all ok, none skipped; `shellcheck -S warning` clean on the changed scripts; the
`tests/README.md` 8/8 branch table matches the script's branches.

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

## Blake

[BLAKE] 🔴 `print-release-notes` cannot extract any real CHANGELOG section: it opens a section only on exact full-line equality with `## [<version>]`, while every real heading carries a date suffix (`## [0.5.2] - 2026-12-10`). | File: dev/bin/print-release-notes:21 | Task: 1
[BLAKE] 🟠 The test suite gives false assurance: no test uses the repo's actual dated heading format, while the README table claims full branch coverage. | File: tests/print-release-notes.bats:236 | Task: 0
[BLAKE] 🟡 The shellcheck gate does not match "the same file set CI lints"; the two lists are duplicated by hand and can drift. | File: .github/workflows/ci.yml:32 | Task: 2
[BLAKE] ⚪ `release-checks` hardcodes two skill script globs where the spec says all `*.sh` under `skills/**/scripts/`. | File: dev/bin/release-checks:25 | Task: 2
[BLAKE] ⚪ Output prints with no trailing newline (`printf '%s'`), minor for a `gh release create --notes` consumer. | File: dev/bin/print-release-notes:42 | Task: 1

Blake verified OK: the bats preflight fails loudly on a missing `tests/` or a
missing runner (with the init command in the message); the shellcheck preflight
exits non-zero with an install hint; the `test_*.py` step is gone; the coverage
table is present. He did not run the tests or the scripts.

B1: fail
B2: fail
B3: fail
B4: pass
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
B15: fail
B16: pass
B17: pass
B18: pass
B19: pass

## Bob

[BOB] 🟡 A repeated version heading bypasses the stop check, so the extractor merges two sections into one release note | File: dev/bin/print-release-notes:29 | Task: 2
[BOB] 🟡 Successful output omits the final newline required by the design's `printf '%s\n'` | File: dev/bin/print-release-notes:42 | Task: 2
[BOB] 🟡 A version argument containing a newline produces a multiline error and makes `grep` interpret the heading as multiple patterns | File: dev/bin/print-release-notes:22 | Task: 2
[BOB] 🟡 A `grep` read error produces its own diagnostic followed by a misleading version-not-found message | File: dev/bin/print-release-notes:22 | Task: 2
[BOB] 🟡 The unknown-version and empty-section tests accept any one-line error, and the fixtures leave trimming of leading and trailing spaces or tabs untested | File: tests/print-release-notes.bats:42 | Task: 1
[BOB] 🟡 The fixture helper uses two random values for uniqueness that Bats already provides through its per-test temporary directory | File: tests/print-release-notes.bats:20 | Task: 1
[BOB] ⚪ The supplied green preflight run covers the success path. The required negative runs and fail-first replay need separate evidence | File: N/A | Task: general

R1: fail
R2: fail
R3: pass
R4: pass
R6: pass
R7: fail
R8: pass
R9: fail
R10: fail
R11: pass
R12: pass
R13: pass

FIX:
- Repeated heading merges sections — dev/bin/print-release-notes:29 — Check for the next heading before checking for an opening match. Test two consecutive sections with the same version.
- Output lacks its final newline — dev/bin/print-release-notes:42 — Print one final newline and compare captured stdout byte for byte in a success test.
- Multiline argument breaks literal matching and diagnostics — dev/bin/print-release-notes:22 — Reject newline-containing arguments before heading construction. Assert exit 1, empty stdout, and one stderr line.
- Changelog read errors are reported as missing versions — dev/bin/print-release-notes:22 — Distinguish `grep` status 1 from read errors and emit one diagnostic that identifies the read failure.
- Error assertions and whitespace fixtures leave behavior unpinned — tests/print-release-notes.bats:42 — Assert distinct diagnostic text for absent and empty sections. Add leading and trailing spaces and tabs to the embedded-blank fixture and assert the exact body.
- Fixture names duplicate Bats isolation — tests/print-release-notes.bats:20 — Use a fixed `fixture` subdirectory under `$BATS_TEST_TMPDIR`. Each test creates one fixture.

VERIFY:
- Confirm the release hook rejects an intentionally failing Bats test, a PATH without ShellCheck, and an absent `tests/` directory. Run each case separately in a disposable checkout. Check nonzero status, Bats failure output, the ShellCheck install hint, and the missing-directory message respectively. Compare both ShellCheck invocations with the CI workflow's file lists, allowing for the two added scripts.
- Replay `tests/print-release-notes.bats` from the last test-only revision before the extractor was added. Confirm each test fails because the extractor is absent.

KNOWN:
- (none)

D1: pass
D2: pass
D3: pass
D4: pass
D5: pass

## Carl

Backend: copilot (via `gemini-run.sh`), exit 0, non-empty output.

[CARL] 🔴 Version heading matching requires exact full-line match, failing on Keep a Changelog dated headings ("## [X.Y.Z] - YYYY-MM-DD") and breaking extraction for all existing CHANGELOG.md releases | File: dev/bin/print-release-notes:22 | Task: 2
[CARL] 🟠 Test suite only exercises synthetic undated headings, missing Keep a Changelog dated headings and masking real-repo extraction failure | File: tests/print-release-notes.bats:29 | Task: 1
[CARL] 🟡 Extracted notes output lacks trailing newline, diverging from design contract printf '%s\n' | File: dev/bin/print-release-notes:42 | Task: 2
[CARL] 🟡 dev/bin/release-checks fails when safe.bareRepository is explicit because bats tests in resolve-base.bats fail | File: dev/bin/release-checks:19 | Task: 3

R1: fail
R2: fail
R3: pass
R4: fail
R6: pass
R7: pass
R8: pass
R9: fail
R10: pass
R11: pass
R12: pass
R13: pass

## Verification-check queue

None queued. Both of Bob's VERIFY items describe multi-step manual procedures in
a disposable checkout rather than one exact runnable command, so neither is
queued (rubric D3's "names the exact check" bar is met for a human, not for an
automated single-command run). They stay ordinary findings (R5, R13) and are
classified normally.

## Mechanical test checks

No `[MECH]` findings. The tautological-shape detector found nothing. The
fail-first replay reported 0 tests checked: `--replay-cmd` was not passed,
because this project's suite is bats, not pytest, and `replay_tests_against_base.py`
only reads Python test files. Stated plainly rather than read as a clean replay —
the fail-first evidence for this PRD's bats tests is the build phase's own
tests-first task 1 (commit 4a916f5 landed the failing tests before 88842ac added
the script), not an automated replay this cycle.

Verdict: 13 findings
Tests: 72 passed, 0 failed, 0 skipped (suite run this cycle)
