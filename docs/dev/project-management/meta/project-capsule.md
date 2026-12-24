# Project Capsule: git-ferry

Generated: 2026-12-24

## Key Invariants

- **Runtime must not hardcode `master`.** git-ferry is published MIT on the buvis marketplace and runs on other people's repos, where `main` is the GitHub default. Detect the default branch dynamically (`git symbolic-ref refs/remotes/origin/HEAD` → `gh repo view` → ref existence → `master` fallback) via the shared `lib/resolve-base.sh` five-tier resolver PRD 00002 added. This overrides the global "master everywhere" rule. Exception: `dev/bin/release` is maintainer-only and may keep `git push origin master`.
- **Fail-loud over silent "(none)".** `github-state.sh` must distinguish "query failed" from "genuinely empty" — a blanket `2>/dev/null || true` collapses both into the same output, which PRD 00003 is removing section by section in favor of explicit status capture and `(unavailable: ...)` markers.
- **Helper scripts are pure shell, offline-testable.** The six helpers under `skills/**/scripts/` produce deterministic stdout from git/gh/filesystem state. `gh`-coupled scripts must be testable via a PATH-shadowing stub — never call real GitHub in tests.

## Architecture Decisions

- **Plugin = skills only.** No application code. Each skill is a `SKILL.md` plus optional `scripts/` and `references/`. Six skills: catchup, catchup-upstream, resolve-git-conflicts, review-deps-prs, sync-plan-issue, watch-ci.
- **Deterministic work lives in bash scripts, not skill prose** (per ai-app-design rule): catchup delegates diff/github-state/memory-loading/related-context to scripts.
- **Releases via `dev/bin/release`**: bumps version in 3 places (plugin.json, self marketplace.json, central buvis-plugins marketplace.json), stamps CHANGELOG, commits, tags, pushes both repos. Already runs `test_*.py` if any exist (none yet).

## Component Boundaries

- `skills/catchup/scripts/`: branch-diff.sh, github-state.sh, load-memories.sh, related-context.sh.
- `skills/review-deps-prs/scripts/list-dep-prs.sh`.
- `dev/bin/release`: maintainer tooling (in shellcheck scope; preflight only looks for `test_*.py`, so it does NOT run the bats suite — gap, PRD 00004).
- `tests/`: 33 bats tests, vendored bats-core v1.11.0 submodule, gh PATH stub, fixtures. Coverage by hand-enumerated branch tables in `tests/README.md` (80-100% per script) — those tables must be re-enumerated whenever script branches change.
- `.github/workflows/ci.yml`: shellcheck + bats on ubuntu + macos matrix.

## Active Work

### Batch 202512131200

- [x] 00023-fence-remote-text-in-catchup (1 cycle)
- [ ] 00024-harden-upstream-remote-step (in `prds/backlog/`)

Observations: PRD 00023 is DONE (4/4 tasks, 265/265 bats). Two items deferred:
Phase 2 of catchup still loads raw issue and PR text, and log excerpts keep
U+0080-U+009F.

PRD 00022 (require-bot-author-batch-merge) is DONE (4/4 tasks, cycle 1):
dependency PRs are classed `bot` or `manual` by an exact login list, and manual
ones never join a batch merge. Still in `prds/backlog/`: 00023, 00024.

PRD 00019 (gate-release-on-removed-skill) is DONE (3/3 tasks, cycle 1):
`dev/bin/release-checks` refuses a skill deletion with no `### Removed` entry.
Two items deferred: the SC2337 lint failure, and an unrelated `### Removed`
heading lets any deletion pass. Still in `prds/backlog/`: 00022-00024.

PRD 00018 (cap-branch-diff-size) is DONE (5/5 tasks, cycle 1, full lane): size
guard in `branch-diff.sh` (`BRANCH_DIFF_MAX_LINES`, `FULL_DIFF_OMITTED`). One
low item deferred: the guard counts lines, not bytes. Next: 00019.

Autopilot batch 202512131200. PRD 00002 (dynamic-default-branch) is DONE
(merged to master, commit range ending e1d4b3c..2e5e460); its review cycle 2
closed at the rework cap on a regression, which triggered a `cap_regression`
stall — 4 triage stubs were minted (00025-00028, in `prds/hold/`) and 3
unresolved HIGH rows migrated into
`docs/dev/project-management/autopilot/deferred/202512131200-deferred.json`.
PRD 00002 itself sits in `prds/hold/`, not `done/` — it is NOT re-selected.

PRD 00003 (failloud-github-state) was STALLED at planning (`plan_expansion`,
module drift 2 > 1 — the 4-task plan touched `.` and `tests` while the
PRD's Repository Structure tree names only `skills/catchup/scripts/` and
`skills/catchup/SKILL.md`); it sits in `prds/hold/` with a split note at
`docs/dev/project-management/autopilot/split-notes/00003-failloud-github-state-v1.md`.
Its design doc (`docs/dev/project-management/designs/00003-failloud-github-state-v1-design.md`)
is fully reviewed (3/3 dispatches, 9 blockers found and fixed, 0 open) and
reusable once a human un-parks it (`mv` to `backlog/`) — the design is not
invalidated by the planning-stage stall, only the task split was too wide
for the gate.

PRD 00004 (harden-release-pipeline) also STALLED — cycle 2 cap-out with a
regression (`cap_regression`, R2 @ 939265c) — and now sits in `prds/hold/`
alongside 00002/00003, with 8 more triage stubs minted (00029-00032 the
newest; 00025-00028 from 00002's earlier stall) and their deferred rows in
`202512131200-deferred.json`.

PRD 00005 (watch-ci-poll-script) also stalled during its review-rework loop
(loop state/review state recorded across several commits ending `07c1b91`)
and now sits in `prds/hold/` alongside 00001-00004.

PRD 00006 (plugin-consistency-lint) is DONE (merged to master).

PRD 00007 (prune-worktrees) STALLED at the cycle-2 review cap
(`cap_regression`, gate green at HEAD f625281, 13 consolidated findings, no
CRITICAL) and now sits in `prds/hold/`; 4 more triage stubs were minted
(00039-00042). It is NOT re-selected.

PRD 00008 (search-dep-prs) STALLED at the cycle-2 review cap
(`cap_regression`, one unresolved HIGH — R2, SKILL.md:36 truncation
wording — regressed against cycle-1 rework commit 02af50e) and now sits in
`prds/hold/`; 2 more triage stubs were minted (00043-00044). Not
re-selected.

PRD 00009 (gate-dep-merges-on-ci) is DONE (3/3 tasks, cycle 1, no
deferred items). It gates dependency-PR batch merges on CI check state.

Backlog PRD `00015-fix-github-state-output-v1.md` targets the same file as
00003 (six more cosmetic/misleading-output bugs from the same agoge audit)
and explicitly defers to both 00002 and 00003 landing first; 00003 being
stalled (not done) means 00015 stays blocked too.

PRD 00010 (related-context-relevance) STALLED at the cycle-2 review cap
(`cap_regression`) and sits in `prds/hold/`; stubs 00045-00047 minted.

PRD 00011 (retire-dead-task-restore) is DONE (2/2 tasks, cycle 1, no deferred
items). It removed catchup's task-restore phase, its two reader scripts, their
suites and fixtures.

PRD 00013 (skill-hygiene-leftovers) is DONE (9/9 tasks, cycle 1).

PRD 00014 (hard-stop-upstream-sync-review) is DONE (2/2 tasks, cycle 1, solo
lane).

PRD 00015 (fix-github-state-output) is DONE (11/11 tasks, cycle 1, full lane,
no deferred items). The paragraph above calling it blocked is superseded.

PRD 00016 (fail-on-wrong-gh-queries) is DONE (5/5 tasks, cycle 1, solo lane;
one MEDIUM deferred: `tests/README.md` branch tables still omit some branches).

PRD 00017 (fix-project-path-encoding) is DONE (1/1 task, cycle 1, full lane;
one item deferred: the same encoder defect in buvis/agent-skills
`check_links.py`). Still in `prds/backlog/`: 00019 and 00022-00024.

Observations: `dev/bin/lint-plugin` can be blocked by warden on this host;
codex is unavailable inside the nested sandbox (claude fallback used).
`dev/bin/release-checks` is red on a pre-existing SC2337 in
`dev/bin/lint-plugin` (lines 178, 181; deferred).

## Related context

- `docs/dev/project-management/prds/hold/00008-search-dep-prs-v1.md:66-84` — 0.0159 (repo and portfolio); structure section only, weakly related.
- Other hits were the wip PRD itself and one unrelated transcript turn.

Topic queried: "Skill hygiene leftovers upstream lookup memory path PR checks
platform note". Staleness: memory stale=24 dead=1, prd stale=66 dead=621, code
stale=268 dead=690.

## GitHub State

- 1 open issue (#3: Renovate onboarding PR #2 still unmerged, blocking all
  dependency updates — not actionable by this PRD, just a standing nag).
- 1 open PR (#2, Renovate onboarding, untouched since 2026-10-30).
- CI green on master as of 2026-12-13, CodeQL as of 2026-12-24; no failed
  workflow runs.
- No releases found via `gh release list` (tags exist but `gh release create`
  still isn't run — PRD 00004, unchanged since last capsule).

## Project Health

- Working tree has autopilot bookkeeping churn only (dispatch-metrics.jsonl
  ledgers, the deleted 00003 backlog file now in `wip/`) — no uncommitted
  source changes at catchup time.
- CI green on master. No security/dependency advisories surfaced beyond the
  stalled Renovate onboarding (issue #3).
- PRD 00002's review cycle hit the rework cap on a regression (R3, commit
  e1d4b3c) before converging — worth watching whether 00003's edits to the
  same file reopen that same regression class (base-resolution / qualified
  refs) rather than just the label/marker bugs it targets.

## Project Memories

- See `[[distributed-plugin-supports-main]]`: runtime must support `main`-default repos; never hardcode `master` in plugin runtime code.
