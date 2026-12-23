# Assumption Ledger

## PRD 00006-plugin-consistency-lint-v1

### Task 1 — Build lint-plugin fixture trees

- Treated the "Files you may read and modify" allowlist as the hard scope boundary, taking precedence over the richer prose spec when they disagreed; this correctly produced a blocker report for 2 of 15 trees on the first dispatch, resolved by a corrected retry dispatch.
- For cases where a check's files are entirely omitted (e.g. bad-frontmatter/ has no README.md, plugin.json, etc.), treated that as deliberate self-consistency-by-omission per the task's own "omit the rest if a case doesn't exercise that check" line, not an additional violation.
- Used placeholder script bodies (`echo "sample"`, `echo "orphan"`, a no-op `foo()`) and placeholder content — exact text was unspecified and not test-relevant.
- two-violations/README.md has a table with header+separator but zero skill rows (not just a missing `sample` row) — simplest way to have exactly one missing-row violation with no other skills to list, since the tree only has `sample`.
- readme-unrelated-table/{above,below}/README.md used the exact "## Commands" / "## What's inside" block content given verbatim in the retry spec, with no additional content.

### Task 2 — Write failing lint-plugin.bats tests

- Task 1's own assumption ledger entry says omitting README.md/.claude-plugin/CHANGELOG.md from a fixture tree was deliberate ("self-consistency-by-omission"). Per the design doc's version check (`jq -r '.version' <path>`, "a non-zero jq exit status IS a failure"), a missing plugin.json/marketplace.json makes jq fail, which the contract requires to be reported as a `version` violation — so the omission would have let a second, unintended violation class leak into every single-violation-class tree. Flagging this as a real disagreement between task 1's interpretation and the design doc contract, not asserting my own reading is certainly right.
- Resolved it for task 2 by adding the missing baseline `.claude-plugin/plugin.json` + `marketplace.json` + `CHANGELOG.md` (all version `1.0.0`, mutually consistent) to every tree that lacked them, plus a baseline `README.md` (skill table listing `sample`) to the trees whose violation isn't about the README, so each tree is left isolating exactly the single violation class its name promises, per task 1's own acceptance criterion.
- `bad-frontmatter/skills/sample/SKILL.md` has no script reference line, so adding the baseline files did not also need touching the SKILL.md itself.
- `two-violations/`, `readme-drift/`, `readme-malformed-row-hides-stale/`, `readme-unrelated-table/{above,below}/` already had their own README.md (the file under test), so only `.claude-plugin/` + `CHANGELOG.md` were added, never a second README.
- Assumed exact violation-message wording from the design doc's `## Interfaces & contracts` section is what `dev/bin/lint-plugin` (task 3) will actually emit verbatim (e.g. `script-ref: sample/SKILL.md references missing scripts/run.sh`), since the design doc gives those strings as the contract, not just an example.
- `version-skew`/`invalid-version-shape`/`invalid-newest-heading`/`malformed-json` have no `skills/` directory and no `README.md` at all (task 1's own build); assumed an absent `skills/` tree and an absent README each resolve to "nothing found" (zero skills, zero table rows) rather than a read-failure violation, since only `jq` failures are contractually failures, not `find`/`grep` on a missing path — so these four trees stay isolated to the `version` check.

## PRD 00007-prune-worktrees-v1

### Task 1 — Write tests/helpers/worktree-fixtures.bash

- The merge-ready/conflict base file is a new file `shared.txt` created inside `build_worktree_fixtures` itself (the task gave no existing base file to reuse), with three lines so one line can diverge without touching the others.
- Stale backdated date chosen as a fixed ISO 8601 UTC instant (`2026-11-01T00:00:00Z`) well past the 30-day margin named in the contract, rather than near the 14-day decision-table boundary.
- Dirty-worktree uncommitted change implemented as a new untracked file (`dirty.txt`) rather than modifying a tracked file — both satisfy "uncommitted change on disk"; untracked is simpler.
- Detached worktree checks out master's tip at creation time (after the conflict fixture's base-change commit) rather than a dedicated earlier commit — the contract only requires "a detached commit", not a specific one.
- Orphan-candidate branch points at master's current tip (trivially fully merged, identical to base) rather than an earlier ancestor — contract says "fully merged into base", which an identical commit trivially satisfies.

### Task 4 — TDD --orphans listing

- Row order in `--orphans` output is not part of the contract, so tests compare the sorted branch set and pin only the header as line 1.
- Branch names with `/` (`feature/orphan`) are printed as short names, without `refs/heads/`, like the `branch` column in default mode.
- The `%cI` value from `git log -1 --format=%cI <branch>`, run by the test itself, is the exact expected `last_commit_date` string; no hard-coded timezone format.
- In a solo repo whose only branch is `trunk`, a test passes `--base trunk` explicitly, since base detection there falls back to the literal `master`.
- "Default branch" for the no-`--base` case means whatever `resolve_base_branch` returns; the strengthened test uses its tier-1 `origin/HEAD` symref path so it resolves with no network and no `gh` call.
- A branch whose worktree directory was deleted (`prunable` porcelain entry) still counts as checked out for the orphans subtraction — the contract does not say explicitly, but the test picks a fixture (`merge-ready`, already ahead of base) where the expected orphan list is the same either way, so the assumption carries no risk to the assertion.
- `--orphans` candidate branches are resolved via `git for-each-ref --format='%(refname:short)' refs/heads/` (local branches only, excluding tags and remote-tracking refs) and merged-status via `git merge-base --is-ancestor`, matching the default mode's own ancestry primitive so a `--no-ff` merge is handled correctly.

## PRD 00008-search-dep-prs-v1

### Task 1 — Extend gh stub and fixtures for gh search prs

- Named the new argv-capture env var `GH_STUB_SEARCH_CALL_LOG` (distinct from the existing `GH_STUB_CALL_LOG` used by `run view`) since the task said "following the precedent," not "reuse the same variable," and reusing it would conflict with the unrelated `run view` timestamp-logging use.
- Dispatched the three `search prs` sub-cases by substring match on `"$*"` rather than parsing flags positionally, since the task only requires distinguishing by "the full received argv" and this is simpler and robust to flag ordering.
- Picked concrete fixture content (PR numbers, titles, dates, URLs) since the task was silent on exact values; chose titles that each uniquely match one anchored regex branch, and duplicated the dependabot PR (number 202, `acme/org-repo`) into `search-prs-title.json` per the design doc's note that this enables a later dedupe test.
- Did not add a scope-guard fixture variant (a PR from an allowed owner but a repo outside the allowlist) — mentioned in the design doc's test-strategy section as a future bats case, but not in this task's explicit fixture list; left for the later task that builds the bats cases.

### Task 2 — Write failing tests for the rewritten list-dep-prs.sh contract

- `OWNERS_JSON` and `ALLOWED_REPOS_JSON` are the env var names the rewritten script will read (task-provided, not inferred).
- The empty-owner-list case and the title-query argv-shape assertion each use a bespoke inline `gh` stub (not the shared fixture-backed stub), since the shared stub's `GH_STUB_SEARCH_CALL_LOG` records a space-joined `"$*"` string that cannot distinguish an `OR` token as a separate argv element from one embedded in a larger token, and no tracked empty-owner-list fixture variant was in this task's file allowlist.
- "--owner per fixture owner" read as one `--owner` flag per distinct owner login in `user-repos.json` (buvis, acme) on every `search prs` call, not per-repo.

### Task 3 — Rewrite list-dep-prs.sh to use search-based discovery

- No `--jq` filter on the `gh api user/repos` call — parses the raw paginated JSON locally instead, because test fixtures return raw `user-repos.json` and ignore `--jq`; still one API call.
- Owners are kept in first-seen order (not sorted), since the strengthened chunk-name test (`title-keywords[owners: buvis,acme]`) requires that exact order.
- Removed the `=== Dependency Update PRs ===` header and blank lines between repo groups — the strengthened happy-path test asserts exact stdout starting at the first `--- owner/repo ---` line.
- The "No repos found or gh not authenticated" message now goes to stderr (was stdout) — the strengthened empty-owner-list test checks `$stderr`.
- Scope guard uses `any($ALLOWED[]; . == $r)` instead of `index($r)` — equivalent result, index() on a non-unique array also works but `any` reads clearer for this check.
- A search query whose JSON is not an array (parse succeeds but shape is wrong) is treated as unavailable (gap), not a fatal error — fixed in the per-task review to use `jq -e 'if type=="array" then length else error end'` instead of a bare `jq 'length'`, which would have mis-counted non-array output as a success and later broken the `jq -s` combine step.
- Deferred to a later review (not fixed in this task, out of file scope or design-level): the two author queries still pass every owner unchunked, so an account with 7+ owners (N-1 ORs > 4-operator budget) would break both author queries every run — this matches the design doc's own "any realistic owner count" assumption, so flagged for the PRD-level review rather than changed here. `skills/review-deps-prs/SKILL.md` still describes the old discovery path (task 4's job). `tests/README.md`'s coverage table doesn't enumerate 3 untested source branches (malformed `user/repos` JSON, malformed search-result JSON, a 3rd title chunk) — cosmetic, left for the PRD-level review.

## PRD 00010-related-context-relevance-v1

### Task 1 — Write engram stub and related-context fixtures

- `@REPO@` is substituted with `$PWD` (the stub's working directory at call time), since the contract says "the test repo's working directory" but names no specific env var.
- `ENGRAM_STUB_LOG`, when set, logs all of argv (including `--scope` and its value) one line per entry, then additionally the scope value and call number as extra lines, for `query` calls; `index`/`status` calls log only their argv (no scope/call-number lines).
- The per-call position-counter file lives at `${TEST_TEMP_DIR:-/tmp}/.engram-query-pos` rather than unconditionally under `$TEST_TEMP_DIR`, so the task's own verify command (which runs with `TEST_TEMP_DIR` unset) still works.
- `rows-self.tsv`'s two rows and `rows-mixed.tsv`'s self row both point at `prds/wip/prd-problem.md`; `rows-mixed.tsv`'s non-self row points at a fictional, non-existent-on-disk path (`prds/done/00005-other-feature.md`), since the contract only requires the path to be "clearly different."
- `ENGRAM_STUB_FAIL_SUBCMD` for `index` or `status` ignores `ENGRAM_STUB_FAIL_SCOPE` entirely (always fails unconditionally when selected), since scope is described only in the context of `query`'s repo/portfolio calls.

### Task 2 — TDD topic construction in related-context.sh

- Tess: added a `hotfix/fix_bug` case to exercise underscore->space conversion in the branch fragment (contract lists underscore as one of the three separators but the given examples only covered slash and dash).
- Tess: for the >300-char truncation test and the whitespace-collapse test, no fixture existed with those properties, so small PRD files were written directly in the test body rather than added to the fixtures directory.
- Tess: interpreted "near-miss" prefix guard explicitly — `bugfix-urgent` (shares the word "bugfix" but has no `/`) must NOT have any prefix stripped.
- Ivan (qwen): implemented prefix stripping as generic — anything before the first `/` is removed, not limited to the five named prefixes (`feature/`, `bugfix/`, `release/`, `hotfix/`, `support/`). This deviates from the Contract's named-prefix list; flagged for the per-task review (step 5.7) since no test in this task's suite exercises an unlisted prefix.
- Ivan (qwen): `--base` is parsed only as the first argument pair (`$1`/`$2`).
- Review fix (2026-12-22): the generic prefix stripping above is replaced by the five named prefixes. On a feature branch, an unreadable single wip PRD keeps the branch topic.

### Tasks 3-6

- Widen and self-filter key on "exactly one wip PRD". The design says "the PRD that supplied the PRD fragment"; they differ only for a PRD with no title and no Problem Statement.
- Body lines are never rendered, so the script discards them.
- Rows are split with `awk` on each tab, not `IFS=$'\t' read`, which merges consecutive tabs.
- A failing `resolve_base_branch` or `git rev-parse` still exits non-zero, against "exit is always 0". No test covers this.
- Rendered output has no header or blank lines; multi-line `engram status` output is printed verbatim.
- SKILL.md omits `--base` when `branch-diff.sh` was skipped.

### Rework (cycle 1) — Tasks 7-9

- Task 7 fixed: outside a git repo the script now exits 0 and prints the no-topic line instead of dying under `set -e`; a failing `engram status` keeps whatever staleness text it still wrote to stdout, falling back to "unavailable" only when stdout is empty; a body line directly following a surviving (non-self) hit row is now kept alongside it. This reverses the "body lines are never rendered" assumption from Tasks 3-6 above for surviving rows specifically; self rows and their bodies are still dropped together.
- Task 7: `tests/related-context.bats:297`'s test and four other pre-existing tests (18, 24, 29, 30) pinned the old body-drop behavior with fixture rows that do carry a body line on a surviving row; updated their expected output to include that body line rather than leaving them inconsistent with the corrected script.
- Task 9: `tests/fixtures/related-context/rows-mixed.tsv` and `rows-self.tsv` were unreferenced by any test; per the finding, deleted both rather than writing a test for them. The PRD's file tree (00010-related-context-relevance-v1.md) still lists them under Task 1 — left as-is (a historical plan artifact), recorded here as the actual substitution.
