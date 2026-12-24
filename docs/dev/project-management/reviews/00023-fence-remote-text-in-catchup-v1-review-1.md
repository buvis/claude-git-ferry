---
prd: docs/dev/project-management/prds/wip/00023-fence-remote-text-in-catchup-v1.md
review: 1
date: 2026-12-24
head_sha: 028736ebdec5d81d1d9cb0ee47ff659ce9ca0c67
codex_thread_id: 01a2aa36-4f03-77c3-86b3-ffa562130053
reviewers: alice,blake,bob
agents:
  alice: available
  blake: available
  bob: available
  carl: unavailable
dispatch_rows:
  bob: 68de0b6f
  carl: 53ca07e3
---

# Review: 00023-fence-remote-text-in-catchup-v1

Diff range: `6ae613bb090f97362f25f002af2abaab9ff3513b..028736ebdec5d81d1d9cb0ee47ff659ce9ca0c67`

codex_rung_guard: not fired

## Review Summary

Reviewed: 2 completed tasks. PRD checked: 00023-fence-remote-text-in-catchup-v1. No Critical or High finding.

- Alice: available (Claude, consensus lens)
- Blake: available (Claude, blind lens, PRD only)
- Bob: available (codex, doubt and de-slop lens, inlined prompt)
- Carl: unavailable, `gemini-run` exit 1 twice, `backend=copilot model=gemini-3.8-flash`, stderr `Model "gemini-3.8-flash" is not available`. Not exit 4, so no batch latch was written.

Notes:

- The consolidator printed three points as two rows each. They were merged by hand, which raises their consensus: the ShellCheck warning (R2, Blake and Bob), the workflow name at line start (R4, Alice and Blake), and the README knob text (R5, Alice and Bob). Refs were renumbered after the merge.
- Alice ran the new tests against the script from `6ae613b` in a /tmp clone: the six new cases and the updated case 27 fail there, and all 33 pass at HEAD.
- The coordinator ran `github-state.sh` with the real `gh` on this repo: exit 0, the issue body and the PR body are fenced. The repo has no releases, reviews, comments or failed runs, so those paths did not run live. Blake ran the jq filters through real `gh` on made-up data and they work.
- The fail-first replay was skipped: the suite is bats, not pytest. The tautology check covers Python only.
- `shellcheck -S warning` on github-state.sh and the gh stub, and `shellcheck --shell=bash -S warning tests/github-state.bats`, exit 0. `dev/bin/lint-plugin` exits 1 (R2), as before this PRD.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [2/3] | 🟡 | Outside this PRD's scope: Phase 2 still loads raw issue and PR bodies, reviews and comments through direct `gh issue view` and `gh pr view`, with no cleaning, fence or data-not-instructions rule. Record it as a follow-up | skills/catchup/SKILL.md:77 | general | ALICE, BLAKE |
| R2 | [2/3] | 🟡 | Success criterion not met on this machine: the first shellcheck command of the CI "Lint shell scripts" step exits 1 with shellcheck 0.12.0 (SC2337 at dev/bin/lint-plugin:178 and :181). The second command exits 0. The failure predates this PRD and affects an unchanged release tool. | dev/bin/lint-plugin:178 | general | BLAKE, BOB |
| R3 | [2/3] | ⚪ | Log excerpts still carry UTF-8 U+0080-U+009F, including U+009B (CSI), because `tr` removes single bytes only. PRD rule 1 words the log case this way, so this is a residual gap, not a breach. Passing the excerpt through clean_refs would close it | skills/catchup/scripts/github-state.sh:139 | 1 | ALICE, BLAKE |
| R4 | [2/3] | ⚪ | A workflow name starts its line in "Latest workflow runs", so a PR-controlled name such as `=== Releases === x` or `<<<UNTRUSTED` can pose as a report header or fence opener. The PRD only asks for one-line cleaning here. A fixed leading indent or dash would close it | skills/catchup/scripts/github-state.sh:205 | 1 | ALICE, BLAKE |
| R5 | [2/3] | ⚪ | The README lists the stub knobs without explaining their behavior and says cases 28-33 use GH_STUB_FIXTURES and GH_STUB_RUN_LOG. Case 33 uses neither. Document each override and its actual use in the table. | tests/README.md:123 | 2 | ALICE, BOB |
| R6 | [1/3] | 🟡 | Many cleaning points have no test. I removed these together in a /tmp clone and all 33 github-state cases still passed: Active Branches clean_refs, BASE_LABEL, release-list tagName, LATEST_TAG, PR header author and baseRefName, reviewDecision, review state, repo name, the current-branch error-log label, and jq removal of U+0080-U+009F. Add poisoned-input cases for at least tag names, remote branch names, logins and the C1 range | tests/github-state.bats:408 | 1 | ALICE |
| R7 | [1/3] | 🟡 | The new newline folding in the gh stub log is not needed. No query in github-state.sh spans lines, and all 33 cases pass with the old `printf '%s\n' "$*"`. Drop the `call` variable and its comment | tests/helpers/stubs/gh:41 | 1 | ALICE |
| R8 | [1/3] | 🟡 | Cleaning the release tag before lookup can select a different existing tag and report a false commit count. Keep the original tag for the prefixed Git range and clean only its display label. | skills/catchup/scripts/github-state.sh:112 | 1 | BOB |
| R9 | [1/3] | 🟡 | Shell command substitution removes trailing newlines before log selection and can emit warnings for NUL bytes. Clean the stream before capture and preserve blank lines through excerpt selection. | skills/catchup/scripts/github-state.sh:138 | 1 | BOB |
| R10 | [1/3] | 🟡 | Both job queries leave GitHub diagnostics on stderr outside the cleaning rule. Handle stderr consistently with the existing fetch-failure markers. | skills/catchup/scripts/github-state.sh:127 | 1 | BOB |
| R11 | [1/3] | 🟡 | The log search treats every grep error as an absent marker. Distinguish exit 1 from processing errors and report the latter explicitly. | skills/catchup/scripts/github-state.sh:140 | 1 | BOB |
| R12 | [1/3] | 🟡 | The PR formatter creates temporary objects for every review and comment. Bind the PR number once with jq `as` and iterate over the original entries directly. | skills/catchup/scripts/github-state.sh:79 | 1 | BOB |
| R13 | [1/3] | 🟡 | Duplicate formatting queries cover both priority issue lists and both branch failure lists. Define each shared query once and reuse it. | skills/catchup/scripts/github-state.sh:61 | 1 | BOB |
| R14 | [1/3] | 🟡 | Empty and control-only logs lack regression coverage for the new no-fence behavior. Add cases that retain the job header and assert zero log fences. | tests/github-state.bats:142 | 1 | BOB |

## Alice

Six findings (R1, R3, R4, R5, R6, R7).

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

Four findings (R1, R2, R3, R4). Blake reads R1, R3 and R4 as gaps in the PRD: rules 1 to 5 are met. B15 to B17 pass with nothing to check, because the PRD has only a Phase 0.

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

FIX (8): R5, R8, R9, R10, R11, R12, R13, R14.
VERIFY (0): none.
KNOWN (1): R2.

```
R1: fail
R2: pass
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
```

D1: pass
D2: pass
D3: pass
D4: pass
D5: pass

## Carl

Did not run. See Review Summary.

## Test evidence

`tests/lib/bats-core/bin/bats tests/` at HEAD `028736e`: plan 1..265, 265 ok, 0 not ok, 0 skipped, exit 0. `autopilot review-stage` ran the suite but cannot parse TAP counts, so the counts come from its log, `docs/dev/tmp/gate-00023c1.log`. `autopilot verify` was not run again, because it reads the same output with the same parser.

Verdict: 14 findings
Tests: 265 passed, 0 failed, 0 skipped (suite run this cycle)
