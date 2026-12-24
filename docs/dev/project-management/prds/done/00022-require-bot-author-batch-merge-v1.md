---
catchup: force
design: skip
default_model: sonnet
model_tier_rationale: one jq filter with an exact login list, exact SKILL.md text, and named tests that fail loudly
---
# review-deps-prs offers any author's PR with a dependency-style title for batch merge

Source: agoge run 2026-12-13, finding 1 of 8 (HIGH, mocked, lane trudy), `docs/dev/project-management/audit-results/agoge-2026-12-13.md`.

## Problem

`skills/review-deps-prs/scripts/list-dep-prs.sh` lists a PR when its author is a bot or when its title matches a pattern (`chore(deps)`, `fix(deps)`, `bump `, `update `, `[security]`). The author pattern also accepts the logins `renovate` and `dependabot` with no bot marker, and a person can own such a login. `skills/review-deps-prs/SKILL.md` then ranks a `[security]` title highest, shows no author in its summary, and offers "merge all" for a tier. On a public repo anyone can open a PR with such a title. A user who answers "merge all security" squashes a stranger's PR into the default branch without seeing who wrote it. PRD 00009 adds a CI gate to the merge, not an author gate.

## Solution

Lower-numbered PRDs change this code first: PRD 00008 replaces the per-repo loop with search queries and keeps the jq `select()` that decides which PRs are listed, and PRD 00009 edits the merge step of the skill. Read the script and the skill as they are when this PRD runs and keep their conventions. Find the filter by its `chore\\(deps\\)` text, not by a line number.

1. Bot logins are an exact list of four: `app/renovate`, `renovate[bot]`, `app/dependabot`, `dependabot[bot]`. A person cannot own one of them (GitHub logins hold no `/` and no `[`). The optional-suffix pattern goes away, so a login `renovate` or `dependabot` is not a bot.
2. A PR is listed when its login is in the list, or when its title matches one of today's title patterns (unchanged).
3. Each listed PR object gets one more key, `class`: `"bot"` when the login is in the list, else `"manual"`. Never read `is_bot` (PRD 00008, Risks: the two gh commands disagree on it).
4. `skills/review-deps-prs/SKILL.md`:
   - Step 1 names the four logins and says that the script marks each PR with `class`.
   - Step 2: the three tiers hold `bot` PRs only. Every `manual` PR goes to a fourth group, whatever its title says.
   - Step 3: each summary line shows the author: `- [repo] #123: title (author, age)`. The fourth group has the heading `## Manual, author is not a bot (N PRs)` and comes last.
   - Step 4 gains this exact sentence: `A batch never includes a manual PR. Merge a manual PR only one at a time, after the user names it.`

## Requirements

### Must have
- With the fixture below, the PRs of the author mallory (a login that is not a bot) titled `Update README`, `[security] urgent` and `Bump lodash from 4.17.20 to 4.17.21` are listed with `class` `manual`.
- A PR by the login `renovate` titled `Update parser` is listed with `class` `manual`. A PR by the login `renovate` titled `Refactor parser` is not listed.
- One PR for each of the four bot logins is listed with `class` `bot`.
- `rg -n -F '(\\[bot\\])?' skills/review-deps-prs/scripts/list-dep-prs.sh` returns nothing.
- `rg -n "A batch never includes a manual PR" skills/review-deps-prs/SKILL.md` returns one hit, and `rg -n -F "(author, age)" skills/review-deps-prs/SKILL.md` returns a hit.
- `CHANGELOG.md` `[Unreleased]` `### Fixed` has an entry prefixed `**review-deps-prs**:` saying that a PR from a non-bot author is listed as manual with its author and is never part of a batch merge.

### Nice to have
- None.

## Implementation

### Module: dependency PR classification
- **Location**: `skills/review-deps-prs/scripts/list-dep-prs.sh`, `skills/review-deps-prs/SKILL.md`, `tests/list-dep-prs.bats`, `tests/helpers/stubs/gh`, `tests/fixtures/prs-manual-authors.json`, `tests/README.md`, `CHANGELOG.md`
- **Responsibility**: say for each listed PR whether a known bot wrote it, and keep the rest out of batch merges.
- **Exports**: the `class` key on each PR object that `list-dep-prs.sh` prints.
- New symbols: `GH_STUB_MANUAL_PRS`, `list-dep-prs: a non-bot author with a dependency title is classed manual`, `list-dep-prs: a renovate login without the bot marker is classed manual`, `list-dep-prs: the four bot logins are classed bot`
- **Risk**: a self-hosted Renovate app has another login (for example a company prefix), so its PRs become `manual` and leave the batches. That is the safe side; an allowlist setting is a later PRD if a user needs one. Users who batch-merged their own hand-made bumps now merge them one at a time. The SKILL.md part is prose: only the `rg` checks hold it.

### Dependencies
- dependency PR classification: No dependencies (foundation)

## Test Strategy

Three bats cases in `tests/list-dep-prs.bats` run the script against the new fixture `tests/fixtures/prs-manual-authors.json`. The stub knob `GH_STUB_MANUAL_PRS` selects it: when it is non-empty, the stub replays that fixture for the query that carries PR titles (the title query of `gh search prs` after PRD 00008; `gh pr list` if the script still uses it). Write the fixture in the shape of the fixture that this query replays today. It holds nine PRs: the three PRs of the author mallory, the two `renovate` PRs, and one PR titled `chore(deps): update x` for each of the four bot logins.

The evidence is mocked (stub gh, the product's script). A real check needs a throwaway public repo with a PR from a second account; it is not part of this PRD.

```
Scratch prs.json with author mallory (is_bot: false). Ran:
PATH="$SCRATCH/t/helpers/stubs:$PATH" bash "$T/skills/review-deps-prs/scripts/list-dep-prs.sh"
Listed, per repo: #201 "Update README" mallory, #203 "[security] urgent" mallory,
#204 "chore(deps): add postinstall hook" mallory, #205 "FIX(DEPS): totally a fix" mallory,
#206 "Bump lodash ..." mallory, #207 "update .github/workflows/release.yml" mallory.
Also listed: #208 "Refactor parser" by login renovate and #209 by login dependabot, both
without [bot], because the author regex has an optional (\[bot\])? suffix.
Not listed: "bump: add postinstall" (no space after bump), and the controls "feat: ..." and "Updated docs".
SKILL.md ranks a [security] prefix "Highest"; its summary line "[repo] #123: title (age)" shows no author;
step 5 runs gh pr merge --repo {repo} {number} --squash for "merge all <tier>".
Not exercised: the model's tiering, and whether GitHub has human accounts named renovate or dependabot.
```

## Tasks

### Phase 0: Fix
- [ ] Add the fixture `tests/fixtures/prs-manual-authors.json`, the stub knob `GH_STUB_MANUAL_PRS` in `tests/helpers/stubs/gh`, and the three named tests in `tests/list-dep-prs.bats`; watch them fail - Acceptance: `tests/lib/bats-core/bin/bats tests/list-dep-prs.bats -f "classed"` fails on the unmodified script.
- [ ] Change the jq filter in `skills/review-deps-prs/scripts/list-dep-prs.sh` to the exact login list and add the `class` key; update the header comment of the script (depends on: previous task) - Acceptance: `tests/lib/bats-core/bin/bats tests/list-dep-prs.bats` passes; `rg -n -F '(\\[bot\\])?' skills/review-deps-prs/scripts/list-dep-prs.sh` returns nothing.
- [ ] Edit steps 1 to 4 of `skills/review-deps-prs/SKILL.md` as the Solution says (depends on: previous task) - Acceptance: `rg -n "A batch never includes a manual PR" skills/review-deps-prs/SKILL.md` returns one hit; `rg -n -F "(author, age)" skills/review-deps-prs/SKILL.md` returns a hit; `rg -n "Manual, author is not a bot" skills/review-deps-prs/SKILL.md` returns a hit.
- [ ] Add the three cases and the knob to the `list-dep-prs.sh` tables in `tests/README.md`, and the `### Fixed` entry under `[Unreleased]` in `CHANGELOG.md` (depends on: previous task) - Acceptance: `rg -n "GH_STUB_MANUAL_PRS" tests/README.md` returns a hit; `rg -n "^- \*\*review-deps-prs\*\*: .*manual" CHANGELOG.md` returns a hit in `[Unreleased]`.

## Success Criteria

- The named tests pass; `tests/lib/bats-core/bin/bats tests/` passes; the two `shellcheck` commands of the "Lint shell scripts" step in `.github/workflows/ci.yml` exit 0.
