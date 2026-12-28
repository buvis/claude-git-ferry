---
design: skip
default_model: sonnet
model_tier_rationale: one jq filter, one fixture, one doc line, with named bats tests
---
# Dependency triage lists PRs from archived repos and names the wrong bot login forms

Closed 2026-12-28: absorbed by PRD 00008, whose code is on master.

Source: agoge run 2026-12-11, findings 13 and 18 of 27 (LOW, verified, lanes heidi and wendy), `docs/dev/project-management/audit-results/agoge-2026-12-11.md`. The user approved the pair as one cluster.

## Problem

1. `skills/review-deps-prs/scripts/list-dep-prs.sh` lists open PRs from every repo the token reaches, archived ones included. Of 38 reachable repos, 7 are archived and 3 of their open PRs match the filter. Archived repos cannot take a merge, so triage offers PRs that fail at merge time (the merge failure itself was not run, because it is a write).
2. `skills/review-deps-prs/SKILL.md` line 21 lists the login forms `app/renovate`, `renovate[bot]` and `dependabot[bot]` and omits `app/dependabot`, the form live gh returns. The script's regex covers all four, so nothing breaks today; only the model-facing text is wrong. Also, `gh search prs` emits `renovate[bot]` with `is_bot:false`; PRD 00008's Risks section records this since 2026-12-13, so it needs no task here.

## Solution

- In `list-dep-prs.sh` change the enumeration to `gh api user/repos --paginate --jq '.[] | select(.archived | not) | .full_name'`.
- In `SKILL.md` line 21 change the parenthesis to `(\`app/renovate\`, \`renovate[bot]\`, \`app/dependabot\`, \`dependabot[bot]\`)`.

## Requirements

### Must have
- With a user-repos fixture holding one archived and one active repo, `list-dep-prs.sh` prints only the active repo's section.
- `rg -n "app/dependabot" skills/review-deps-prs/SKILL.md` returns a hit.
- `CHANGELOG.md` `[Unreleased]` `### Fixed` has an entry prefixed `**review-deps-prs**:` saying archived repos are skipped.

### Nice to have
- None.

## Implementation

### Module: dependency PR listing
- **Location**: `skills/review-deps-prs/scripts/list-dep-prs.sh`, `skills/review-deps-prs/SKILL.md`, `tests/list-dep-prs.bats`, `tests/helpers/stubs/gh`, `tests/fixtures/user-repos-archived.json`, `CHANGELOG.md`
- **Responsibility**: skip archived repos; correct login forms.
- **Exports**: stub knob `GH_STUB_ARCHIVED` (when non-empty `api user/repos` emits the archived fixture)
- New symbols: `list-dep-prs: archived repo is not listed`, `GH_STUB_ARCHIVED`
- **Risk**: the stub applies the jq query to a fixture, so the new filter runs for real in the test. PRD 00008 may replace this script with a search call; if it lands first, move the archived filter into its design instead. PRD 00016 edits the same stub and test file; match by anchor text.

### Dependencies
- dependency PR listing: No dependencies (foundation)

## Test Strategy

Evidence for the archived repos, verified against live gh (read-only):

```
`gh api user/repos --paginate` returns 38 repos. 7 have `.archived`.
The script's own filter, run on those 7 repos, matches 3 open PRs: `buvis/buvis-pybase #126 app/renovate 2025-12-29`, `doogat/doogat-core #66` and `doogat/doogat-integrations #62`.
`gh repo view buvis/buvis-pybase --json isArchived` -> {"isArchived":true}
Login forms: `gh pr list --repo buvis/gems --author app/dependabot` -> {"is_bot":true,"login":"app/dependabot"}. Live list-dep-prs.sh run: rc=0, 42 PR objects in 16 repos, logins app/dependabot (2) and app/renovate (40), no [bot] forms.
```

## Tasks

### Phase 0: Fix
- [ ] Add the fixture, the `GH_STUB_ARCHIVED` knob and `list-dep-prs: archived repo is not listed`; watch it fail - Acceptance: `tests/lib/bats-core/bin/bats tests/list-dep-prs.bats -f "archived repo"` fails on the unmodified script.
- [ ] Add the `select(.archived | not)` filter to the enumeration (depends on: previous task) - Acceptance: `tests/lib/bats-core/bin/bats tests/list-dep-prs.bats -f "archived repo"` passes.
- [ ] Edit `SKILL.md` line 21 (no deps) - Acceptance: `rg -n "app/dependabot" skills/review-deps-prs/SKILL.md` returns a hit.
- [ ] Add the `### Fixed` entry in `CHANGELOG.md` (depends on: previous tasks) - Acceptance: `rg -n "^- \*\*review-deps-prs\*\*: .*archived" CHANGELOG.md` returns a hit in `[Unreleased]`.

## Success Criteria

- The named test passes; `tests/lib/bats-core/bin/bats tests/` passes; the CI shellcheck set exits 0.
