---
prd: docs/dev/project-management/prds/wip/00010-related-context-relevance-v1.md
review: 2
date: 2026-12-23
head_sha: 45d09edd1ce29f7a69db944e6cb99dad8b57139b
codex_thread_id: 01a2a2b8-c1d5-7921-a856-2dee2e516976
reviewers: alice,blake,bob
agents:
  alice: available
  blake: available
  bob: available
  carl: unavailable
dispatch_rows:
  bob: 0dd859cd
  carl: 9b8f6e6e
---

# Review: 00010-related-context-relevance-v1

Diff range: `1c8e53d5692163ee97802d61675d103ff61c53a5..45d09edd1ce29f7a69db944e6cb99dad8b57139b` (incremental — rework commits since cycle 1)

codex_rung_guard: not fired

## Review Summary

Reviewed: 9 completed tasks (cycle 1 rework of tasks 7, 8, 9)
PRDs checked: 00010-related-context-relevance-v1.md

### Agent Status

- Alice: ✅ Available (Claude subagent, consensus lens, engine `legacy`)
- Blake: ✅ Available (Claude subagent, blind lens, PRD-only; ledger auto-dismiss ran)
- Bob: ✅ Available (codex, doubt lens + de-slop, D1-D5 emitted; fresh run — cycle 1 stamped no thread id)
- Carl: ⚠️ Unavailable: `gemini-run` exit 1 after one retry — `backend=copilot model=gemini-3.8-flash`, stderr `Model "gemini-3.8-flash" is not available`; no native `gemini` CLI resolves. Not exit 4, so no batch-level latch was written.

Context pack: ok. Mechanical facts block present; tautological-test detector checked 0 test functions (it parses Python, this PRD's tests are bats); fail-first replay skipped (no `--replay-cmd` for a bats project). No `[MECH]` findings.

No cycle-1 verification-check queue file exists, so nothing was carried forward.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [3/3] | 🟠 | Prior R5 is only partly fixed: the awk keeps just the first body line after a surviving row (`keep_body = 0` after one print) and drops the rest, although the PRD says every non-row line is kept or dropped with its row, and engram bodies can span several lines (bullet plus continuations). Make the second block print while `keep_body` is set, without resetting it, correct the comment above `query_pass`, and update the two-wip test (tests/related-context.bats:375-380), which now expects the later body lines of a surviving row to be dropped | skills/catchup/scripts/related-context.sh:105 | 7 | ALICE, BLAKE, BOB |
| R2 | [2/3] | 🟡 | The outside-git-repo test accepts any single non-empty line, so a wrong gap note would still pass; assert `[ "$output" = "$NO_TOPIC_LINE" ]` | tests/related-context.bats:472 | 7 | ALICE, BOB |
| R3 | [1/3] | 🟠 | F1. Prior R1 remains partially unresolved. The new Git probe accepts exit 0 with stdout `false` in a bare repository or inside `.git`. The later unguarded `git rev-parse --show-toplevel` can still terminate the script under `set -e` with no section output. | skills/catchup/scripts/related-context.sh:14 | 7 | BOB |
| R4 | [1/3] | 🟡 | A non-UTF-8 byte (for example Latin-1) in the Problem Statement or title should abort the script with exit 1 and no output, which breaks "exit 0 in every case" and "never an empty section". `tr` passes the byte through, `sed` fails with "RE error: illegal byte sequence" under en_US.UTF-8, and `set -e` kills the assignment. I confirmed the `tr` and `sed` behaviour separately, not the script end to end. | skills/catchup/scripts/related-context.sh:54 | general | BLAKE |
| R5 | [1/3] | 🟡 | Each scope asks for only 5 rows and self rows are filtered afterwards. A PRD with 5 or more matching chunks can fill both the first and the widened pass, so the section prints "no prior art found" while other work sits at rank 6 or lower. The widened query is built from the PRD's own headings, so it is likely to hit the same PRD again. The PRD does not fix `k`: ask for more rows, then trim after filtering. | skills/catchup/scripts/related-context.sh:93 | general | BLAKE |
| R6 | [1/3] | 🟡 | F3. The new body-retention state crosses scope boundaries. A portfolio preamble immediately after a surviving repo row without a body becomes that repo row's body. The design requires independent parsing of both scopes. | skills/catchup/scripts/related-context.sh:99 | 7 | BOB |
| R7 | [1/3] | 🟡 | F5. The new body test duplicates the shared engram stub with an inline executable and checks disjoint substrings. It would accept reordered or detached bodies despite claiming to verify their placement. | tests/related-context.bats:479 | 7 | BOB |
| R8 | [1/3] | 🟡 | F6. The new ledger incorrectly records the missing fourth TSV field as a single-voice finding. The accompanying review independently attributes the identical defect to Bob in R10 and Blake in R20. Its dismissal reason is contradicted by the recorded evidence. | docs/dev/project-management/reviews/00010-related-context-relevance-v1-ledger.json:6 | general | BOB |
| R9 | [1/3] | ⚪ | The new second `**catchup**` Fixed entry describes defects of the still-unreleased script, which no released version had, and the design asked for one entry; drop it or fold any user-visible wording into the entry above | CHANGELOG.md:31 | 7 | ALICE |
| R10 | [1/3] | ⚪ | The paragraph scan stops at any line that starts with `#`, not only at a heading. A wrapped line that begins with an issue reference such as `#42` cuts the topic short. | skills/catchup/scripts/related-context.sh:47 | general | BLAKE |
| R11 | [1/3] | ⚪ | Two of the six fixtures the PRD lists and Phase 0 requires, `rows-self.tsv` and `rows-mixed.tsv`, do not exist. Differently named files (`self-only.tsv`, `self-and-lookalikes.tsv`, `hit-repo.tsv`, `hit-portfolio.tsv`) stand in for them. | tests/fixtures/related-context | general | BLAKE |
| R12 | [1/3] | ⚪ | The second Related context changelog entry describes fixes to `related-context.sh`, which is in no released version, so users never saw those faults. Its "keeps a surviving hit's body line" also records the one-line truncation as intended. | CHANGELOG.md:31 | general | BLAKE |
| R13 | [1/3] | ⚪ | F7. The dispatch log records two successful terminal events for `2a8d552c` with conflicting elapsed times of 196 and 817 seconds. The mirrored ledger contains the same discrepancy. | docs/dev/project-management/autopilot/dispatch-metrics.jsonl:213 | general | BOB |

Consolidation note: the script merged Alice's, Blake's and Bob's multi-line-body findings into R1 after citation-suffix stripping (`related-context.sh:105 ~ related-context.sh:103`); all three describe the same `keep_body` reset.

### Auto-dismissed (ledger)

- [BLAKE] ⚪ The `engram index`, `query` and `status` calls have no timeout. A hung engram or embedding server stalls the step instead of printing the gap note, against "catchup can never be blocked by it". | File: skills/catchup/scripts/related-context.sh:110 — single-voice
- [BLAKE] ⚪ The row match checks only three fields. A line with rank, score and `path:a-b` but no tab before the heading is treated as a row, while the pinned pattern requires that fourth field and makes such a line a body line. | File: skills/catchup/scripts/related-context.sh:96 — single-voice
- [BLAKE] ⚪ Repo rows and portfolio rows are concatenated with no de-duplication. The portfolio scope includes the current repo, so the same hit can be listed twice. The PRD does not require de-duplication. | File: skills/catchup/scripts/related-context.sh:95 — single-voice

### Verification-check queue

No entries written for this cycle. Bob's VERIFY bucket is empty.

## Alice

Three findings (1 high, 2 low); see R1, R2, R9. She confirmed prior R1 (git guard) and prior R2 (staleness stamp) as fixed, and reports prior R5 as only partly fixed.

```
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
```

## Blake

Nine findings from the PRD alone (1 high, 2 medium, 6 low); see R1, R4, R5, R10, R11, R12 plus three auto-dismissed by the ledger. He located the implementation himself and received no diff, ledger or review history. He flagged that his prompt's staged test-gate line (suite exit 1, no counts) disagreed with the launch message (219 ok, exit 0); the launch message is correct — see Test gate below.

```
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
B15: pass
B16: pass
B17: pass
B18: pass
B19: pass
```

## Bob

Seven findings (2 high, 4 medium, 1 low) plus the doubt buckets; see R1, R2, R3, R6, R7, R8, R13. Bob ran on the inlined prompt (context plus the full 57 KB incremental diff reproduced verbatim), fresh (cycle 1 emitted no thread id). This cycle stamps `codex_thread_id` so cycle 3 could resume him.

FIX (6): R3 (F1), R1 (F2), R6 (F3), R2 (F4), R7 (F5), R8 (F6).
VERIFY (0): none.
KNOWN (1): R13 (F7) — conflicting dispatch completion records originate in autopilot telemetry, outside this PRD.

```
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
```

```
D1: pass
D2: pass
D3: pass
D4: pass
D5: pass
```

## Carl

Did not run. See Agent Status.

## Test gate

`tests/lib/bats-core/bin/bats tests/` at HEAD `45d09ed`: 219 ok, 0 not ok, 0 skipped, exit 0 (`autopilot verify`, log `docs/dev/tmp/gate-45d09ed.log`). The staged `## Test gate` line was a non-counts line because `review-stage` ran the superset gate `dev/bin/release-checks`, which exits 1 on pre-existing shellcheck SC2337 warnings in `dev/bin/lint-plugin` — a file unchanged in this PRD's range, settled as discarded in cycle 1. Per SKILL.md step 6, the suite was therefore run once in the foreground and this line composed from that result.

Verdict: 13 findings
Tests: 219 passed, 0 failed, 0 skipped (suite run this cycle)
