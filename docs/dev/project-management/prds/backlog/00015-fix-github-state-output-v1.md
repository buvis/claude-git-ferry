---
design: skip
default_model: sonnet
model_tier_rationale: every task carries exact shell text and a named bats test that fails loudly
---
# catchup's GitHub survey prints wrong or blank output in six real cases

Source: agoge run 2026-12-11, findings 2, 3, 4, 9, 10 and 16 of 27 (MEDIUM x3, LOW x3; verified; lanes walter, heidi, wendy, peggy), `docs/dev/project-management/audit-results/agoge-2026-12-11.md`. The user approved these six as one cluster.

## Problem

`skills/catchup/scripts/github-state.sh` feeds the catchup report. Six defects, all in that script:

1. Detached HEAD: `git branch --show-current` prints nothing and exits 0, so `|| echo "detached"` never fires. The header reads `Current branch: ` and the script runs `gh run list --branch ""`, which means no filter, so failures from every branch print under a nameless `---  failures ---` header.
2. Workflow names with spaces: `read -r run_id workflow date sha` splits the name, so "Deploy Documentation" puts a word into the date field and a date into the commit field. Same pattern in the master block and the branch block.
3. Multi-job CI failure: `gh run view ID --log-failed | tail -100` shows only the last 100 lines of the combined log. In a multi-job run those are cleanup lines and the aggregator job's message, not the error.
4. Phantom branch: `%(refname:short)` prints `refs/remotes/origin/HEAD` as `origin`, so the skip for `origin/HEAD` never matches and `origin` shows as an active branch.
5. Blank fallbacks: gh returns `""`, not null, for `reviewDecision` and an unfinished run's `conclusion`, so `// "PENDING"` and `// "running"` never fire and the report prints `review: , draft: false`.
6. `GH_REPO`: gh obeys `GH_REPO`, but `gh repo view` in the header does not, so the header names one repo and every section comes from another.

Each is cosmetic or misleading rather than destructive. They compound only in that the survey is the first thing a session reads.

## Solution

Edit `skills/catchup/scripts/github-state.sh` by anchor text, not by line number (PRDs 00002 and 00003 edit the same file).

1. Replace the `CURRENT_BRANCH=` line with:
   `CURRENT_BRANCH=$(git branch --show-current 2>/dev/null)` then `CURRENT_BRANCH=${CURRENT_BRANCH:-detached}`. The existing `!= "detached"` guard then skips the branch block, and the header reads `Current branch: detached`.
2. In both failure blocks, change the jq output line to `"\(.databaseId) \(.createdAt[:10]) \(.headSha[:8]) \(.workflowName)"` and the reader to `read -r run_id date sha workflow`. The last variable takes the rest of the line. Keep `awk '{print $1}'` for the run id. The printed line stays `Run $run_id: $workflow — $date commit:$sha`.
3. For the latest failed run in each block, replace the single `--log-failed | tail -100` with a per-job loop, at most 3 jobs: list failed jobs with `gh run view "$ID" --repo "$REPO" --json jobs -q '.jobs[] | select(.conclusion == "failure") | "\(.databaseId) \(.name)"'`; for each print `--- job: NAME ---`, then `gh run view --job JOB_ID --repo "$REPO" --log-failed 2>/dev/null | grep -B 25 -A 2 -F '##[error]'`. If grep prints nothing for a job, print `tail -100` of that job's log instead.
4. In the active-branch loop add `[ "$branch" = "origin" ] && continue` next to the existing `origin/HEAD` skip.
5. Change `\(.reviewDecision // "PENDING")` to `\(if (.reviewDecision // "") == "" then "none required" else .reviewDecision end)`, and `\(.conclusion // "running")` to `\(if (.conclusion // "") == "" then "running" else .conclusion end)`.
6. After `REPO` is detected, pass `--repo "$REPO"` to every later `gh` call (issue list, pr list, pr view, release list, run list, run view). `gh repo view` itself stays as is. `GH_REPO` then no longer changes where the data comes from, and the header and data agree.

## Requirements

### Must have
- On a detached HEAD the output has `Current branch: detached` and no `failures ---` header line.
- A workflow named `Build and Test` prints `Run 9101: Build and Test — 2026-12-09 commit:abc12345`.
- A two-job failure prints one `--- job: NAME ---` block per failed job, each with that job's error lines.
- No output line starts with `  origin (`.
- An empty `reviewDecision` prints `review: none required`; an empty `conclusion` prints `running`.
- Every `gh` call after repo detection carries `--repo`, shown by the stub's argv log.
- `CHANGELOG.md` `[Unreleased]` `### Fixed` has one entry prefixed `**catchup**:` for the six fixes.

### Nice to have
- None.

## Implementation

### Module: github-state script
- **Location**: `skills/catchup/scripts/github-state.sh`
- **Responsibility**: the six output fixes above.
- **Exports**: none
- New symbols: none
- **Risk**: Item 3 adds up to 3 gh calls per failure and relies on `##[error]` markers in GitHub logs. Item 6 makes the script ignore `GH_REPO` on purpose. PRDs 00002 and 00003 touch the same file, so match by anchor text.

### Module: gh stub and fixtures
- **Location**: `tests/helpers/stubs/gh`, `tests/fixtures/runs-master-fail.json`, `tests/fixtures/jobs-failed.json`, `tests/fixtures/prs-empty-review.json`
- **Responsibility**: stub knobs the new tests need: `GH_STUB_LOG` (append `$*` of each call to that file; reuse it if PRD 00016 landed first), `GH_STUB_MASTER_FAIL` (master `run list` returns the master-fail fixture), `run view --json jobs` returns the jobs fixture, `run view --job N --log-failed` prints a fixed log containing a `##[error]` line, `GH_STUB_EMPTY_REVIEW` (`pr view` reads the empty-review PR fixture).
- **Exports**: env knobs above
- New symbols: `GH_STUB_LOG`, `GH_STUB_MASTER_FAIL`, `GH_STUB_EMPTY_REVIEW`
- **Risk**: the stub drifts from real gh again. PRD 00016 hardens it.

### Module: github-state tests
- **Location**: `tests/github-state.bats`, `tests/README.md`
- **Responsibility**: one regression test per fix. Re-enumerate the github-state branch table in `tests/README.md`; the master-failures branch (10) is now covered.
- **Exports**: none
- New symbols: `github-state: detached HEAD prints detached and skips the branch failures block`, `github-state: workflow name with spaces renders whole`, `github-state: multi-job failure prints an error excerpt per failed job`, `github-state: origin/HEAD is not listed as an active branch`, `github-state: empty review decision and conclusion print fallback words`, `github-state: every gh call after repo detection passes --repo`

### Dependencies
- github-state script: No dependencies (foundation)
- gh stub and fixtures: No dependencies (foundation)
- github-state tests: Depends on [gh stub and fixtures]

## Test Strategy

Regression tests are the six named bats cases; each must fail on the unmodified script. The evidence below is the original reproduction. Findings 2, 3 and 10 were seen with real gh; the stub runs are mocked, and the real-gh check is `GH_REPO=buvis/gems bash skills/catchup/scripts/github-state.sh` from a scratch clone.

```
[2 detached HEAD] Scratch clone after `git checkout --detach HEAD~1`: `Current branch: ` (blank), then `---  failures ---` / `(none)`. `git branch --show-current` prints nothing and exits 0. Real `gh run list --repo buvis/claude-git-ferry --branch "" --limit 5` returns runs for v0.5.2, master and v0.5.1.
[3 spaces] GH_REPO=buvis/gems bash github-state.sh -> `Run 48646260611: Deploy — Documentation commit:2026-12-10 51f6c2ab` (workflow is "Deploy Documentation"). Stub: `Run 9101: Build — and commit:Test 2026-12-09 abc12345`.
[4 CI excerpt] gh run view 31794368757 --repo buvis/gems --log-failed 2>/dev/null | tail -100 -> full log 799 lines; root cause at lines 680-698 (ruff PLR0917, `Found 8 errors.`); tail -100 starts at line 700 `lint ... ##[error]Process completed with exit code 1.`, then cleanup and the aggregator job's `Lint checks failed`.
[9 origin] `git for-each-ref --format='%(refname) | %(refname:short)'` -> `refs/remotes/origin/HEAD | origin`. Live output: `  origin (2026-12-10, 2 hours ago)` above `  origin/master (...)`.
[10 blank] gh pr view 2 --repo buvis/claude-git-ferry --json reviewDecision -> "reviewDecision":"" ; script printed `review: , draft: false`. A gems run printed `Test on renovate/...: queued/ (2026-12-10)`.
[16 GH_REPO] In the claude-git-ferry clone, `GH_REPO=buvis/gems gh repo view --json nameWithOwner` -> buvis/claude-git-ferry. Output `=== GitHub State for buvis/claude-git-ferry ===` above gems PRs #346 and later.
```

## Tasks

### Phase 0: Test support
- [ ] Add the stub knobs and the three fixtures listed under "gh stub and fixtures" - Acceptance: `rg -n "GH_STUB_LOG|GH_STUB_MASTER_FAIL|GH_STUB_EMPTY_REVIEW" tests/helpers/stubs/gh` returns three or more hits; `tests/lib/bats-core/bin/bats tests/` still passes.

### Phase 1: Fix
- [ ] Add `github-state: detached HEAD prints detached and skips the branch failures block`; watch it fail; apply fix 1 (depends on: Phase 0) - Acceptance: `tests/lib/bats-core/bin/bats tests/github-state.bats -f "detached HEAD prints detached"` fails before and passes after.
- [ ] Add `github-state: workflow name with spaces renders whole`; watch it fail; apply fix 2 (depends on: Phase 0) - Acceptance: `tests/lib/bats-core/bin/bats tests/github-state.bats -f "workflow name with spaces"` fails before and passes after.
- [ ] Add `github-state: multi-job failure prints an error excerpt per failed job`; watch it fail; apply fix 3 (depends on: Phase 0) - Acceptance: `tests/lib/bats-core/bin/bats tests/github-state.bats -f "multi-job failure"` fails before and passes after.
- [ ] Add `github-state: origin/HEAD is not listed as an active branch` (it runs `git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/active-branch` first); watch it fail; apply fix 4 (depends on: Phase 0) - Acceptance: `tests/lib/bats-core/bin/bats tests/github-state.bats -f "origin/HEAD is not listed"` fails before and passes after.
- [ ] Add `github-state: empty review decision and conclusion print fallback words`; watch it fail; apply fix 5 (depends on: Phase 0) - Acceptance: `tests/lib/bats-core/bin/bats tests/github-state.bats -f "empty review decision"` fails before and passes after.
- [ ] Add `github-state: every gh call after repo detection passes --repo`; watch it fail; apply fix 6 (depends on: Phase 0) - Acceptance: `tests/lib/bats-core/bin/bats tests/github-state.bats -f "passes --repo"` fails before and passes after.

### Phase 2: Record
- [ ] Re-enumerate the github-state branch table in `tests/README.md` and add the `### Fixed` entry prefixed `**catchup**:` in `CHANGELOG.md` (depends on: Phase 1) - Acceptance: `rg -n "branch 10" tests/README.md` shows it covered; `rg -n "^- \*\*catchup\*\*: .*detached" CHANGELOG.md` returns a hit in `[Unreleased]`.

## Success Criteria

- The six named bats tests pass; `tests/lib/bats-core/bin/bats tests/` passes; `shellcheck --shell=bash -S warning tests/*.bats` and the CI shellcheck set exit 0.
