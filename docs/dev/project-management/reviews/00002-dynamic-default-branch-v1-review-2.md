---
prd: docs/dev/project-management/prds/wip/00002-dynamic-default-branch-v1.md
review: 2
date: 2026-12-13
head_sha: 157e879e95a26ce4d6f7ff0dc9171f010b0f4f99
codex_thread_id: 01a27182-cbeb-7851-836d-fadc0bf9968d
reviewers: alice,blake,bob,carl
agents:
  alice: available
  blake: available
  bob: available
  carl: available
dispatch_rows:
  bob: 0ee8ed84
  carl: 9e864a8f
---

# Review: 00002-dynamic-default-branch-v1

Diff range: `a454b0faefca24b49b70ab243568af850e590357..157e879e95a26ce4d6f7ff0dc9171f010b0f4f99`

codex_rung_guard: not fired

## Review Summary

Reviewed: 10 completed tasks (6 original plan + 4 `[D1]` rework tasks)
PRDs checked: 00002-dynamic-default-branch-v1

Cycle 2, incremental review. The diff is scoped to the rework commits since cycle 1's
`head_sha` (`a454b0f`), and Bob resumed his cycle-1 codex thread
(`--resume-thread 01a27182-cbeb-7851-836d-fadc0bf9968d`).

### Agent Status

- Alice: ✅ Available (Claude subagent, consensus lens)
- Blake: ✅ Available (Claude subagent, blind lens, PRD-only)
- Bob: ✅ Available (codex, doubt lens + de-slop, resumed cycle-1 thread)
- Carl: ✅ Available (gemini-run.sh on the copilot backend, model gemini-3.8-flash)

Engram context pack: ok. Consolidation: `consolidate_findings.py`, 4 reviewers,
with `--ledger-dismiss BLAKE` against the cycle-1 settled ledger (1 Blake row
auto-dismissed, listed below).
Mechanical test checks: no python test functions in the changed files (every changed
test file is bats, skipped as non-python); fail-first replay skipped for the same
reason. No `[MECH]` lines, so nothing was absorbed into the table.
No prior-cycle verification-check queue existed, so nothing was carried forward.

The staged `## Test gate` section carried a non-counts line (the repo's
`dev/bin/release-checks` gate runs no bats and emits no summary line), so the
`Tests:` line below was composed from a foreground run of the project's real
suite, `tests/lib/bats-core/bin/bats tests/`.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [2/4] | 🟠 | Tier-1 test is still tautological after rework. The fixture now runs `git remote set-head origin main` and asserts the symref exists, but `origin/main` also exists, so tier 3 returns `main` too. I mutated a copy of lib/resolve-base.sh so tier 1 never matches (`refs/remotes/origin/HEAD` changed to `refs/remotes/origin/NOPE`). All 9 resolver tests still passed, including tier 1. Fix: make origin/HEAD point at a branch that tiers 2-5 cannot produce (for example `trunk`: `git push origin HEAD:trunk`, `git remote set-head origin trunk`) and assert the output is `trunk`. | tests/resolve-base.bats:32 | 8 | ALICE, BOB |
| R2 | [2/4] | 🟠 | Both resolver fixtures still access the bare repo via `git -C`, which the prior review reproduced failing under `safe.bareRepository=explicit`. They also commit in a clone that does not inherit the shared fixture's local Git identity. Seed the bare remote from the configured fixture repo, then clone it. | tests/resolve-base.bats:35 | 8 | BOB, CARL |
| R3 | [1/4] | 🟠 | The ref fix qualifies the existence checks, but `git merge-base` still receives the short name. If a tracking branch and a tag are both named `origin/main`, Git can use the tag after the branch check succeeds. Use the qualified ref for Git operations in both scripts and pass it to the skill. Qualify the resolver's remote-ref fallbacks as well. | skills/catchup/scripts/branch-diff.sh:20 | 7 | BOB |
| R4 | [1/4] | 🟡 | The updated stub now reports `main` by default even when the caller provides no override. GitHub-state tests intended to retain `master` coverage can silently exercise `main` when there is no `origin/HEAD`. Set the simulated default explicitly in those tests. | tests/helpers/stubs/gh:68 | 10 | BOB |
| R5 | [1/4] | 🟡 | The revised skill handles detached HEAD, but `ERROR: no merge base` still leaves `$BASE` unset because the script exits before printing it. Tell the skill to skip the base-dependent log and Phase 2 whenever the script fails without reporting a base. | skills/catchup/SKILL.md:36 | 9 | BOB |
| R6 | [1/4] | ⚪ | The docs/dev/project-management/autopilot/dispatch-metrics.jsonl and ledger/dispatch-metrics.jsonl files are byte-identical copies, and loop-metrics.jsonl is duplicated the same way. This is pre-existing autopilot bookkeeping and out of scope. No action needed. | N/A | general | ALICE |
| R7 | [1/4] | ⚪ | Resolver tier 2 runs `gh repo view` with no timeout. On a repo with no `origin/HEAD` and a slow or unreachable network, this can stall before the cheap ref-existence tiers run. The PRD accepts the extra `gh` call on the fallback path, so this is only a latency risk. | lib/resolve-base.sh:24 | 2 | BLAKE |
| R8 | [1/4] | ⚪ | The tests/README.md branch table for github-state.sh still uses the stale name `MASTER_FAIL_IDS` in rows 10 and 11. The script now uses `DEFAULT_FAIL_IDS`. The same table lists row 10 (failure list plus error log on the default branch) as uncovered. | tests/README.md:93 | general | BLAKE |
| R9 | [1/4] | ⚪ | The "Fetching latest from ..." line and the WARN line go to stdout, and the merge-base ERROR goes to stderr. This matches the PRD wording. The SKILL.md prose looks for "ERROR: Cannot find <name> branch", which is stdout, so it works. | skills/catchup/SKILL.md:36 | general | BLAKE |

### Auto-dismissed (ledger)

- [BLAKE] ⚪ The PRD amendment says the resolver is referenced via `${CLAUDE_PLUGIN_ROOT}/lib/resolve-base.sh`, with a `$(dirname "$0")` fallback. Both scripts only use the dirname-relative path. This works and avoids an unresolved-placeholder trap in scripts, but it differs from the amendment's literal wording. | File: skills/catchup/scripts/branch-diff.sh:8 — single-voice; the design doc's Interfaces & contracts mandates the BASH_SOURCE form precisely because ${CLAUDE_PLUGIN_ROOT} does not expand inside a script — the implementation follows the design, not a deviation

## Alice

Consensus lens, implementation-aware. Two 🟠 rows: the cycle-1 R1 fix is cosmetic —
she mutated the resolver so tier 1 can never match and all nine resolver tests still
passed, which proves both the tier-1 test and the precedence test still pass through
tier 3. One ⚪ out-of-scope observation about duplicated autopilot ledger files.

Prior cycle-1 findings she verified as resolved in code: R4 (the `DEFAULT_FAIL_IDS`
rename), R6 (qualified refs in the existence checks), R2 and R5 (the SKILL.md prose
split and the "default branch" wording), R3 (the `repo.json` `defaultBranchRef`
fixture the stub now derives its override from). R1 is NOT resolved.

Verification she ran: the full bats suite, 55 of 55 ok with no skips; shellcheck clean
on `lib/resolve-base.sh`, `branch-diff.sh`, `github-state.sh` and the gh stub.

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

Blind lens, PRD-only: he never saw the diff, the file list or the review history, and
located the code himself. He reports every PRD requirement as implemented — the
five-tier resolver with `set -e`-safe guards, the dynamic `BASE` and `Base branch:`
line, the merge-base guard exiting 1 on stderr, the captured fetch status with its WARN
line, `github-state.sh` on `$BASE_BRANCH` throughout, the SKILL.md prose, the CHANGELOG
entry, and the bats coverage. He found no hardcoded `master` left in the catchup
runtime path. Four ⚪ rows, one of which the settled ledger auto-dismissed. He did not
run the suite, reading the staged test-gate block instead.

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

Doubt lens plus de-slop, codex, resumed from his cycle-1 thread. Five rows: the
unqualified ref still reaching `git merge-base` (🟠), the still-tautological tier-1
tests (🟡, merged into R1), the `git -C` bare-repo fixture portability and missing Git
identity in the clone (🟡, merged into R2 and corroborated by Carl's reproduction), the
gh stub now defaulting to `main` so intended `master` regression coverage can silently
exercise `main` (🟡), and the `ERROR: no merge base` path leaving `$BASE` uncaptured
with the SKILL.md prose covering only the `Cannot find <name> branch` exit (🟡).

FIX:
- Ref ambiguity — `skills/catchup/scripts/branch-diff.sh:20` — Carry qualified refs through lookup, execution, and the skill handoff.
- Tier-1 tests — `tests/resolve-base.bats:43` — Make the symref target differ from the fallback results.
- Fixture portability — `tests/resolve-base.bats:35` — Seed the bare remote from the repository with a configured Git identity.
- Master regression coverage — `tests/helpers/stubs/gh:68` — Set the simulated default explicitly in the affected tests.
- Merge-base failure — `skills/catchup/SKILL.md:36` — Skip commands that require a base after a failed diff with no reported ref.

VERIFY:
- (none)

KNOWN:
- (none)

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

Frontend & design specialist, generalist here (no UI surface in this PRD).
Backend copilot, model gemini-3.8-flash. One 🟠: he ran the suite in a shell where
`safe.bareRepository=explicit` is set and reproduced tests 47 and 55 failing with
exit 128 (`fatal: cannot use bare repository ... (safe.bareRepository is 'explicit')`)
at `tests/resolve-base.bats:35` and `:112`. He verified `git --git-dir=` succeeds
where `git -C` fails under that config. This is the concrete reproduction behind R2:
the suite is green in a default git configuration but red for any user who sets that
option, which matters because git-ferry ships to other people's repos.

He also confirmed shellcheck clean, no `master` left in `SKILL.md` or
`github-state.sh`, and the CHANGELOG Unreleased entry.

[CARL] 🟠 Bare-repo fixture fails with exit 128 under safe.bareRepository=explicit; use git init --bare -b main or git --git-dir instead of git -C | File: tests/resolve-base.bats:35 | Task: 1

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

Verdict: 9 findings
Tests: 55 passed, 0 failed, 0 skipped (suite run this cycle)
