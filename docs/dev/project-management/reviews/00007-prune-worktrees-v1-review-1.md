---
prd: docs/dev/project-management/prds/wip/00007-prune-worktrees-v1.md
review: 1
date: 2026-12-14
head_sha: 68b5932e053fb98d4915dba396d92debed58b457
codex_thread_id: 01a272c6-0864-7413-9371-4b56f51d24b1
reviewers: alice,blake,bob,carl
agents:
  alice: available
  blake: available
  bob: available
  carl: available
dispatch_rows:
  bob: 18d2934b
  carl: 12598ab7
---

# Review: 00007-prune-worktrees-v1

Diff range: `9c987a6eaa3cb7feee0becb5f1d00a6be03d1f3b..68b5932e053fb98d4915dba396d92debed58b457`

codex_rung_guard: not fired

## Review Summary

Cycle id: `00007-c1`. Full review (cycle 1, no prior review file), diff scoped to `state.work_start_sha..HEAD`. Context pack: ok. Consensus engine: legacy. Doubt reviewer: codex (Bob), inlined prompt (174044 bytes; the dispatch row's `prompt_bytes` measured the staged render and understates it), fresh thread. Carl backend: copilot, model gemini-3.8-flash. Eve: not active (doubt reviewer resolved to codex, no codex-implemented tasks). No settled-decisions ledger exists for this PRD yet, so no ledger feed and no `--ledger-dismiss`.

All four reviewers produced usable output on their first dispatch; no retries, no fallbacks. Mechanical test checks ran and found nothing actionable: the tautological-shape detector examined 0 test functions (the suite is bats, not python) and the fail-first replay was skipped as non-python. No carry-forward (cycle 1 has no prior check queue).

**The test gate fails at HEAD.** `dev/bin/release-checks` exits 1: all 170 bats tests pass (`ok 1` through `ok 170`), but shellcheck reports SC1007 on `tests/list-worktree-states.bats:217`. The gate run emits no PASS/FAIL summary line, so counts are unavailable by shape, not by failure. This is a finding in its own right (R4), raised independently by Alice and Bob.

Three findings carry three-reviewer consensus and all three are confirmed mechanically by `dev/bin/lint-plugin`, which reports exactly them: the helper script ships non-executable (so the skill's own documented invocation dies with "permission denied"), `prune-worktrees` is missing from the README skill table, and the `prunable` state advertised in SKILL.md and the CHANGELOG has no default-mode test. Bob adds six single-voice High findings concentrated on the safety contract itself (ref ambiguity, unchecked `git status` exit, unvalidated arithmetic input, silent empty orphan output) — the paths that decide `gc_safe=yes`, which is what the skill removes things on.

Blake, blind, flagged `prunable` as an eighth state the PRD's seven-state table does not allow, and `--stale-days` plus `GIT_FERRY_FORCE_NO_MERGE_TREE` as unspecified symbols. All three are recorded design decisions (`docs/dev/project-management/designs/00007-prune-worktrees-v1-design.md:34`, `:50`, `:347-353`), accepted by that doc's own review — exactly the blind lens re-raising a decision it cannot see. They are discarded with that reason below.

Carl independently reproduced the permission failure end to end (exit 126, "Permission denied") on a scratch repo with a deleted worktree directory. His own full-suite run showed two `resolve-base.bats` failures (tests 138 and 146) from `safe.bareRepository=explicit` in his shell environment; that file is untouched by this diff and the authoritative gate run at HEAD shows all 170 green, so it is an environment artifact, not a finding.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [3/4] | 🟠 | list-worktree-states.sh is committed non-executable (git mode 100644, on-disk -rw-r--r--), but SKILL.md:9 invokes `${CLAUDE_SKILL_DIR}/scripts/list-worktree-states.sh` directly (and again with `--orphans`), so the skill fails with "permission denied". The bats tests mask it by running `bash "$SCRIPT"`. `dev/bin/lint-plugin` fails on it ("script-ref: prune-worktrees/scripts/list-worktree-states.sh referenced but not executable"). Fix: `chmod +x` and `git update-index --chmod=+x`. | skills/prune-worktrees/scripts/list-worktree-states.sh:1 | 2 | ALICE, BOB, CARL |
| R2 | [3/4] | 🟠 | README.md skill table has no `prune-worktrees` row. `dev/bin/lint-plugin` reports "readme-table: skills/prune-worktrees/ missing from README table", so the plugin consistency lint from PRD 00006 fails. The PRD's "plugin consistency expectations" check in task 6 missed it. Add a row (trigger phrases "prune worktrees", "clean up worktrees"). | README.md:15 | 6 | ALICE, BLAKE, CARL |
| R3 | [3/4] | 🟠 | The `prunable` state has no test in default mode. The design review log explicitly asked for a fixture (worktree added, then `rm -rf`) and a bats case asserting `state=prunable`, `gc_safe=no`, `reason=directory-missing`, empty ahead/behind/dirty/last_commit_date, and exit 0. The only `prunable` use is the `--orphans` test at tests/list-worktree-states.bats:622. Deleting the `prunable` branch in `classify` (script lines 72-75) would fail no test. The skill and CHANGELOG both advertise this state. | tests/list-worktree-states.bats:622 | 3 | ALICE, BOB, CARL |
| R4 | [2/4] | 🟠 | The release gate (`dev/bin/release-checks`) exits 1 on shellcheck SC1007 at tests/list-worktree-states.bats:217 (`GIT_FERRY_FORCE_NO_MERGE_TREE= run ...`, space after `=`). Replace with `GIT_FERRY_FORCE_NO_MERGE_TREE="" run --separate-stderr list_states`. The test still exercises the empty-value case. | tests/list-worktree-states.bats:217 | 2 | ALICE, BOB |
| R5 | [2/4] | 🟡 | The base ref is never validated, though the design review log asked for it ("validate `<base>` resolves once at script start, same exit-1/stderr contract"). `resolve_base_branch` returns a bare short name even when only `origin/<name>` exists (tiers 1-3), or the literal `master` fallback on a repo with no such branch. Then `git rev-list` at script line 89 dies under `set -e` with git's raw error and exit 128, after the header has been printed (partial TSV). In `--orphans` mode, `merge-base --is-ancestor ... "$base"` fails silently on every branch (the `|| continue`) and prints a header-only "no orphans" result. That outcome reads as "nothing to clean". Add one `git rev-parse --verify -q "refs/heads/$base"` (or the remote-tracking form) check after line 25, exit 1 with a stderr message. | skills/prune-worktrees/scripts/list-worktree-states.sh:25 | 2 | ALICE, BLAKE |
| R6 | [2/4] | 🟡 | Ahead worktrees require two `git log` calls for the same commit. Read `%cI` and `%ct` together in one call and use the epoch only when evaluating staleness. | skills/prune-worktrees/scripts/list-worktree-states.sh:105 | 2 | BOB, CARL |
| R7 | [1/4] | 🟠 | Extra eighth state `prunable` (emitted for worktrees whose directory is missing, reason `directory-missing`). The spec fixes exactly seven states, and "every worktree is classified into exactly one state of the decision table". `prunable` appears in the script, in SKILL.md and in the CHANGELOG entry. It is a state the spec does not allow, and it sits outside the first-match table. | skills/prune-worktrees/scripts/list-worktree-states.sh:72 | general | BLAKE |
| R8 | [1/4] | 🟠 | The skill removes worktrees using a snapshot taken before confirmation. A clean checkout can acquire unmerged commits or switch to a detached commit during that wait, and plain `git worktree remove` does not check ancestry. Recheck the approved checkout and its ancestry against the same base immediately before removal. Recheck orphan candidates too, because `git branch -d` checks the upstream or `HEAD`, which can differ from the selected base. | skills/prune-worktrees/SKILL.md:59 | 5 | BOB |
| R9 | [1/4] | 🟠 | Worktree ancestry uses short ref names. If a checked-out topic branch has unmerged commits and a tag of the same name points to base, Git can resolve the tag and emit `gc_safe=yes`. Use the porcelain `HEAD` object ID for the tip and resolve the selected base to a verified branch ref or commit before comparing. | skills/prune-worktrees/scripts/list-worktree-states.sh:69 | 2 | BOB |
| R10 | [1/4] | 🟠 | A failed `git status` with empty stdout is treated as clean, so a failed safety check can still yield `gc_safe=yes`. User config such as `status.showUntrackedFiles=no` can also hide untracked work. Check the command's exit status and request untracked files explicitly. | skills/prune-worktrees/scripts/list-worktree-states.sh:77 | 2 | BOB |
| R11 | [1/4] | 🟠 | `--stale-days` and its environment override go directly into Bash arithmetic. Nondecimal values can fail after partial TSV output, and Bash can evaluate supplied text as an arithmetic expression. Validate and bound a decimal integer before arithmetic, and report missing option values explicitly. | skills/prune-worktrees/scripts/list-worktree-states.sh:14 | 2 | BOB |
| R12 | [1/4] | 🟠 | Orphan mode can report a successful empty table for an invalid base or failed ref enumeration. It also rebuilds full refs from `%(refname:short)`, which can return `heads/topic` when a tag shares the branch name. Use a checked `for-each-ref --merged` call over full local refs, compare exact refs for exclusions, and emit the header after validation succeeds. | skills/prune-worktrees/scripts/list-worktree-states.sh:36 | 4 | BOB |
| R13 | [1/4] | 🟡 | No test pins decision-table row 5 before row 6 (conflict beats stale). Every fixture keeps stale non-conflicting and conflict fresh, so swapping the order of the two checks in `classify` passes the suite. The PRD names this ordering explicitly ("with a predicted conflict the tree is `conflict`, row 5 before row 6"). Add a case with an old commit editing line 1 of shared.txt. | tests/list-worktree-states.bats:1 | 2 | ALICE |
| R14 | [1/4] | 🟡 | No input validation on option values. `--stale-days` and `GIT_FERRY_WORKTREE_STALE_DAYS` feed `$(( now - stale_days * 86400 ))` unchecked, so a non-integer value gives a bash arithmetic error mid-run, after the header has printed. Bash also evaluates `a[$(cmd)]`-shaped values inside `$(( ))`. `--base`/`--stale-days` as the last argument with no value abort on an unbound `$2` with no usage message. Check `^[0-9]+$` and a present value up front, exit 2 with a message like the unknown-argument branch. | skills/prune-worktrees/scripts/list-worktree-states.sh:106 | 2 | ALICE |
| R15 | [1/4] | 🟡 | Unspecified env var `GIT_FERRY_FORCE_NO_MERGE_TREE`. It is a test-stub switch shipped in production code. It adds a new symbol beyond the PRD's "New symbols" list, though it does serve the spec's "prediction stubbed unavailable" test. | skills/prune-worktrees/scripts/list-worktree-states.sh:55 | general | BLAKE |
| R16 | [1/4] | 🟡 | Any non-zero exit from `git merge-tree --write-tree` is treated as `conflict`. That includes real errors, not only exit 1 for a conflict. This errs on the safe side (`gc_safe=no`) but can mislabel a tree. | skills/prune-worktrees/scripts/list-worktree-states.sh:101 | general | BLAKE |
| R17 | [1/4] | 🟡 | The line-based porcelain parser and raw TSV fields cannot reliably represent worktree paths containing tabs or newlines. Parse NUL-delimited records once for both modes and define how unsupported TSV field values are handled before presenting removal candidates. | skills/prune-worktrees/scripts/list-worktree-states.sh:120 | 2 | BOB |
| R18 | [1/4] | 🟡 | The listing can write to the repository despite its read-only contract. `git status` can refresh the index, and `git merge-tree --write-tree` can store objects. Disable optional index writes and direct prediction objects to a temporary object store. | skills/prune-worktrees/scripts/list-worktree-states.sh:101 | 2 | BOB |
| R19 | [1/4] | 🟡 | The non-repository tests accept any error containing `git` or `repo`, including unrelated Git failures. Assert the helper's specific non-repository diagnostic alongside exit 1 and empty stdout. | tests/list-worktree-states.bats:378 | general | BOB |
| R20 | [1/4] | ⚪ | Bare-repo primary worktree: porcelain gives `worktree <path>` + `bare` with no `branch` line, so it is classed as `main`, then `git -C <path> status --porcelain` (line 77) fails under `set -e` and aborts the whole listing. Low likelihood for this plugin's users. Guard `bare` or note it in the design assumptions. | skills/prune-worktrees/scripts/list-worktree-states.sh:77 | 2 | ALICE |
| R21 | [1/4] | ⚪ | SKILL.md step 4 uses an unquoted `<path>` in `git worktree remove <path>`. Paths with spaces could break the command. It also says nothing about re-running `--orphans` after a worktree removal turns its branch into an orphan. | skills/prune-worktrees/SKILL.md:64 | general | BLAKE |
| R22 | [1/4] | ⚪ | The stale fixture is hardcoded to 2026-11-01. It works as long as the threshold stays below the commit's age, and the tests derive age dynamically elsewhere, so this is only mild drift risk. | tests/helpers/worktree-fixtures.bash:44 | general | BLAKE |
| R23 | [1/4] | ⚪ | Cannot statically verify: the create-skill validator accepts the new skill | N/A | 5 | BOB |

## Alice

Implementation-aware consensus lens. Eight findings: four High (R1 non-executable script, R2 missing README row, R4 shellcheck gate failure, R3 untested `prunable` state), three Medium (R13 unpinned row-5-before-row-6 ordering, R14 unvalidated option values, R5 unvalidated base ref) and one Low (R20 bare-repo primary worktree). She confirmed `dev/bin/lint-plugin` fails with exactly the two consistency violations.

```
R1: fail
R2: pass
R3: pass
R4: fail
R6: pass
R7: fail
R8: pass
R9: pass
R10: pass
R11: pass
R12: pass
R13: pass
```

## Blake

Blind lens, PRD-only, no diff and no design doc. Nine findings: one High (R7 the eighth `prunable` state) and five Medium plus three Low. He verified as implemented: the seven-row first-match table in the right order, `gc_safe=yes` only for `merged`, the git < 2.38 `conflict-prediction-unavailable` fallback, the TSV header, `--orphans` exclusions and read-only behaviour, the exit-1 non-repo case, the `lib/resolve-base.sh` default, SKILL.md's `${CLAUDE_SKILL_DIR}` usage and its never-`--force` / never-`-D` / never-remove-`gc_safe=no` rules, and the `**git-ferry**:`-prefixed CHANGELOG entry. He ran `tests/list-worktree-states.bats` alone (37/37 green) and did not rerun the full suite.

```
B1: fail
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

Doubt lens plus de-slop, codex, static-only sandbox, fully inlined prompt. Twelve findings, six of them High and all six on the safety contract: R1 (permission), R8 (stale snapshot before removal), R9 (short-ref ambiguity producing `gc_safe=yes`), R10 (failed `git status` reading as clean), R11 (unvalidated arithmetic input), R12 (orphan mode's silent empty success). Five Medium and one Low. One line was a `Cannot statically verify` note about the create-skill validator (R23), emitted despite the inlined-prompt instruction not to.

```
R1: fail
R2: fail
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

FIX:
- Direct skill invocation fails — skills/prune-worktrees/scripts/list-worktree-states.sh:1 — Set the executable bit, quote the skill path, and test direct invocation.
- Confirmed candidates can change before deletion — skills/prune-worktrees/SKILL.md:59 — Recheck the approved target, worktree registration, and ancestry against the selected base immediately before each removal.
- Ambiguous refs can produce an unsafe verdict — skills/prune-worktrees/scripts/list-worktree-states.sh:69 — Use the porcelain commit ID and resolve the base to a verified branch ref or commit.
- Failed status can appear clean — skills/prune-worktrees/scripts/list-worktree-states.sh:77 — Require a successful status command and explicitly include untracked files.
- Unvalidated threshold reaches Bash arithmetic — skills/prune-worktrees/scripts/list-worktree-states.sh:14 — Require option values and validate the threshold as a bounded decimal integer before emitting TSV.
- Orphan enumeration hides failures and mishandles ambiguous names — skills/prune-worktrees/scripts/list-worktree-states.sh:36 — Check enumeration with `for-each-ref --merged` and use full refs for comparisons.
- Unusual paths break parsing or TSV — skills/prune-worktrees/scripts/list-worktree-states.sh:120 — Reuse one NUL-delimited parse and reject paths that the current TSV contract cannot represent.
- Listing can write index and merge objects — skills/prune-worktrees/scripts/list-worktree-states.sh:101 — Disable optional index writes and use temporary object storage for merge prediction.
- ShellCheck blocks the release gate — tests/list-worktree-states.bats:217 — Quote the empty assignment and rerun `dev/bin/release-checks`.
- Prunable behavior is unpinned — tests/list-worktree-states.bats:616 — Remove the directory of a merged fixture and assert its orphan exclusion and full default-mode row.
- Non-repository assertions accept unrelated errors — tests/list-worktree-states.bats:378 — Match the specific diagnostic in both modes.
- Commit dates require duplicate lookups — skills/prune-worktrees/scripts/list-worktree-states.sh:105 — Read ISO and epoch dates from one `git log` call.

VERIFY:
- Skill validation — Run the `/create-skill` validator against `skills/prune-worktrees/SKILL.md` and confirm it passes.

KNOWN:
- (none)

```
D1: pass
D2: pass
D3: pass
D4: pass
D5: pass
```

## Carl

Gemini (backend copilot, model gemini-3.8-flash), frontend & design specialist running as a generalist here. Four findings, two High (R1, R2) and two Medium (R3, R6). He reproduced the permission failure directly: invoking the helper by absolute path on a scratch repo with a deleted worktree directory exits 126 with "Permission denied", while the same invocation through `bash` succeeds. He ran `dev/bin/lint-plugin` and got the three violations verbatim. His own full-suite run reported `resolve-base.bats` tests 138 and 146 failing on `safe.bareRepository is 'explicit'` in his shell; that file is outside this diff and the gate run at HEAD shows all 170 green, so it is an environment artifact.

```
R1: fail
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

Verdict: 23 findings
Tests: 170 passed, 0 failed, 0 skipped (suite run this cycle; counts read from the bats TAP plan because `dev/bin/release-checks` emits no PASS/FAIL/SKIP summary line. THE GATE ITSELF EXITS 1: shellcheck SC1007 at tests/list-worktree-states.bats:217 — see finding R4)
