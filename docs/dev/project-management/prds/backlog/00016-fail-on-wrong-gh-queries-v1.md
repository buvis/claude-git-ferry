---
design: skip
default_model: sonnet
model_tier_rationale: test-only change; each task names the exact test and flag it asserts
---
# The test suite passes even when the gh queries are wrong

Source: agoge run 2026-12-11, findings 5 and 23 of 27 (MEDIUM verified lane heidi; LOW unverified lane wendy), `docs/dev/project-management/audit-results/agoge-2026-12-11.md`. The user approved the pair as one cluster.

## Problem

`tests/helpers/stubs/gh` ignores `--state`, `--label`, `--repo`, `--branch` and `--status`, `run view` prints nothing, and the master-failure fixture is empty. So no test can see a wrong query. In a scratch clone, changing all four `--state open` calls to `closed`, both label filters to `zzz` and the master query to `--status success` still passed `tests/github-state.bats` 11 of 11. Removing `--repo "$REPO"` from `list-dep-prs.sh` still passed `tests/list-dep-prs.bats` 8 of 8. Every wrong gh flag ships green, and PRDs 00003, 00008 and 00009 plan tests that depend on this stub. Separately, `tests/README.md` says "One branch remains uncovered" while its own tables mark branch-diff #4, github-state #10 and load-memories #2 as uncovered, and `list-dep-prs.sh` claims 4/4 coverage but has a fifth path (`|| continue` when `gh pr list` fails) with no row.

## Solution

Do not turn the stub into a fake gh. Make the stub log each call's arguments and let tests assert on the flag set.

- `tests/helpers/stubs/gh`: when `GH_STUB_LOG` names a file, append `$*` of every call as one line before dispatch. If PRD 00015 already added this knob, keep it. Add `GH_STUB_PR_LIST_FAIL`: when non-empty, `pr list` exits 1 with `HTTP 403: API rate limit exceeded` on stderr.
- Tests assert on flag sets, not order (use `grep -c -- "--state open"` style checks on the log).
- Fix `tests/README.md` so its summary names every uncovered branch and the `list-dep-prs.sh` table has a row for the `gh pr list fails -> repo skipped` path.

## Requirements

### Must have
- A mutant that changes `--state open` to `--state closed` in `github-state.sh` fails `github-state: every issue and pr list call asks for open items`.
- A mutant that removes `--repo "$REPO"` from `list-dep-prs.sh` fails `list-dep-prs: every pr list call targets its own repo`.
- A mutant that changes `--status failure` on the master query fails `github-state: master failure query asks for failure status on master`.
- `list-dep-prs: repo whose pr list fails is skipped and the run exits 0` covers the fifth path.
- `branch-diff: no origin remote falls back to local master as base` covers branch-diff branch 4.
- `tests/README.md` no longer contains "One branch remains uncovered", and its coverage claims match the tables.

### Nice to have
- None.

## Implementation

### Module: gh stub
- **Location**: `tests/helpers/stubs/gh`
- **Responsibility**: argv log and a `pr list` failure knob.
- **Exports**: env knobs `GH_STUB_LOG`, `GH_STUB_PR_LIST_FAIL`
- New symbols: `GH_STUB_PR_LIST_FAIL`
- **Risk**: tests that assert on log lines are brittle if flag order changes; assert on the flag set only.

### Module: tests
- **Location**: `tests/github-state.bats`, `tests/list-dep-prs.bats`, `tests/branch-diff.bats`, `tests/README.md`
- **Responsibility**: flag assertions, the two missing branch tests, an honest coverage table.
- **Exports**: none
- New symbols: `github-state: every issue and pr list call asks for open items`, `github-state: master failure query asks for failure status on master`, `list-dep-prs: every pr list call targets its own repo`, `list-dep-prs: repo whose pr list fails is skipped and the run exits 0`, `branch-diff: no origin remote falls back to local master as base`
- **Risk**: the master-failure test needs the `GH_STUB_MASTER_FAIL` knob from PRD 00015; add it here if 00015 has not landed. Re-enumerate every branch table in `tests/README.md` after adding tests, as that file requires.

### Dependencies
- gh stub: No dependencies (foundation)
- tests: Depends on [gh stub]

## Test Strategy

The regression check is the mutant runs: copy the script to a scratch directory, apply the mutation with `sed`, run the named test against it, and expect failure. The evidence below is the original reproduction, run in a scratch clone with real bats; the stub-versus-real comparison used live gh.

```
Mutants: all four `gh issue list --state open` -> `--state closed`, both label filters -> `--label "zzz"`, master query -> `--status success`: `bats tests/github-state.bats` still passed, 11 of 11.
`--repo "$REPO"` removed from list-dep-prs.sh: `bats tests/list-dep-prs.bats` still passed, 8 of 8, and the stub output was byte-identical.
Stub: the High Priority section shows #42 and #7 twice, and #7 has no label. Live: the bug query is filtered and the 4-label query is ANDed.
Stub: `pr list --jq` prints pretty multi-line objects with all fixture fields. Live: compact one-line objects with only the requested fields plus `is_bot`.
Stub: `run view --log-failed` prints nothing. Live: tab-separated job, step and log line.
Stub: `run list` ignores `--status`. Fixture runs.json is `[]`, so branch 10 never runs.
tests/README.md:159-161: "One branch remains uncovered: the master CI failures non-empty path in github-state.sh (branch 10)." Same file marks branch-diff #4 `| (none) | no |` (line 31), github-state #10 (line 59), load-memories #2 `| (none) | no |` (line 80). The list-dep-prs table says "Branches (4 total) ... Coverage: 4/4 = 100%", but `2>/dev/null) || continue` (line 26) is a fifth path (mocked: stub `pr list` exits 1 with "HTTP 403: API rate limit exceeded" printed only `=== Dependency Update PRs ===` with rc=0).
```

The README half was found by reading two docs against each other and is unverified; the mock probe is mocked. The task below re-checks it against the tables as they stand when the PRD runs.

## Tasks

### Phase 0: Stub
- [ ] Add `GH_STUB_LOG` (if absent) and `GH_STUB_PR_LIST_FAIL` to the stub (no deps) - Acceptance: `rg -n "GH_STUB_LOG|GH_STUB_PR_LIST_FAIL" tests/helpers/stubs/gh` returns two or more hits; `tests/lib/bats-core/bin/bats tests/` still passes.

### Phase 1: Tests
- [ ] Add `github-state: every issue and pr list call asks for open items` and `github-state: master failure query asks for failure status on master`; apply each mutant and watch the test fail (depends on: Phase 0) - Acceptance: `tests/lib/bats-core/bin/bats tests/github-state.bats -f "asks for"` passes on the real script.
- [ ] Add `list-dep-prs: every pr list call targets its own repo` and `list-dep-prs: repo whose pr list fails is skipped and the run exits 0` (depends on: Phase 0) - Acceptance: `tests/lib/bats-core/bin/bats tests/list-dep-prs.bats -f "targets its own repo|pr list fails"` passes on the real script.
- [ ] Add `branch-diff: no origin remote falls back to local master as base` (depends on: Phase 0) - Acceptance: `tests/lib/bats-core/bin/bats tests/branch-diff.bats -f "falls back to local master"` passes.

### Phase 2: Docs
- [ ] Re-enumerate the branch tables in `tests/README.md`, fix the summary, add the `list-dep-prs` row (depends on: Phase 1) - Acceptance: `rg -n "One branch remains uncovered" tests/README.md` returns nothing; `rg -n "pr list fails" tests/README.md` returns a hit.

## Success Criteria

- The named tests pass and each mutant is caught; `tests/lib/bats-core/bin/bats tests/` passes; `shellcheck --shell=bash -S warning tests/*.bats tests/helpers/stubs/gh` exits 0. No CHANGELOG entry: test-only change.
