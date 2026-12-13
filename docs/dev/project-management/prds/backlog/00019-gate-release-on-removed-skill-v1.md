---
design: skip
default_model: opus
model_tier_rationale: new gate logic over git history and a changelog section, with a temp-repo test harness
---
# A release that deletes a whole skill passes the release gate and ships one skill short

Source: agoge run 2026-12-11, finding 8 of 27 (MEDIUM, verified, lane wendy), `docs/dev/project-management/audit-results/agoge-2026-12-11.md`.

## Problem

`dev/bin/release-checks` says "every skill ships a SKILL.md", but it only loops over `skills/*/`. A skill whose directory held only `SKILL.md` disappears from git when the file is removed, so the loop never sees it. The release goes out one skill short while the README still lists six. A tagged, installable release carries the accidental delete. Likelihood is low, the damage is public, and the check claims to prevent it. PRD 00006 (a CI lint) would catch it only after the push.

## Solution

Refuse a release that deletes a `SKILL.md` since the last tag unless the changelog records the removal.

In `dev/bin/release-checks`, directly after the existing `SKILL.md` loop and before any later gate (PRD 00004 adds bats and shellcheck gates to this file first; this check must run before them, so that its tests do not depend on them):

- `last_tag=$(git describe --tags --abbrev=0 2>/dev/null || true)`. If empty, skip the check.
- `removed=$(git diff --name-status "$last_tag" -- 'skills/*/SKILL.md' | awk '$1 == "D" {print $2}')`.
- If `removed` is non-empty, take the `## [Unreleased]` section of `CHANGELOG.md` (lines after that heading up to the next `## [`). If it has no `### Removed` heading, print to stderr `Error: skill removed since <last_tag> with no ### Removed entry in [Unreleased]: <paths>` and `exit 1`.

## Requirements

### Must have
- A repo with tag `v1`, a `skills/a/SKILL.md` deleted after the tag and no `### Removed` in `[Unreleased]`: `dev/bin/release-checks` exits 1 and stderr contains `skill removed since v1`.
- The same repo with `### Removed` under `[Unreleased]`: the output does not contain `skill removed since`.
- A repo with no tags: the check is skipped, and the output does not contain `skill removed since`.
- The last two tests do not assert the exit code: the gates that run after this check (PRD 00004) decide it, and the temp repo has no test suite.
- No CHANGELOG entry: release tooling is not user-visible.

### Nice to have
- None.

## Implementation

### Module: release checks
- **Location**: `dev/bin/release-checks`, `tests/release-checks.bats`, `tests/README.md`
- **Responsibility**: the removed-skill gate and its test.
- **Exports**: none
- New symbols: `release-checks: refuses a skill deletion with no Removed entry`, `release-checks: allows a skill deletion recorded under Removed`, `release-checks: skips the removal check when no tag exists`
- **Risk**: The shared release script (`scripts/release-plugin` in buvis/claude-plugins) first requires a non-empty `[Unreleased]` section, then runs `release-checks`, and stamps the changelog only after that, so `[Unreleased]` exists when this gate runs (read on 2026-12-13; nothing to confirm at build time). PRD 00004 also edits `release-checks` (bats and shellcheck gates); match by anchor text. A deliberate removal must write `### Removed` before it releases.

### Dependencies
- release checks: No dependencies (foundation)

## Test Strategy

The test builds a temp git repo with an initial commit, a tag, `skills/a/SKILL.md`, `skills/b/SKILL.md`, a `CHANGELOG.md` with `## [Unreleased]`, then removes `skills/a/SKILL.md` and runs `dev/bin/release-checks` from that repo (use the absolute path of the script). Evidence, verified in a scratch sandbox with real git and scratch bare remotes:

```
git rm -q skills/watch-ci/SKILL.md, committed as agoge-wendy, then `dev/bin/release patch` printed:
[release] running dev/bin/release-checks
[release]   0.5.2 -> 0.5.3
* [new tag] v0.5.3 -> v0.5.3
[release] ✓ released git-ferry v0.5.3
release rc=0
`git ls-tree --name-only v0.5.3 skills/` printed: skills/catchup-upstream skills/catchup skills/resolve-git-conflicts skills/review-deps-prs skills/sync-plan-issue (watch-ci gone; the README still lists 6 skills).
Control: removing skills/catchup/SKILL.md, whose scripts/ stays, was refused: `Error: skills/catchup/ missing SKILL.md` / `[release] FAILED during: running dev/bin/release-checks` / rc=1.
```

## Tasks

### Phase 0: Gate
- [ ] Add the three named tests in `tests/release-checks.bats`; watch the first fail - Acceptance: `tests/lib/bats-core/bin/bats tests/release-checks.bats -f "refuses a skill deletion"` fails on the unmodified script.
- [ ] Add the gate to `dev/bin/release-checks` (depends on: previous task) - Acceptance: `tests/lib/bats-core/bin/bats tests/release-checks.bats` passes; `shellcheck -S warning dev/bin/release-checks` exits 0.
- [ ] Add a `tests/README.md` section for `release-checks` with its branch table (depends on: previous task) - Acceptance: `rg -n "release-checks" tests/README.md` returns a hit.

## Success Criteria

- The three tests pass; `tests/lib/bats-core/bin/bats tests/` passes; the two `shellcheck` commands of the "Lint shell scripts" step in `.github/workflows/ci.yml` exit 0.
