---
prd: docs/dev/project-management/prds/wip/00022-require-bot-author-batch-merge-v1.md
review: 1
date: 2026-12-24
head_sha: 66ffe57547c6ccc0c5343fcbaad40e8c7f6f9b87
codex_thread_id: 01a2a949-c6ee-71d0-a879-18a44c578a61
reviewers: alice,blake,bob
agents:
  alice: available
  blake: available
  bob: available
  carl: unavailable
dispatch_rows:
  bob: aebe619f
  carl: 359e5a27
---

# Review: 00022-require-bot-author-batch-merge-v1

Diff range: `bb3feda7ccda38e6aa07a6dbedb74a50ecdb736e..66ffe57547c6ccc0c5343fcbaad40e8c7f6f9b87`

codex_rung_guard: not fired

## Review Summary

Reviewed: 3 completed tasks. PRD checked: 00022-require-bot-author-batch-merge-v1. No Critical or High finding.

- Alice: available (Claude, consensus lens)
- Blake: available (Claude, blind lens, PRD only)
- Bob: available (codex, doubt and de-slop lens, inlined prompt)
- Carl: unavailable, `gemini-run` exit 1 twice, `backend=copilot model=gemini-3.8-flash`, stderr `Model "gemini-3.8-flash" is not available`. Not exit 4, so no batch latch was written.

Notes:

- The consolidator printed the "changed tests pass against the old classifier" point as two rows, one from Bob and one from Alice. They were merged by hand into R3, which raises its consensus. Later refs moved up by one.
- Bob's VERIFY item (R5) was run during this review. In a /tmp copy with the script from `bb3feda`, `bats tests/list-dep-prs.bats -f "classed"` gives 4 not ok of 4, as expected. It was not queued as a verification check: Bob is not a queue source.
- The fail-first replay was skipped: no replay command was passed, because the suite is bats, not pytest. The tautology check covers Python only.
- `shellcheck -S warning` on list-dep-prs.sh and the gh stub, and `shellcheck --shell=bash -S warning tests/list-dep-prs.bats`, exit 0. The CI lint command is red on R6, which predates this PRD.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [2/3] | 🟡 | Duplicated prose: line 24 lists the four bot logins again after line 21, and line 28 states "bot PRs only" twice in a row. Simpler: line 24 "The script marks each PR with `class`: `bot` when the author is one of those four logins, else `manual`.", and delete "The tiers hold `bot` PRs only." from line 28 | skills/review-deps-prs/SKILL.md:24 | 2 | ALICE, BOB |
| R2 | [1/3] | 🟡 | The old regex accepted `app/renovate[bot]` and `app/dependabot[bot]`. Neither appears in the negative login tests. Add both to the existing loop to pin their new manual classification and exclusion for unrelated titles. | tests/list-dep-prs.bats:437 | 1 | BOB |
| R3 | [2/3] | 🟡 | The strengthened title, pagination, truncation, malformed-response and owner-chunking tests still pass against the original classifier. They pin unchanged behavior outside the PRD. Bob: assert the surviving PRs' classes where applicable and separate unrelated test improvements from this PRD. Alice: they are not hollow, all five failed on a /tmp copy mutated to break those behaviors, so keep them and record the exception, with no code change. | tests/list-dep-prs.bats:123 | 1 | ALICE, BOB |
| R4 | [1/3] | ⚪ | The stub documentation says `GH_STUB_MANUAL_PRS` selects the fixture when set. An empty value selects the default fixture. Specify “non-empty” and include the knob in the requested test table. | tests/README.md:163 | 3 | BOB |
| R5 | [1/3] | ⚪ | The supplied results establish the green run. Confirm the required red run by executing `tests/lib/bats-core/bin/bats tests/list-dep-prs.bats -f "classed"` with the new tests and stub against the classifier from `bb3feda7`. Expect all four classed cases to fail. | tests/list-dep-prs.bats:400 | 1 | BOB |
| R6 | [1/3] | ⚪ | The repository-wide ShellCheck gate remains red with SC2337 at lines 178 and 181. PRD 00019 already deferred this failure, and this diff leaves the affected script unchanged. | dev/bin/lint-plugin:178 | general | BOB |

## Alice

Two findings (R1, R3).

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

No issues found. Not verified by Blake: the author login forms that real `gh` returns (the PRD says the evidence is mocked), and the batch-merge exclusion, which is prose only (the PRD accepts this).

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

FIX (4): R1, R2, R3, R4.
VERIFY (1): R5.
KNOWN (1): R6.

```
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
```

D1: pass
D2: pass
D3: pass
D4: pass
D5: pass

## Carl

Did not run. See Review Summary.

## Test evidence

`tests/lib/bats-core/bin/bats tests/` at HEAD `66ffe57`: plan 1..259, 259 ok, 0 not ok, 0 skipped, exit 0. `autopilot review-stage` ran the suite but cannot parse TAP counts, so the counts come from its log, `docs/dev/tmp/gate-00022c1.log`. `autopilot verify` was not run again, because it reads the same output with the same parser.

Verdict: 6 findings
Tests: 259 passed, 0 failed, 0 skipped (suite run this cycle)
