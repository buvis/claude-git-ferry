---
name: review-deps-prs
description: Use when triaging open Renovate/Dependabot/manual dependency PRs across all repos, grouped by severity, with individual or batch merge. Triggers on "review deps", "review dependency prs", "check dep updates", "dependency prs", "dep updates".
---

# Review Dependency PRs

List, triage, and act on dependency update PRs across all accessible repos.

## Workflow

### 1. Gather PRs

Run the discovery script:

```bash
"${CLAUDE_SKILL_DIR}/scripts/list-dep-prs.sh"
```

This runs 3 owner-scoped `gh search prs` queries against every repo the token can reach (own, collaborator and organization repos): one by renovate author, one by dependabot author, and one by title keywords, chunked across owners when the owner-operator budget requires more than one query to cover them all. It finds dependency PRs by:
- **Author**: the renovate or dependabot bot, in any login form `gh` reports (`app/renovate`, `renovate[bot]`, `app/dependabot`, `dependabot[bot]`)
- **Title pattern**: starts with "chore(deps):", "fix(deps):", "bump", "update", "[security]"

The script marks each PR with `class`: `bot` when the author login is `app/renovate`, `renovate[bot]`, `app/dependabot` or `dependabot[bot]`, else `manual`.

### 2. Classify into tiers

Group each `bot` PR into one of three tiers. The tiers hold `bot` PRs only. Every `manual` PR goes to a fourth group, "Manual, author is not a bot", whatever its title says.

| Tier | Criteria | Priority |
|------|----------|----------|
| **Security** | Has "security" label, CVE in title, or "[security]" prefix | Highest — review first |
| **Major** | Semver major version bump (title contains major version change) | Medium — breaking changes possible |
| **Minor/patch** | Everything else | Lowest — usually safe |

### 3. Present summary

If the script's trailing Gap count is non-zero, prepend "⚠ triage partial: <N> scopes unavailable" to the summary. A `(truncated: ...)` marker in the script's output also means the sweep is partial even when Gap count is 0 — prepend the same warning when any such marker appears.

Present grouped results to the user:

```
## Security (N PRs)
- [repo] #123: title (author, age)

## Major (N PRs)
- [repo] #456: title (author, age)

## Minor/Patch (N PRs)
- [repo] #789: title (author, age)

## Manual, author is not a bot (N PRs)
- [repo] #321: title (author, age)
```

Include PR age (days since created) to highlight stale PRs.

If no dependency PRs found, say so and stop.

### 4. Offer actions

After presenting the summary, offer:

1. **Merge individual** — "merge [repo]#123"
2. **Batch merge by tier** — "merge all minor/patch" or "merge all security"
3. **Approve individual** — "approve [repo]#123"
4. **Skip** — move on without action

A batch never includes a manual PR. Merge a manual PR only one at a time, after the user names it.

### 5. Execute actions

For each merge, individual or batch, verify check state before merging — never run `gh pr merge` without this preceding step:

```bash
gh pr view --repo {repo} {number} --json statusCheckRollup,mergeable
```

Classify the result with the verdict table below. Then:

- **green** or **no-checks**: merge.
  ```bash
  gh pr merge --repo {repo} {number} --squash
  ```
- **red**, **pending**, or **conflicting**: skip — do not merge. Record the reason for the results report.

Batch merge ("merge all minor/patch", "merge all security"): verify each candidate `bot` PR in the tier the same way (never a `manual` PR), merge only green/no-checks verdicts, and accumulate skips with their reasons. One red or pending PR never aborts the batch — continue with the rest.

Where a repo has auto-merge enabled, `gh pr merge --auto` may be offered as an alternative that delegates the gate to GitHub. The explicit verify-then-merge gate above stays the default, because auto-merge is unavailable exactly on the unprotected repos this gate exists for.

For each approve:
```bash
gh pr review --repo {repo} {number} --approve
```

Report results in three buckets:

- **Merged**: PRs that passed the gate and merged successfully.
- **Skipped**: PRs the gate declined to merge, each with its reason — "checks failing", "checks pending", "merge conflict", or the raw unknown verdict value — and a follow-up hint: "checks failing"/"checks pending" -> re-run after CI goes green, or use watch-ci on that repo; "merge conflict" -> use resolve-git-conflicts.
- **Failed**: PRs where the gate passed (green or no-checks) but the `gh pr merge` command itself errored.

### Verdict table

Classify a PR's `statusCheckRollup` entries and `mergeable` field into one verdict: **green**, **red**, **pending**, **no-checks**, or **conflicting**. `mergeable: CONFLICTING` always wins and verdicts as conflicting regardless of checks. Otherwise: empty rollup is no-checks; if every entry is green, the verdict is green; if any entry is red, the verdict is red (red beats pending); else if any entry is pending, the verdict is pending.

| Value | Kind | Verdict |
|-------|------|---------|
| `SUCCESS` | check-run conclusion | green |
| `SKIPPED` | check-run conclusion | green |
| `NEUTRAL` | check-run conclusion | green |
| `FAILURE` | check-run conclusion | red |
| `CANCELLED` | check-run conclusion | red |
| `TIMED_OUT` | check-run conclusion | red |
| `ACTION_REQUIRED` | check-run conclusion | red |
| `STALE` | check-run conclusion | red |
| `STARTUP_FAILURE` | check-run conclusion | red |
| `QUEUED` | check-run status | pending |
| `IN_PROGRESS` | check-run status | pending |
| `PENDING` | check-run status | pending |
| `WAITING` | check-run status | pending |
| `REQUESTED` | check-run status | pending |
| `SUCCESS` | commit-status state | green |
| `FAILURE` | commit-status state | red |
| `ERROR` | commit-status state | red |
| `PENDING` | commit-status state | pending |
| `EXPECTED` | commit-status state | pending |
| *(empty rollup)* | — | no-checks |
| *(any other/unrecognized value)* | — | red (unknown -> not-green: skip, quoting the raw value) |

## Error Handling

| Situation | Action |
|-----------|--------|
| `gh` not authenticated | Stop with message |
| No repos found | Stop with message |
| Checks failing or pending (verdict red/pending/conflicting) | Skip — do not merge; report the reason and a follow-up hint, continue with remaining |
| PR merge fails (merge command errors after a green/no-checks verdict) | Report failure, continue with remaining |
| Rate limited | Report the named (unavailable: ...) scope and continue; see the trailing gap count |
