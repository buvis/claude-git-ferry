# Project Capsule: git-ferry

Generated: 2026-12-13

## Key Invariants

- **Runtime must not hardcode `master`.** git-ferry is published MIT on the buvis marketplace and runs on other people's repos, where `main` is the GitHub default. Detect the default branch dynamically (`git symbolic-ref refs/remotes/origin/HEAD` → `gh repo view` → ref existence → `master` fallback). This overrides the global "master everywhere" rule. Currently VIOLATED in `branch-diff.sh` (lines 16, 22-24) and `github-state.sh` (master-specific failure queries) — PRD 00002 fixes this. Exception: `dev/bin/release` is maintainer-only and may keep `git push origin master`.
- **Helper scripts are pure shell, offline-testable.** The six helpers under `skills/**/scripts/` produce deterministic stdout from git/gh/filesystem state. `gh`-coupled scripts must be testable via a PATH-shadowing stub — never call real GitHub in tests.
- **`list-task-sessions.sh` reads undocumented Claude Code internals** (`sessions-index.json` `.entries[]`, `~/.claude/tasks/<id>/*.json`). It fails LOUD (`schema_unexpected`, `index_unreadable`) when that layout drifts, vs benign skips (`no_project_data`, `no_tasks_dir`, `no_index`). v0.2.1 added this.

## Architecture Decisions

- **Plugin = skills only.** No application code. Each skill is a `SKILL.md` plus optional `scripts/` and `references/`. Six skills: catchup, catchup-upstream, resolve-git-conflicts, review-deps-prs, sync-plan-issue, watch-ci.
- **Deterministic work lives in bash scripts, not skill prose** (per ai-app-design rule): catchup delegates diff/github-state/memory-loading/task-restore to scripts.
- **Releases via `dev/bin/release`**: bumps version in 3 places (plugin.json, self marketplace.json, central buvis-plugins marketplace.json), stamps CHANGELOG, commits, tags, pushes both repos. Already runs `test_*.py` if any exist (none yet).

## Component Boundaries

- `skills/catchup/scripts/`: branch-diff.sh, github-state.sh, load-memories.sh, list-task-sessions.sh, dump-tasks.sh (5 of the 6 tested scripts).
- `skills/review-deps-prs/scripts/list-dep-prs.sh`: the 6th tested script.
- `dev/bin/release`: maintainer tooling (in shellcheck scope; preflight only looks for `test_*.py`, so it does NOT run the bats suite — gap, PRD 00004).
- `tests/`: 33 bats tests, vendored bats-core v1.11.0 submodule, gh PATH stub, fixtures. Coverage by hand-enumerated branch tables in `tests/README.md` (80-100% per script) — those tables must be re-enumerated whenever script branches change.
- `.github/workflows/ci.yml`: shellcheck + bats on ubuntu + macos matrix.

## Active Work

Autopilot batch 202512131200 (fresh, just minted). On master, PRD
`00002-dynamic-default-branch-v1.md` selected and moved to `wip/`; this is
the only in-flight PRD. v0.5.2 already released since the capsule was last
generated; 00001 (test/CI harness) long done.

Scope reminder from the PRD: `dev/bin/release`'s `git push origin master` and
the illustrative `master` mentions in `resolve-git-conflicts/SKILL.md` are
explicitly out of scope — only the catchup runtime path
(`branch-diff.sh`, `github-state.sh`, `catchup/SKILL.md`) is in scope. PRD
00003 (failloud-github-state) shares files with 00002 and must run after it.

Prior-art note for design: `buvis/agent-skills/skills/brush/scripts/collect_facts.py:83-92`
already has a `detect_default_branch` function (found via `engram query`,
portfolio scope) — worth checking its fallback order before writing
`lib/resolve-base.sh` from scratch.

## Related context

Topic queried: "dynamic default branch detection" (repo + portfolio scope).

- `buvis/agent-skills/skills/brush/scripts/collect_facts.py:83-92` — score
  0.0161 (portfolio). A `detect_default_branch` function already exists in
  another buvis skill; check its fallback chain before implementing
  `lib/resolve-base.sh` here, in case the same shape can be reused or ported.
- `docs/dev/project-management/prds/backlog/00010-related-context-relevance-v1.md:105-128`
  — score 0.0302 (repo). Unrelated to this PRD's content; it only matched on
  shared engram/query vocabulary ("Parse engram query rows").
- `[[distributed-plugin-supports-main]]` memory file — score 0.0161. Already
  summarized under Project Memories below; confirms this PRD's premise.

Portfolio staleness (`engram status --scope portfolio`): memory stale=20
dead=1, prd stale=80 dead=1057, code stale=238 dead=690 — nonzero, so some
portfolio hits may be against moved/deleted files; both hits above still
resolved to real paths when checked.

## GitHub State

- 1 open issue (#3: Renovate onboarding PR #2 still unmerged, blocking all
  dependency updates — not actionable by this PRD, just a standing nag).
- 1 open PR (#2, Renovate onboarding, untouched since 2026-10-30).
- CI and CodeQL green on master as of 2026-12-13; no failed workflow runs.
- No releases found via `gh release list` (tags exist but `gh release create`
  still isn't run — PRD 00004, unchanged since last capsule).

## Project Health

- Working tree clean at catchup time (only this session's own capsule edit
  and the new `docs/dev/project-management/autopilot/` state pending).
- CI green on master. No security/dependency advisories surfaced beyond the
  stalled Renovate onboarding (issue #3).

## Project Memories

- See `[[distributed-plugin-supports-main]]`: runtime must support `main`-default repos; never hardcode `master` in plugin runtime code.
