---
prd: docs/dev/project-management/prds/wip/00024-harden-upstream-remote-step-v1.md
review: 2
date: 2026-12-25
head_sha: 9c23de33172f12a34b632c4d1c43e985074942f2
codex_thread_id: 01a2aa59-fd29-7433-a252-76e9249c2c68
reviewers: alice,blake,bob
agents:
  alice: available
  blake: available
  bob: available
  carl: unavailable
dispatch_rows:
  bob: 9eaa32c0
  carl: 8a5e643b
---

# Review: 00024-harden-upstream-remote-step-v1

Diff range: `7731733ef6d2e0ea3f638483231026131934edfa..9c23de33172f12a34b632c4d1c43e985074942f2`

codex_rung_guard: not fired

## Review Summary

Reviewed: 5 completed tasks, incremental review of the cycle 1 rework (tasks 4 and 5). PRD checked: 00024-harden-upstream-remote-step-v1. No Critical finding, one open High finding (R3).

- Alice: available (Claude, consensus lens)
- Blake: available (Claude, blind lens, PRD only)
- Bob: available (codex, doubt and de-slop lens, inlined prompt, resumed cycle 1 thread)
- Carl: unavailable, `gemini-run` exit 1 twice, `backend=copilot model=gemini-3.8-flash`, stderr `Model "gemini-3.8-flash" is not available`. Not exit 4, so no batch latch was written.

Notes:

- The consolidator printed the exit-status point as three rows (Alice, Bob, and Blake's row on undocumented exits), and its ledger filter wrongly dismissed Blake's fourth row on the same point. They were merged by hand into R1, which raises its consensus. Refs were renumbered after the merge.
- R3 was checked with plain git in a temp repo: `git remote add -- --all URL` succeeds and `git fetch --all` then runs as the option. The script path was read, not run. The owner argument can no longer create such a remote, so only a remote the user already has with that name reaches it.
- R1 was checked with plain git: `git -c remote.ghost.prune=true remote get-url -- ghost` exits 2.
- R7 is the stricter owner rule that cycle 1 asked for (its R2).
- The fail-first replay was skipped: the suite is bats, not pytest. The tautology check covers Python only and raised nothing.
- `shellcheck -S warning` on the resolver script exits 0.
- No VERIFY item, so no check was queued.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [3/3] | 🟡 | A failing `git remote get-url` ends the script with git's own status, outside the documented 0 to 3 contract. The status can be 2, which the skill reads as "the argument is not a GitHub repo", even with no argument. A `remote.NAME.*` key in global config for a remote the repo lacks is enough: `git remote` lists it and `get-url` exits 2. The skill also has no instruction for any other exit. Map the failure to one documented status, name it in the skill, make the test stub exit 2 and assert the exact status | skills/catchup-upstream/scripts/resolve-upstream-remote.sh:57 | 5 | ALICE, BLAKE, BOB |
| R2 | [2/3] | 🟡 | Simplification: the first test still builds the call-logging git stub inline (lines 43-47), a copy of the `log_git_calls` helper this rework added at line 228. Replace those lines with `log_git_calls` | tests/resolve-upstream-remote.bats:43 | 5 | ALICE, BOB |
| R3 | [1/3] | 🟠 | Prior R2 remains partly unresolved. Existing remote names starting with a hyphen now survive `get-url --` and reach later commands unchanged. Use quoted remote names with an option terminator in downstream Git commands. Add coverage for an existing leading-hyphen remote. | skills/catchup-upstream/SKILL.md:33 | 5 | BOB |
| R4 | [1/3] | 🟡 | The revised exit-3 instructions treat the redacted display URL as authoritative for GitHub identification. The settled R6 example now causes an unrelated GitHub lookup. Preserve the redaction policy and use only a resolver-validated slug for that lookup. | skills/catchup-upstream/SKILL.md:41 | 4 | BOB |
| R5 | [1/3] | 🟡 | Exit 3 also occurs without any remotes. The revised instruction requires choosing a listed remote and prohibits rerunning the resolver. When the list is empty, request an upstream argument and restart validation. | skills/catchup-upstream/SKILL.md:33 | 4 | BOB |
| R6 | [1/3] | 🟡 | The no-argument loop computes a slug for every candidate although only a single-candidate result uses one. Retain the selected raw URL and compute its slug once after the candidate-count check. | skills/catchup-upstream/scripts/resolve-upstream-remote.sh:88 | 5 | BOB |
| R7 | [1/3] | ⚪ | Rule 1 says OWNER matches `^[A-Za-z0-9-]+$`, but the pattern requires an alphanumeric first character, so `-x/tool` exits 2. This is stricter than the spec and probably safer, but it is a deviation | skills/catchup-upstream/scripts/resolve-upstream-remote.sh:22 | 2 | BLAKE |
| R8 | [1/3] | ⚪ | The optional final `/` also applies to the bare form, so `acme/tool/` is accepted instead of exit 2. The spec allows the final `/` only on the URL form | skills/catchup-upstream/scripts/resolve-upstream-remote.sh:22 | 2 | BLAKE |
| R9 | [1/3] | ⚪ | The error message prints only the text after the last `@`, not ARGUMENT as rule 1 states, so `a@b/c` is reported as `b/c` | skills/catchup-upstream/scripts/resolve-upstream-remote.sh:48 | 2 | BLAKE |
| R10 | [1/3] | ⚪ | The call puts `"<argument>"` in double quotes, so `$(...)` or backticks still run if the agent skips the prose guard. Single quotes would keep them literal | skills/catchup-upstream/SKILL.md:25 | 3 | BLAKE |
| R11 | [1/3] | ⚪ | The name-taken check is case-sensitive. With a remote `Acme` pointing elsewhere, `acme/tool` adds `acme`, and on a case-insensitive filesystem the two sets of tracking refs can collide (by reading, not reproduced) | skills/catchup-upstream/scripts/resolve-upstream-remote.sh:64 | 2 | BLAKE |
| R12 | [1/3] | ⚪ | The assumptions document still instructs a resolver rerun after exit 3 and records the superseded coverage figures. Update those statements to match the revised skill and coverage table. | docs/dev/project-management/meta/assumptions.md:13 | 4 | BOB |
| R13 | [1/3] | ⚪ | Dispatch IDs `23948752` and `07d4a1b1` each have two completion records with conflicting durations in both metrics copies. Correcting the Autopilot telemetry writer falls outside this resolver PRD. | docs/dev/project-management/autopilot/dispatch-metrics.jsonl:558 | general | BOB |

### Auto-dismissed (ledger)

- BLAKE, High, `git remote show <remote>` in the default-branch fallback prints the userinfo part (skills/catchup-upstream/SKILL.md:44): settled deferral, outside the PRD's Find-or-create block, already in the batch deferred file.
- BLAKE, Low, remote matching also accepts `ssh://` URLs (skills/catchup-upstream/scripts/resolve-upstream-remote.sh:32): discarded in cycle 1, single-voice.

## Alice

Two findings (R1, R2).

```
R1: pass
R2: pass
R3: pass
R4: fail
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

Seven rows (R1 twice, R7 to R11), plus the two auto-dismissed ones. The PRD has only a Phase 0, so B15 to B17 pass with nothing to check.

```
B1: fail
B2: pass
B3: fail
B4: pass
B5: fail
B6: fail
B7: pass
B8: pass
B9: pass
B10: fail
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

FIX (7): R1, R2, R3, R4, R5, R6, R12.
VERIFY (0): none.
KNOWN (1): R13.

```
R1: fail
R2: pass
R3: pass
R4: fail
R6: pass
R7: fail
R8: fail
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

`tests/lib/bats-core/bin/bats tests/` at HEAD `9c23de3`: plan 1..277, 277 ok, 0 not ok, 0 skipped, exit 0. `autopilot review-stage` ran the suite but cannot parse TAP counts, so the counts come from its log, `docs/dev/tmp/gate-00024c2.log`. `autopilot verify` was not run again, because it reads the same output with the same parser.

Verdict: 13 findings
Tests: 277 passed, 0 failed, 0 skipped (suite run this cycle)
