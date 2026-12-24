---
prd: docs/dev/project-management/prds/wip/00013-skill-hygiene-leftovers-v1.md
review: 1
date: 2026-12-24
head_sha: 85f11492aa2f92848a7cd15e470af98a2c375c90
codex_thread_id: 01a2a899-4337-7850-8742-2545f38f99e7
reviewers: alice,blake,bob
agents:
  alice: available
  blake: available
  bob: available
  carl: unavailable
dispatch_rows:
  bob: d64ddaca
  carl: f4d25336
---

# Review: 00013-skill-hygiene-leftovers-v1

Diff range: `31bd30d8f697083b98e249642e80597403d4914f..85f11492aa2f92848a7cd15e470af98a2c375c90`

codex_rung_guard: not fired

## Review Summary

Reviewed: 6 completed tasks. PRD checked: 00013-skill-hygiene-leftovers-v1. No Critical or High finding.

- Alice: available (Claude, consensus lens)
- Blake: available (Claude, blind lens, PRD only)
- Bob: available (codex, doubt and de-slop lens, inlined prompt)
- Carl: unavailable, `gemini-run` exit 1 twice, `backend=copilot model=gemini-3.8-flash`, stderr `Model "gemini-3.8-flash" is not available`. Not exit 4, so no batch latch was written.

Notes on the consolidated rows:

- R2: the script folded a separate Blake finding into this row because both cite the same file. The header-comment finding was raised by Alice and Bob; Blake's own finding (path argument encoded as given, so a trailing slash or relative path prints nothing) is the behavior the PRD and design prescribe.
- R4: `work/references/attempt-logging.md` § Assumption ledger says the first completed task of a plan replaces the file, because the ledger is per-plan. The replacement is by design; the older entries stay in git history.
- The fail-first replay was skipped: no replay command was passed, because the suite is bats, not pytest. The tautology check covered 0 test functions for the same reason.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [3/3] | 🟡 | The PRD critical scenario "an argument path with no memory dir gives no output, exit 0" has no test; the only no-dir case (tests/load-memories.bats:19) passes no argument. Add a case that passes an unseeded path while the working directory has a memory file, and assert status 0 and empty output | tests/load-memories.bats:46 | 1 | ALICE, BLAKE, BOB |
| R2 | [3/3] | ⚪ | The header comment still says the script outputs the memory files "for the current project", which is wrong when a path argument is given. Say "for the given project" | skills/catchup/scripts/load-memories.sh:3 | 1 | ALICE, BLAKE, BOB |
| R3 | [2/3] | 🟡 | Step 6 does not say to stop when `gh issue view` fails. The redirect leaves the body file empty, and following the next steps would replace the whole issue body with only the plan summary. The risk does not come from the temp-file change, and the PRD does not ask for this guard (found by reading, not run). | skills/sync-plan-issue/SKILL.md:83 | general | BLAKE, BOB |
| R4 | [1/3] | 🟡 | FIX: The change deletes the assumption ledger for PRDs 00006, 00007, 00008 and 00010. Restore those entries and append the new assumptions under a PRD 00013 heading. | docs/dev/project-management/meta/assumptions.md:1 | general | BOB |
| R5 | [1/3] | 🟡 | FIX: The GitHub lookup precedes the remote-host check. Move the host check before the command so non-GitHub remotes go directly to the Git fallback without sending their repository names to GitHub. | skills/catchup-upstream/SKILL.md:31 | 3 | BOB |
| R6 | [1/3] | 🟡 | FIX: The new temporary file persists after every issue update or creation. Instruct the agent to remove its own file after use, including on failure. | skills/sync-plan-issue/SKILL.md:76 | 4 | BOB |
| R7 | [1/3] | 🟡 | KNOWN: Release checks fail on pre-existing ShellCheck SC2337 warnings at lines 178 and 181. The file is outside this PRD and the warning is already recorded in the deferred ledger. | dev/bin/lint-plugin:178 | general | BOB |
| R8 | [1/3] | ⚪ | A PR with no checks makes `gh pr checks` fail ("no checks reported on the '<branch>' branch", string present in the gh 2.108.0 binary), so the step prints `(unavailable: gh pr checks failed)` instead of `PR checks: none failing or pending`. This follows the PRD's exit-code rule, so it is a PRD gap. | skills/watch-ci/SKILL.md:39 | general | BLAKE |
| R9 | [1/3] | ⚪ | The default-branch block adds a condition the PRD does not have: a remote URL whose host is not github.com skips `gh repo view` and goes to `git remote show`. It looks like a sound guard (it avoids reading a same-named github.com repo), but it goes beyond the specified text. | skills/catchup-upstream/SKILL.md:34 | general | BLAKE |

## Alice

Two low findings (R1, R2).

```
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
```

## Blake

Five low findings (R1, R3, R8, R9, and the encoded-as-given path folded into R2).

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

FIX (6): R1, R2, R3, R4, R5, R6.
VERIFY (0): none.
KNOWN (1): R7.

```
R1: fail
R2: pass
R3: pass
R4: pass
R6: pass
R7: pass
R8: pass
R9: pass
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

`tests/lib/bats-core/bin/bats tests/` at HEAD `85f1149`: plan 1..210, 210 ok, 0 not ok, 0 skipped, exit 0. `autopilot review-stage` ran the suite but cannot parse TAP counts, so the counts come from its log, `docs/dev/tmp/gate-00013c1.log`.

Verdict: 9 findings
Tests: 210 passed, 0 failed, 0 skipped (suite run this cycle)
