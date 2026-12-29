# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- **git-ferry**: new `prune-worktrees` skill classifies every git worktree into a lifecycle state (main, detached, dirty, merged, conflict, stale, merge-ready, prunable) and removes only provably-merged worktrees and orphan branches after confirmation, never a dirty, conflicting, or unmerged one.
- **catchup**: load-memories.sh accepts a project path as its first argument
- **watch-ci**: PR checks summary lists the open PR's failing and pending checks from every provider

### Changed

- **watch-ci**: polling now runs as one deterministic script call (`watch-run.sh`) instead of an agent poll loop, so a 10-minute CI run no longer costs one model turn per poll.
- **catchup**: text from GitHub is printed inside `<<<UNTRUSTED` fences, without control bytes; each latest workflow run line starts with `- `, so a workflow name cannot pose as a header or a fence

### Fixed

- **catchup-upstream**: the upstream sync no longer prints a token in a remote URL, not even when a fetch or a push fails or git warns about credentials in a URL, and an argument that is not a GitHub owner/repo (including a leading-hyphen owner or a second argument) is refused
- **catchup-upstream**: a remote name that starts with a hyphen no longer reaches git as an option, and shell syntax in a remote, branch or file name is not run
- **catchup-upstream**: when the push to origin fails, the skill stops and asks instead of rebasing, because the rebase put the changes that you skipped into your fork
- **catchup-upstream**: an upstream tag or a local branch named like the upstream tracking branch no longer hides new upstream commits
- **catchup**: a release tag that looks like an option no longer reaches git as one
- **review-deps-prs**: a PR from a non-bot author is listed as manual with its author and is never part of a batch merge
- **catchup**: large branches no longer load the full diff; above 4000 changed lines (`BRANCH_DIFF_MAX_LINES`) the branch diff prints a `FULL_DIFF_OMITTED` marker instead; a limit that is not a whole number warns and uses 4000
- **catchup**: project memories are found for paths that contain `_` or other non-alphanumeric characters
- **catchup**: the GitHub survey prints `detached` on a detached HEAD, keeps spaced workflow names whole, shows error lines per failed job (up to 3), drops the phantom `origin` branch, prints `none required` and `running` for empty values, and reads only the repo in its header
- **catchup-upstream**: the skill stops after the review table and waits for the user's reply before it cherry-picks, merges or pushes
- **watch-ci**: a failed run offers debugging from the collected logs instead of naming a skill this plugin does not ship
- **sync-plan-issue**: the issue body goes to a temp file of its own, not to a fixed path in /tmp, so two sessions cannot post each other's text
- **sync-plan-issue**: a failed read of the issue body stops the update instead of replacing the whole body with the plan summary
- **catchup-upstream**: the upstream default branch is read without a pipe, so hook profiles that block pipes no longer stop the sync
- **catchup**: branch-diff.sh, github-state.sh, and the catchup prose detect the repo's real default branch (via `origin/HEAD`, `gh`, remote or local refs) instead of assuming `master`, so catchup works correctly on `main`-default repos.
- **watch-ci**: resolves the CI run by commit instead of branch name, so it works on a detached HEAD.
- **watch-ci**: falls back to the ntfy notification when the `notify.py` hook fails, instead of dropping the notification silently.
- **watch-ci**: a branch name containing shell syntax reaches the notification as literal text and never executes, closing a command-injection path.
- **watch-ci**: a permanently rate-limited run now still reaches `RESULT: timeout` instead of polling forever, and the timeout now sends a notification.
- **watch-ci**: a `gh` transport failure is now reported as an explicit `ERROR:` line instead of silently becoming `no_runs` or an "unknown" status.
- **watch-ci**: an unrecognized run conclusion now reports the same token to the notification and the `RESULT:` line, and still collects failure detail.
- **review-deps-prs**: discovery now runs a constant number of `gh search prs` calls instead of one `gh pr list` call per repo, so a rate-limited repo no longer drops out of triage silently and an archived repo's PRs are no longer listed.
- **review-deps-prs**: discovery no longer aborts when a PR has a null or missing author, and the renovate/dependabot author-axis searches now chunk owners the same way the title search does, so an account with 7 or more owners no longer silently loses author-axis coverage.
- **review-deps-prs**: dependency PR merges (individual and batch) are now gated on CI check status; red or pending PRs are skipped loudly with a follow-up hint instead of being merged on unprotected repos.
- **catchup**: the Related context section no longer returns only the PRD its topic was built from; the topic now comes from that PRD's Problem Statement instead of its title, the PRD is filtered from the results, and one widened query runs before reporting no prior art.
- **catchup**: the Related context section now prints a line outside a git work tree instead of dying under `set -e`, keeps the staleness text an `engram status` failure still wrote to stdout instead of discarding it, and keeps all of a surviving hit's body lines alongside it instead of dropping them.

### Removed

- **catchup**: catchup no longer restores tasks from the previous session, because the task tools and task store it relied on no longer exist.

## [0.5.2] - 2026-12-10

### Fixed

- **watch-ci**: the notify step runs `~/.claude/hooks/notify.py --send` when that hook exists, so the notification is signed and goes to the desktop or the phone by presence. The `NTFY_URL` and `NTFY_TOPIC` curl stays as the fallback.

## [0.5.1] - 2026-10-25

### Fixed

- **review-deps-prs**: the discovery script now walks every repo the token can reach, including organization repos, instead of the account's own repos only; recognizes bot authors that `gh` reports as `app/renovate` or `app/dependabot`; and stops with a message when the repo enumeration fails instead of exiting silently.

## [0.5.0] - 2026-10-10

### Changed

- **catchup, catchup-upstream, sync-plan-issue**: working documents (PRDs, plans, reviews, capsule, keepers) are read from and written to `docs/dev/project-management/` instead of `dev/local/`. Unmigrated `dev/local/` keepers and legacy upstream cursors are still found.

## [0.4.1] - 2026-10-10

### Fixed

- **watch-ci**: ntfy notifications authenticate through `~/.netrc` and report HTTP errors instead of failing silently against protected servers.

## [0.4.0] - 2026-08-26

### Changed

- **catchup**: the project capsule is now written to `dev/local/meta/project-capsule.md`, and the capsule, decisions and troubleshooting keepers are read from `dev/local/meta/` first, falling back to the older `dev/local/<name>` when `meta/` has no copy. Stores that have not migrated keep working; migrated ones stop depending on the root compat symlink.
- **catchup-upstream**: the legacy `upstream-cursor` is looked for, and deleted, at both `dev/local/meta/upstream-cursor` and `dev/local/upstream-cursor`.

## [0.3.0] - 2026-08-05

### Added

- **catchup**: catchup now harvests the repo's review files into engram so their findings outlive those files.
- **catchup**: the capsule gains a "Related context" section - catchup refreshes the repo's engram index, queries it at repo and portfolio scope for the session's own topic (branch name plus the wip PRD's title), and records the scored hits with a staleness stamp, so prior work related to what you are about to do is on the page before you start. The section is always written: when engram is unavailable, the session has no topic, or nothing matched, it says so in one line rather than vanishing, because a missing section reads as "nothing related exists". The staleness stamp is taken at portfolio scope so it covers the widest query above it, and the topic - built from a branch name and a PRD title, both of which can contain shell metacharacters - is passed as a quoted variable rather than interpolated into a command string.

## [0.2.2] - 2026-07-19

### Fixed

- **sync-plan-issue**: issue-body update flow is now file-based (`--body-file` + Edit tool). The previous `body=$(...)`/`"$updated_body"` shape cannot work under per-call shells - variables reset between tool calls, so the edit shipped an empty body - and the assignment prefix broke permission matching.

### Added

- **ci**: offline bats test suite characterizing the six helper scripts, gated by `shellcheck -S warning` (covers scripts, test helpers, and `dev/bin/release`) and run on `ubuntu-latest` and `macos-latest` via GitHub Actions on every push and PR.

## [0.2.1] - 2026-06-09

### Fixed

- **catchup**: task restore now fails loud — if Claude Code's `sessions-index.json` layout drifts, `list-task-sessions.sh` returns a distinct `schema_unexpected`/`index_unreadable` error that catchup surfaces in its report, instead of silently restoring nothing.

## [0.2.0] - 2026-05-13

### Changed

- **catchup**: Phase 4 now auto-restores tasks from the most-recent prior session for the current project (silent if none), absorbing the standalone `restore-tasks` skill. Adds `list-task-sessions.sh` and `dump-tasks.sh` under `catchup/scripts/`.

## [0.1.0] - 2026-05-11

### Added

- Initial release with 6 skills:
  - `catchup` — hydrate context before starting work: branch diff, GitHub state, capsule refresh, memory load.
  - `catchup-upstream` — selectively replay upstream commits onto a fork using a merge-graph cursor.
  - `resolve-git-conflicts` — guided resolution for merge, rebase, cherry-pick, and stash conflicts.
  - `watch-ci` — poll GitHub Actions to completion after a push or PR; summarize failures.
  - `sync-plan-issue` — push the active plan summary to a new or existing GitHub issue.
  - `review-deps-prs` — triage Renovate/Dependabot/manual dependency PRs across all repos by severity.
- Skill helper scripts (`catchup/scripts/*.sh`, `review-deps-prs/scripts/list-dep-prs.sh`) reference `${CLAUDE_SKILL_DIR}` for plugin-compatible paths.
