---
prd: docs/dev/project-management/prds/wip/00002-dynamic-default-branch-v1.md
review: 1
date: 2026-12-13
head_sha: a454b0faefca24b49b70ab243568af850e590357
codex_thread_id: 01a27182-cbeb-7851-836d-fadc0bf9968d
reviewers: alice,blake,bob,carl
agents:
  alice: available
  blake: available
  bob: available
  carl: available
dispatch_rows:
  bob: 8f841f85
  carl: 2b34eef5
---

# Review: 00002-dynamic-default-branch-v1

Diff range: `b319ff34b32a579a1a95e1da104976832cab06d8..a454b0faefca24b49b70ab243568af850e590357`

codex_rung_guard: not fired

## Review Summary

Reviewed: 6 completed tasks
PRDs checked: 00002-dynamic-default-branch-v1

Cycle 1, full review. `state.work_start_sha` was absent from `state.json` when this
cycle began (the build gate never captured it); it was reconstructed as
`b319ff34b32a579a1a95e1da104976832cab06d8`, the commit immediately before the PRD's
first work commit `734ac6b`, and written to state so later cycles and Phase 9 use the
same range.

### Agent Status

- Alice: ✅ Available (Claude subagent, consensus lens)
- Blake: ✅ Available (Claude subagent, blind lens, PRD-only)
- Bob: ✅ Available (codex, doubt lens + de-slop)
- Carl: ✅ Available (gemini-run.sh on the copilot backend)

Engram context pack: ok. Consolidation: `consolidate_findings.py`, 4 reviewers.
Mechanical test checks: 0 python test functions in 0 test files (every changed test
file is bats, skipped as non-python); fail-first replay skipped for the same reason.
No `[MECH]` lines, so nothing was absorbed into the table.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [3/4] | 🟠 | Tier-1 test is tautological. The fixture clones an EMPTY bare repo and then pushes, and git does not create refs/remotes/origin/HEAD in that case. I reproduced it: after the same steps, `git symbolic-ref --short refs/remotes/origin/HEAD` fails with "not a symbolic ref". The test passes through tier 3 (origin/main exists after `push -u`), so it would stay green if tier 1 were deleted. Fix: commit and push first, then clone, or run `git remote set-head origin main` or `git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main` in the fixture, and assert the symref exists before calling the resolver. | tests/resolve-base.bats:1254 | 1 | ALICE, BOB, CARL |
| R2 | [3/4] | 🟡 | The SKIP fallback "use the current branch name as $BASE" is wrong for the detached-HEAD SKIP, which also prints no `Base branch:` line and has no branch name. Scope that sentence to "on the default branch", and send detached HEAD to the Detached HEAD row. | skills/catchup/SKILL.md:36 | 4 | ALICE, BLAKE, BOB |
| R3 | [3/4] | 🟡 | Task 3's contract called for extending tests/fixtures/repo.json with `defaultBranchRef`. The diff instead adds a GH_STUB_DEFAULT_BRANCH synthetic-JSON branch in the stub that duplicates the repo.json payload inline. It works and the existing master-default tests still pass, but it is a deviation, and the hand-written JSON can drift from the fixture. | tests/helpers/stubs/gh:60 | 3 | ALICE, BLAKE, CARL |
| R4 | [3/4] | 🟡 | The variable MASTER_FAIL_IDS now holds default-branch failures, so the name is stale. Rename it to DEFAULT_FAIL_IDS. | skills/catchup/scripts/github-state.sh:106 | 3 | ALICE, BLAKE, BOB |
| R5 | [3/4] | 🟡 | Prose still says "On master with no single wip PRD". It is not in a command block, so the PRD grep criterion technically holds, but it contradicts the "default branch" wording used elsewhere in the file. | skills/catchup/SKILL.md:54 | 4 | ALICE, BLAKE, CARL |
| R6 | [1/4] | 🟠 | Short revision names can select tags or local branches as the default-branch base. A tag named `origin/main` can satisfy the remote check and send the diff down the fetch path even when the repo has no remote. Use fully qualified refs for lookup and Git operations while retaining the display name for `Base branch:`. | skills/catchup/scripts/branch-diff.sh:20 | general | BOB |
| R7 | [1/4] | 🟡 | tests/README.md reports tier 1 as covered, and the resolver table as 8/8 = 100% covered. Row 1 and the precedence note rely on the two tests above, so the claim is false until they are fixed. Re-check the table after the fixture fix. | tests/README.md:961 | 5 | ALICE |
| R8 | [1/4] | 🟡 | Phase 1 still says "Run the scripts and read the files in parallel; don't serialize", but the new "Recent default branch" prose needs branch-diff.sh's printed `Base branch:` before `git log "$BASE"` can run. Say explicitly that this one command waits for branch-diff.sh, or the model may run it in parallel with $BASE undefined. | skills/catchup/SKILL.md:34 | 4 | ALICE |
| R9 | [1/4] | 🟡 | The `gh` failure test launches Bash without `-e`, so it can still pass if the fallback guard is removed. Run the resolver under `bash -e` to pin the required behavior. | tests/resolve-base.bats:20 | 1 | BOB |
| R10 | [1/4] | 🟡 | The `main` feature-branch test uses only a local base. It leaves the required `origin/main` happy path and successful fetch untested. Use a reachable `main` remote, advance it after cloning, and assert that the diff uses the refreshed base. | tests/branch-diff.bats:54 | 2 | BOB |
| R11 | [1/4] | 🟡 | The `main` GitHub-state tests check labels only. They pass if the count is `?` or if the CI query still targets `master`. Give the refs different commit counts, assert the exact `main` count, and make the stub return a failure only for `--branch main`. | tests/github-state.bats:109 | 3 | BOB |
| R12 | [1/4] | 🟡 | The required `repo.json` extension is missing. The stub instead duplicates the repository JSON and query handling. Add `defaultBranchRef` to the fixture and reuse the existing query path, with explicit branch values in regression cases that require them. | tests/helpers/stubs/gh:60 | 3 | BOB |
| R13 | [1/4] | ⚪ | The tier-1 and precedence tests run the real `gh`, because PATH is not stubbed or narrowed. Once the fixture sets origin/HEAD this stops mattering, but until then an authenticated gh in a GitHub checkout could change the result. Stub PATH or use no_gh_path for determinism. | tests/resolve-base.bats:1265 | 1 | ALICE |
| R14 | [1/4] | ⚪ | The PRD says to reference the resolver via `${CLAUDE_PLUGIN_ROOT}/lib/resolve-base.sh` with a `$(dirname "$0")` fallback. The scripts source it only through a dirname-relative path (`BASH_SOURCE` + `../../../lib`). That is functionally equivalent and arguably more correct, because the placeholder does not resolve inside scripts. It is still a literal deviation from the amendment. | skills/catchup/scripts/branch-diff.sh:8 | Phase 0/1 | BLAKE |
| R15 | [1/4] | ⚪ | Coverage gaps, both documented in tests/README.md. A reachable `origin/<default>` ref with a successful fetch is untested. Default-branch CI failures being non-empty (README branch 10) is untested, so the `gh run list --branch "$BASE_BRANCH"` failure path is never exercised. The "unreleased count" test asserts only the prefix `Unreleased commits on main since v0.2.1:`, not that the count is real. | tests/github-state.bats:109 | Phase 1 | BLAKE |

Consolidation merged two citation groups after suffix stripping:
`tests/resolve-base.bats:1254 ~ :1327 ~ :32 ~ :35` into R1, and
`tests/helpers/stubs/gh:60 ~ :121` into R3. Two distinct points were folded into
R1's single row text and must be fixed alongside it:

- Alice's precedence case: `resolve-base: tier 1 wins over a conflicting local master
  branch` cannot fail either. The same empty-clone fixture leaves origin/HEAD unset,
  so `main` comes from tier 3 (origin/main) ahead of the local `master` of tier 4. It
  would stay green if tier 4 were checked before tier 1 — exactly the regression it
  exists to catch.
- Carl's portability point: `git -C "$remote" symbolic-ref HEAD refs/heads/main`
  (tests/resolve-base.bats:35 and :108) fails with exit 128 under
  `safe.bareRepository=explicit`, which Carl's sandbox sets. It does not reproduce in
  this checkout (`git config --get safe.bareRepository` exits 1 here, and all 9
  resolver tests pass), but the fixture fix should use `git init --bare -b main` or
  `git --git-dir=` rather than `git -C` on a bare repo so the suite is portable.

## Alice

Nine issue lines (R1 and its precedence twin, R3, R4, R5, R7, R8, R13, plus the
stub-deviation line). She ran the suite herself: all 32 tests across
tests/resolve-base.bats, tests/branch-diff.bats and tests/github-state.bats pass, and
shellcheck is clean on lib/resolve-base.sh, branch-diff.sh and github-state.sh. Her
summary: "the two 🟠 tests pass for the wrong reason."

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

Six issue lines, from the PRD alone with no diff and no file list. He confirmed
compliant: the five resolver tiers in spec order with every fallible call guarded for
`set -e`; branch-diff.sh deriving `$BASE` from the resolver with the local fallback
and the `ERROR: Cannot find <name> branch` path; the fetch skipped with no "Fetching
latest" line on a local base and `WARN: fetch failed` on failure; the merge-base guard
on stderr exiting 1; github-state.sh using `$BASE_BRANCH` for `rev-list`, `gh run list
--branch` and the current-branch guard; the re-enumerated tests/README.md tables; the
CHANGELOG `Fixed` entry at CHANGELOG.md:12; no `origin/master` left in SKILL.md
command blocks; out-of-scope files untouched. He did not rerun the suite — the test
gate he was handed reported exit 0 with no counts.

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

Eight issue lines, static analysis only (read-only sandbox, full context and diff
inlined). Doubt buckets: 8 FIX, 0 VERIFY, 0 KNOWN — so no verification-check queue
file was written for this cycle.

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

D1: pass
D2: pass
D3: pass
D4: pass
D5: pass

## Carl

Backend: `gemini-run.sh` on the copilot CLI. Three issue lines. His run exercised the
suite inside his own sandbox, where `safe.bareRepository=explicit` made the two bare-repo
fixtures fail with exit 128 (see the note under the findings table). He confirmed
53 of 55 bats tests pass there, and that the stub `repo view` path duplicates query
logic rather than extending the fixture.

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

Verdict: 15 findings
Tests: 55 passed, 0 failed, 0 skipped (suite run this cycle)
