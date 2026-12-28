---
design: skip
default_model: sonnet
model_tier_rationale: text edits with the final wording given; each has a search that fails loudly
eligibility: cd docs/dev/project-management/prds/done && ls 00003-failloud-github-state-v1.md 00051-watch-every-ci-run-v1.md 00052-keep-ignored-files-on-prune-v1.md 00053-find-manual-dep-prs-v1.md 00054-lint-every-script-and-isolate-tests-v1.md 00055-qualify-base-branch-refs-v1.md 00056-bound-and-complete-catchup-context-v1.md 00057-fence-remaining-catchup-text-v1.md
---
# The changelog, the README and the descriptions say things that are not true

Source: agoge run 2026-12-25, findings 20, 21, 22, 26, 27 and 28 (all LOW), `docs/dev/project-management/audit-results/agoge-2026-12-25.md`. This PRD runs last, directly before the release: the PRDs 00051 to 00057 and 00003 still change the same changelog section.

## Problem

1. The changelog says that the search for dependency PRs runs a constant number of calls. It grows with the number of owners.
2. The changelog says that text from GitHub is printed inside fences. Titles, authors and branch names are printed on one line, cleaned but not fenced.
3. The changelog lists fixes for defects in code that no release ever held. A user reads about failures that they never had.
4. `skills/catchup-upstream/SKILL.md` says that it takes a GitHub URL. It refuses the SSH form.
5. The plugin descriptions and the README tagline do not mention the worktree skill.
6. The release section of the README does not say that gh must be logged in, and that the command publishes.

## Solution

1. `CHANGELOG.md`, `[Unreleased]`, by the start of each bullet:
   - review-deps-prs "discovery now runs a constant number of": say "discovery now runs a few `gh search prs` calls per group of owners instead of one `gh pr list` call per repo", and keep the rest of the sentence.
   - catchup "text from GitHub is printed inside": say "longer text from GitHub is printed inside `<<<UNTRUSTED` fences, and one-line values such as titles and branch names are printed on one line without control characters", and keep the rest.
   - A bullet under `### Fixed` stays only when the defect was in release 0.5.2. Check each one: `git show v0.5.2:PATH` shows the code of that release. Delete a bullet about code that 0.5.2 does not have. When it describes something that a user needs to know about the new code, move that part into the `### Added` or `### Changed` bullet of the same skill. Known cases on 2026-12-28: the watch-ci bullets about the rate limit, the transport failure and the unrecognized conclusion (`skills/watch-ci/scripts/watch-run.sh` is not in 0.5.2), and the review-deps-prs bullet "discovery no longer aborts when a PR has a null or missing author".
2. `skills/catchup-upstream/SKILL.md`: the hint becomes `"[owner/repo or https GitHub URL]"`, and the list item becomes "An https GitHub URL (e.g. `https://github.com/banyudu/claude-warden`). The SSH form is refused: use `owner/repo`."
3. `.claude-plugin/plugin.json` and the plugin entry of `.claude-plugin/marketplace.json`: the description ends with "GitHub issue sync, dependency PR triage, and worktree pruning." The top description of `.claude-plugin/marketplace.json` ends with "issue sync, dep-PR triage, worktree pruning." The README tagline ends with "CI waits, leftover worktrees, GitHub busywork."
4. `README.md`, section Releasing, after the clone command: "The script needs an authenticated `gh` (`gh auth login`). It pushes a tag and publishes a GitHub Release, so run it only when the changelog section is final."

The plugin's entry in the central marketplace repo has its own description. That repo is outside this one: this PRD does not change it.

## Requirements

### Must have
- No bullet under `[Unreleased]` `### Fixed` describes a defect that release 0.5.2 does not have.
- The argument rules of `resolve-upstream-remote.sh` do not change (decision of PRD 00024: `owner/repo` and https only).
- The two descriptions of the plugin in this repo are the same text.
- No version number changes, and nothing is released.

### Nice to have
- None.

## Implementation

### Module: release texts
- **Location**: `CHANGELOG.md`, `README.md`, `.claude-plugin/plugin.json`, `.claude-plugin/marketplace.json`, `skills/catchup-upstream/SKILL.md`
- **Responsibility**: say what the release does.
- **Exports**: none
- New symbols: none
- **Risk**: a wrongly deleted bullet hides a real fix. The check against the tag comes before each deletion, and the commit message names each deleted bullet with its evidence.

### Dependencies
- release texts: No dependencies (foundation)

## Test Strategy

Premise: the PRDs 00051 to 00057 and 00003 are in `docs/dev/project-management/prds/done/`. If one is not there, stop and report: a later PRD would add bullets again. The statement about publishing was read in the shared release script; check it again with `rg -n "gh release" ../claude-plugins/scripts/release-plugin` before it is written. If that repo is not beside this one, take the text from finding 28 of the report.

## Tasks

### Phase 0: Foundation
- [ ] Check every `### Fixed` bullet of `[Unreleased]` against tag `v0.5.2` and apply edit 1 (no deps) - Acceptance: `rg -n "constant number" CHANGELOG.md` returns nothing; the commit message lists each deleted or moved bullet with the command that proved it.

### Phase 1: Core
- [ ] Apply the edits 2 to 4 (depends on: Phase 0) - Acceptance: `rg -c "worktree pruning" .claude-plugin/plugin.json .claude-plugin/marketplace.json` prints 1 and 2; `rg -n "https GitHub URL" skills/catchup-upstream/SKILL.md` returns two hits; `rg -n "gh auth login" README.md` returns a hit; `dev/bin/lint-plugin` prints `LINT: ok`.

## Success Criteria

- `tests/lib/bats-core/bin/bats tests/release-checks.bats tests/lint-plugin.bats tests/print-release-notes.bats` passes; `git diff v0.5.2 -- .claude-plugin` shows description changes only.
