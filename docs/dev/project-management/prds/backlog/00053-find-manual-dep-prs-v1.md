---
design: skip
default_model: sonnet
model_tier_rationale: the query terms, the gh command, the verdict rules and the warning texts are given word for word; the script part has tests that fail loudly
---
# review-deps-prs never finds a manual dependency PR and merges a head it did not check

Source: agoge run 2026-12-25, findings 3 (HIGH, verified) and 8 (MEDIUM, unverified), `docs/dev/project-management/audit-results/agoge-2026-12-25.md`; triage stub 00044; findings R4 to R6 of `docs/dev/project-management/reviews/00008-search-dep-prs-v1-review-2.md`. The defects are in code that no release holds yet.

## Problem

1. `skills/review-deps-prs/scripts/list-dep-prs.sh:92-93` passes the title terms without quotes. GitHub reads the parentheses of `chore(deps)` as grouping and rejects the whole query (live: `Invalid search query`). The script prints a gap line and exits 0, so a dependency PR that a person made is never listed, and every run is "partial". A test pins the broken form, and the gh stub accepts any query.
2. The merge gate of `skills/review-deps-prs/SKILL.md` reads the check state and then runs `gh pr merge` with no pin. A commit that arrives between the two is merged unchecked. The class bot comes from the author of the PR only: a commit that another person pushed to the bot's branch stays in the batch. A `mergeable` value of UNKNOWN has no rule.
3. The skill prints "0 scopes unavailable" when a query was cut at its limit and nothing failed, and it says that the script runs 3 queries, which is true only for a few owners.

## Solution

**Script.** Send the quotes to GitHub. The last line of the title query becomes exactly:

```
        -- '"chore(deps)"' OR '"fix(deps)"' OR 'bump' OR 'update' OR '"[security]"'
```

Checked on 2026-12-28: gh sent this form with `--owner buvis --match title`, and GitHub answered with results and exit 0. The number of operators does not change, so the owner chunks stay as they are.

**Stub.** In the search branch of `tests/helpers/stubs/gh`: when an argument after `--` holds a round or square bracket and is not inside double quotes, print `Invalid search query` on stderr and exit 1. That is what GitHub does.

**Merge gate.** In step 5 of the skill, the command before each merge becomes:

```
gh pr view --repo {repo} {number} --json statusCheckRollup,mergeable,headRefOid,commits --jq '{mergeable, headRefOid, statusCheckRollup, foreign: ([.commits[].authors[].login | select(IN("app/renovate", "renovate[bot]", "app/dependabot", "dependabot[bot]") | not)] | unique)}'
```

and the merge becomes:

```
gh pr merge --repo {repo} {number} --squash --match-head-commit {headRefOid}
```

New rules beside the verdict table:

- `mergeable` is UNKNOWN: GitHub still computes it. Wait 5 seconds and read once more. Still UNKNOWN: the verdict is pending.
- Batch only: a bot PR with a non-empty foreign list is skipped with the reason "commits by NAMES". It can be merged one at a time after the user names it, as a manual PR.
- The merge fails because the head moved: report it under Skipped with the reason "new commits since the check". Do not try again in the same run.
- An empty check set still merges. That is the decision of PRD 00009, and this PRD keeps it.

**Texts.** Step 1: replace "This runs 3 owner-scoped `gh search prs` queries" with "This runs owner-scoped `gh search prs` queries", and keep the rest of the sentence. Step 3: two warnings. For a Gap count above 0: "⚠ triage partial: N scopes unavailable". For each `(truncated: ...)` marker: "⚠ triage partial: N queries cut at the limit", where N is the number of markers. Both can appear.

## Requirements

### Must have
- The title query reaches gh as nine separate arguments after `--`, and the three terms with brackets carry double quotes.
- With the stricter stub, the old form of the query fails the happy-path test.
- `skills/review-deps-prs/SKILL.md` has no `gh pr merge` command without `--match-head-commit`, except the `--auto` alternative.
- A bot PR with a commit by another author is never merged in a batch.
- The skill never prints "0 scopes unavailable".

### Nice to have
- None.

## Implementation

### Module: dependency PR search
- **Location**: `skills/review-deps-prs/scripts/list-dep-prs.sh`, `tests/helpers/stubs/gh`, `tests/list-dep-prs.bats`
- **Responsibility**: send a query that GitHub accepts, and test against a stub that rejects what GitHub rejects.
- **Exports**: none
- New symbols: none
- **Risk**: manual PRs now appear in the list. That is the purpose. They are in the class manual, so no batch merges them.

### Module: merge gate text
- **Location**: `skills/review-deps-prs/SKILL.md`, `CHANGELOG.md`, `tests/README.md`
- **Responsibility**: merge only the head that was checked, and only the bot's commits in a batch.
- **Exports**: none
- New symbols: `headRefOid`
- **Risk**: GitHub takes a commit's login from its e-mail address, and anybody can write any address into a commit. The rule stops an honest extra commit and a careless one, not a forger. A bot that a company hosts under another name shows up as foreign and needs a single merge. The gate stays prose, as PRD 00009 decided; no test holds it.

### Dependencies
- dependency PR search: No dependencies (foundation)
- merge gate text: No dependencies (foundation)

## Test Strategy

Bats with the gh stub. Change the expected block in the existing case "list-dep-prs: the title query's search terms and OR operators reach gh as separate, exact argv elements in order" to the new form. Add one case:

- "list-dep-prs: the stub rejects an unquoted bracket like GitHub does" (it calls the stub directly with the old arguments and expects exit 1)

Live evidence, 2026-12-25 and 2026-12-28:

```
old form: Invalid search query "( chore(deps) OR fix(deps) OR bump ...   === Gap count: 2 ===   rc 0
new form: gh search prs --owner buvis --match title --state open ... -- '"chore(deps)"' OR '"fix(deps)"' OR bump OR update OR '"[security]"'   5 rows, rc 0
gh pr view 380 --repo buvis/gems --json headRefOid,mergeable,commits   one commit, author login renovate[bot], MERGEABLE
```

## Tasks

### Phase 0: Foundation
- [ ] Make the stub reject an unquoted bracket and add the stub case (no deps) - Acceptance: the new case passes, and `tests/lib/bats-core/bin/bats tests/list-dep-prs.bats -f "happy path"` fails with the old query.

### Phase 1: Core
- [ ] Change the title query and the expected block of the argv case (depends on: Phase 0) - Acceptance: `tests/lib/bats-core/bin/bats tests/list-dep-prs.bats` passes.
- [ ] Apply the merge gate and the text changes to the skill (depends on: Phase 0) - Acceptance: `rg -n "match-head-commit" skills/review-deps-prs/SKILL.md` returns a hit; `rg -n "runs 3 owner-scoped" skills/review-deps-prs/SKILL.md` returns nothing; `rg -n "queries cut at the limit" skills/review-deps-prs/SKILL.md` returns a hit; `rg -n "UNKNOWN" skills/review-deps-prs/SKILL.md` returns a hit.

### Phase 2: Record
- [ ] Write the `list-dep-prs.sh` table of `tests/README.md` again from the code (the owner chunks and the missing author have no row today), and correct its Summary row. In `CHANGELOG.md` `[Unreleased]` `### Fixed`, extend the review-deps-prs bullet about CI check status: a merge is pinned to the head that was checked, and a bot PR with commits by another author is never in a batch (depends on: Phase 1) - Acceptance: `rg -n "^- \*\*review-deps-prs\*\*: .*head that was checked" CHANGELOG.md` returns one hit in `[Unreleased]`.

## Success Criteria

- `tests/lib/bats-core/bin/bats tests/` passes; `shellcheck -S warning skills/review-deps-prs/scripts/list-dep-prs.sh tests/helpers/stubs/gh` exits 0.
