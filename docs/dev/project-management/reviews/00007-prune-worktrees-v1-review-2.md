---
prd: docs/dev/project-management/prds/wip/00007-prune-worktrees-v1.md
review: 2
date: 2026-12-14
head_sha: f625281d299dcf0707ee5ce366077e40c0904f92
codex_thread_id: 01a272c6-0864-7413-9371-4b56f51d24b1
reviewers: alice,blake,bob,carl
agents:
  alice: available
  blake: available
  bob: available
  carl: available
dispatch_rows:
  bob: d7f354d3
  carl: 12eddeb4
---

# Review: 00007-prune-worktrees-v1

Diff range: `68b5932e053fb98d4915dba396d92debed58b457..f625281d299dcf0707ee5ce366077e40c0904f92`

codex_rung_guard: not fired

## Review Summary

Cycle id: `00007-c2`. Incremental review (cycle 2), diff scoped to `--since 68b5932` — the rework commits only. Context pack: ok. Consensus engine: legacy. Doubt reviewer: codex (Bob), inlined prompt (171861 bytes; the dispatch row's `prompt_bytes` measured the staged render and understates it), resumed on cycle 1's thread `01a272c6-0864-7413-9371-4b56f51d24b1`. Carl backend: copilot. Eve: not active (doubt reviewer resolved to codex, no codex-implemented tasks — every attempt's implementor is `claude` or `orchestrator`). The settled-decisions ledger (12 cycle-1 entries) was fed to Alice, Bob and Carl and passed as `--ledger`/`--ledger-dismiss BLAKE`.

All four reviewers produced usable output on their first dispatch; no retries, no fallbacks. Mechanical test checks found nothing actionable (bats suite, so the python tautology detector examined 0 functions and the fail-first replay was not applicable). No carry-forward: cycle 1 wrote no verification-check queue.

**The test gate now passes.** `dev/bin/release-checks` exits 0 at HEAD: 178 of 178 bats tests pass and shellcheck is clean at `-S warning`. Cycle 1's SC1007 failure (R4) is gone. Counts are read from the bats TAP plan because the runner emits no PASS/FAIL/SKIP summary line.

**Every cycle-1 finding that was actioned is resolved.** Alice verified each one against the code: the exec bit is 100755 (R1), the README row is present (R2), the `prunable` default-mode test asserts all nine columns (R3), SC1007 is fixed (R4), `resolve_and_verify_base_ref` exits 1 on an unresolvable base (R5), `%cI %ct` is read in one `git log` call (R6), ancestry uses the porcelain HEAD sha against a verified base commit so a same-named tag can no longer yield `gc_safe=yes` (R9), status failure aborts and `--untracked-files=all` is passed (R10), and orphan mode enumerates full refs with `for-each-ref --merged` (R12).

**Four High findings remain, all single-voice.** R4 (Blake, `--stale-days` as an unspecified flag) is discarded: the reviewed design doc specifies that flag at `designs/00007-prune-worktrees-v1-design.md:34` and `:50`, the same design-sanctioned basis on which cycle 1 discarded his `prunable` finding, and Blake is blind to that doc by construction. The other three are genuine and were confirmed by reading the code: R7 (orphan enumeration still runs in process substitution at script line 73, so a failed `git for-each-ref` prints the header at line 67 and exits 0 — a "nothing to clean" reading of a failure) and R5/R6 (the SKILL.md pre-removal recheck verifies ancestry but not that the approved branch is still checked out at the approved path, and it recheks against a short `<base>` name while the script compares against a verified commit id). All three sit on the safety contract — the paths that decide what gets removed.

**Cycle 2 is the cap** (`rework_cap: 2`). The review did not converge, so under loop mode these unresolved findings are deferred to batch end rather than reworked a third time; see the cap-overflow records in the batch deferred JSON.

Carl's own `dev/bin/release-checks` run reported `resolve-base.bats` tests 146 and 154 failing on `safe.bareRepository is 'explicit'` in his shell environment — the same artifact he hit in cycle 1. That file is outside this diff and the authoritative gate run at HEAD is green, so it is not a finding.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [3/4] | 🟡 | `validate_stale_days` accepts digit strings that Bash arithmetic rejects or misreads. `08` and `09` are accepted, then `$(( now - stale_days * 86400 ))` dies with "value too great for base" after the header and earlier rows are printed. `010` is silently read as octal 8, so the threshold is 8 days, not 10. The check also never bounds the value, so a 20-digit input wraps. Fix: strip leading zeros, or use `$((10#$stale_days))`, and cap the length. Add a test for `--stale-days 08`. This is the leftover part of cycle 1 R11. | skills/prune-worktrees/scripts/list-worktree-states.sh:8 | 7 | ALICE, BLAKE, BOB |
| R2 | [3/4] | 🟡 | `classify` is now 53 lines (lines 98 to 150), over the 50-line limit. This rework added the status-failure block and the base-resolve call. Simplest fix: move the dirty/date probe (lines 108 to 113) into a small helper. | skills/prune-worktrees/scripts/list-worktree-states.sh:98 | 7 | ALICE, BOB, CARL |
| R3 | [2/4] | 🟡 | The SKILL.md recheck is weaker than the script's own resolution. It tells the model to run `git merge-base --is-ancestor HEAD <base>` with a short `<base>` name. A same-named tag can shadow that name, which is the hole the script just closed for R9. If the base resolved only via `origin/<base>`, the short name does not resolve at all. The script never prints the resolved base, so the model cannot reuse it. The orphan recheck gives no command at all. Fix: tell the model to recheck with `refs/heads/<base>` (or `refs/remotes/origin/<base>`) and give the orphan form `git merge-base --is-ancestor refs/heads/<branch> refs/heads/<base>`. | skills/prune-worktrees/SKILL.md:68 | 8 | ALICE, BLAKE |
| R4 | [1/4] | 🟠 | Extra CLI flag `--stale-days <n>`. The PRD's CLI is `[--base <branch>] [--orphans]` and sets the stale threshold only through `GIT_FERRY_WORKTREE_STALE_DAYS`. | skills/prune-worktrees/scripts/list-worktree-states.sh:25 | general | BLAKE |
| R5 | [1/4] | 🟠 | The removal recheck tests ancestry but does not confirm that the approved branch is still checked out at the approved path. A worktree that switched to another merged branch or detached at a merged commit still passes and can be removed. Reclassify the exact path immediately before removal and require the approved branch and `gc_safe=yes`. | skills/prune-worktrees/SKILL.md:69 | 8 | BOB |
| R6 | [1/4] | 🟠 | The execution recheck uses `<base>` without specifying a qualified ref, while classification compares against a verified commit ID. A same-named tag can make the recheck accept a commit absent from the intended base. Record the qualified base ref used for the plan, then resolve that exact ref and check ancestry against its current commit before each removal. | skills/prune-worktrees/SKILL.md:72 | 8 | BOB |
| R7 | [1/4] | 🟠 | Orphan enumeration still runs in process substitution, so a failed `git for-each-ref` can produce a successful header-only response. Capture and check its exit status before printing the header. Add a test that forces enumeration to fail. | skills/prune-worktrees/scripts/list-worktree-states.sh:73 | 7 | BOB |
| R8 | [1/4] | 🟡 | Three new behaviours have no test: the `git status` failure path (exit 1 with a message); `--base` with no value exits 2 (only `--stale-days` with no value is tested); orphan mode with a tag that shares a branch name (this was half of cycle 1 R12 and the full-ref rework targets it). Add one case for each. | tests/list-worktree-states.bats:680 | 9 | ALICE |
| R9 | [1/4] | 🟡 | Base validation still runs after default mode starts emitting TSV, and an explicitly invalid base is ignored when the repo has only a primary worktree. Also, `rev-parse --verify` accepts revision expressions such as `master~1` without proving the argument names a branch. Validate explicit bases as literal branch refs before any output, and preserve the unresolved-default exception only when no comparison is needed. | skills/prune-worktrees/scripts/list-worktree-states.sh:49 | 7 | BOB |
| R10 | [1/4] | 🟡 | The combined date lookup loses the exit status of `git log` because `read` succeeds on the here-string even when Git fails. A row can then carry an empty date, and an ahead worktree can fall through to `merge-ready`. Capture and check the Git command before splitting its two fields. | skills/prune-worktrees/scripts/list-worktree-states.sh:113 | 7 | BOB |
| R11 | [1/4] | 🟡 | The new primary-only test repeats an existing `trunk` fixture and asserts behavior that already passes before rework. Keep the existing test and replace the duplicate with explicit invalid-base coverage for a primary-only repo. | tests/list-worktree-states.bats:696 | 7 | BOB |
| R12 | [1/4] | 🟡 | The executable bit is fixed, but `list_states` still invokes the helper through `bash`, so the suite would pass if the executable bit regressed. Invoke the script directly through the existing test wrapper. | tests/list-worktree-states.bats:23 | 7 | BOB |
| R13 | [1/4] | ⚪ | A bare primary worktree (porcelain `bare` line) would run `git status` and exit 1. Locked worktrees and worktrees mid-rebase (whose branch does not show as checked out, so it can appear as an orphan) are not handled. `git worktree remove` and `git branch -d` still guard these at execution time. | skills/prune-worktrees/scripts/list-worktree-states.sh:108 | general | BLAKE |

### Auto-dismissed (ledger)

- [BLAKE] 🟠 Extra `prunable` state (8th) with reason `directory-missing`. The PRD says every worktree is classified into exactly one of seven states, and the table has no such row. | File: skills/prune-worktrees/scripts/list-worktree-states.sh:103 — design-sanctioned: the reviewed design doc records `prunable` as a deliberate pre-table eighth state and justifies it (`docs/dev/project-management/designs/00007-prune-worktrees-v1-design.md:347-353`, `:61-72`, `:196-205`). Blake is blind to the design doc by construction.
- [BLAKE] 🟡 Extra env var `GIT_FERRY_FORCE_NO_MERGE_TREE`, not in the PRD. | File: skills/prune-worktrees/scripts/list-worktree-states.sh:86 — single-voice; also design-sanctioned, the reviewed design doc specifies the stub switch as the mechanism for the PRD's own "prediction stubbed unavailable" test.
- [BLAKE] 🟡 Any non-zero exit from `git merge-tree --write-tree` is treated as a predicted conflict. | File: skills/prune-worktrees/scripts/list-worktree-states.sh:137 — single-voice; the reviewer notes it fails safe (`gc_safe=no`), so it cannot cause data loss.
- [BLAKE] 🟡 Several fixtures are fragile. The `stale` fixture is hard-dated `2026-11-01`. | File: tests/helpers/worktree-fixtures.bash:44 — single-voice.

## Alice

Implementation-aware consensus lens, incremental. She verified each cycle-1 finding against the reworked code and confirmed every actioned one resolved (see Review Summary). Five new findings, none above Medium: the leftover octal/unbounded half of the `--stale-days` validation (R1), `classify` at 53 lines over the 50-line limit (R2), three untested new behaviours (R8), the weaker SKILL.md recheck (R3) and one Low about the error message not naming the environment-variable source. She ran `bats tests/list-worktree-states.bats` (45/45) and shellcheck (info-level only, SC1007 gone), and confirmed the git mode is 100755. Warden blocked her attempts to run `dev/bin/lint-plugin` and the helper directly; she read the README row out of the diff instead. She did not replay the new tests against the pre-rework script, so her fail-first claims rest on reading the old code.

```
R1: fail
R2: pass
R3: pass
R4: pass
R6: pass
R7: fail
R8: pass
R9: pass
R10: pass
R11: pass
R12: fail
R13: pass
```

## Blake

Blind lens, PRD-only, no diff and no design doc. Nine findings: two High (the eighth `prunable` state, `--stale-days` as an extra flag), five Medium, two Low. Four were auto-dismissed against the settled ledger (above); R4 is discarded this cycle on the same design-sanctioned basis. He verified as implemented the seven-row first-match table in order, `gc_safe=yes` only for `merged`, the pre-2.38 `conflict-prediction-unavailable` fallback, the `--orphans` exclusions, the shared `lib/resolve-base.sh` default with `--base` override, the exit-1 non-repo case, SKILL.md's `${CLAUDE_SKILL_DIR}` usage and its never-`--force` / never-`-D` rules, the `**git-ferry**:` CHANGELOG entry, and the seven-state fixture helper. He ran `bats tests/list-worktree-states.bats` alone (45/45) and did not rerun the full suite.

```
B1: pass
B2: fail
B3: pass
B4: pass
B5: pass
B6: fail
B7: fail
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

Doubt lens plus de-slop, codex, static-only sandbox, fully inlined prompt, resumed on his cycle-1 thread. Nine findings, three High and all three on the safety contract: R5 (the recheck never confirms the approved branch is still checked out at the approved path), R6 (the recheck's unqualified `<base>` against the script's verified commit id), R7 (orphan enumeration's unchecked `for-each-ref` in process substitution). Six Medium, covering the octal/overflow remainder of stale-days validation (R1), base validation ordering and `rev-parse --verify` accepting revision expressions (R9), the swallowed `git log` status in the combined date read (R10), the duplicate primary-only test (R11), the suite still invoking the helper through `bash` so an exec-bit regression would pass (R12), and `classify` over the line limit (R2). He emitted no "Cannot statically verify" lines this cycle.

FIX:
- Approved worktree identity is unchecked — skills/prune-worktrees/SKILL.md:69 — Reclassify the exact path and require the approved branch and `gc_safe=yes`.
- Removal can recheck against a different ref — skills/prune-worktrees/SKILL.md:72 — Carry the qualified base ref from planning and resolve it again before each removal.
- Orphan enumeration failures look like an empty result — skills/prune-worktrees/scripts/list-worktree-states.sh:73 — Check enumeration before printing and test its failure path.
- Digit validation leaves octal and overflow errors — skills/prune-worktrees/scripts/list-worktree-states.sh:8 — Normalize and bound decimal days before computing the cutoff.
- Invalid explicit bases can be ignored or yield partial TSV — skills/prune-worktrees/scripts/list-worktree-states.sh:49 — Validate literal branch refs before output and retain the primary-only exception for implicit defaults.
- Git date lookup failures are swallowed — skills/prune-worktrees/scripts/list-worktree-states.sh:113 — Check the lookup status before parsing the fields.
- New primary-only test duplicates existing coverage — tests/list-worktree-states.bats:696 — Replace it with a primary-only test for an invalid explicit base.
- Bats bypasses executable permissions — tests/list-worktree-states.bats:23 — Invoke the helper directly in `list_states`.
- Classification exceeds the function size limit — skills/prune-worktrees/scripts/list-worktree-states.sh:98 — Extract worktree fact collection and keep the decision table together.

VERIFY:
- (none)

KNOWN:
- (none)

```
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
R12: fail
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

Gemini (backend copilot), frontend & design specialist running as a generalist here. One Medium finding: `classify` at 53 lines, over the 50-line limit (R2), which he measured with his own per-function line-count sweep across the repo's scripts. He ran `dev/bin/release-checks`, `bats tests/list-worktree-states.bats`, `dev/bin/lint-plugin` (clean) and shellcheck. His release-checks run reported `resolve-base.bats` tests 146 and 154 failing on `safe.bareRepository is 'explicit'` in his shell — the same cycle-1 environment artifact, outside this diff, and green in the authoritative gate run at HEAD.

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
R12: fail
R13: pass
```

Verdict: 13 findings
Tests: 178 passed, 0 failed, 0 skipped (suite run this cycle; `dev/bin/release-checks` exited 0 and shellcheck is clean; counts read from the bats TAP plan `1..178` because the runner emits no PASS/FAIL/SKIP summary line)
