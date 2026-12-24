# Design: skill hygiene leftovers (PRD 00013)

## Architecture fit

Plugin = skills only (project capsule). Four edits to skill prose, one to a catchup helper script, plus README, CHANGELOG, bats and coverage-table upkeep. No new module, no new script. All PRD premises verified against HEAD 31bd30d: the `| grep` line is at `skills/catchup-upstream/SKILL.md:31`, the `superpowers` offer at `skills/watch-ci/SKILL.md:28`, four `/tmp/plan-issue-body.md` uses in `skills/sync-plan-issue/SKILL.md` step 6. PRD 00005 is in `prds/hold/`, but its watcher rewrite of `watch-ci` is already on master (`scripts/watch-run.sh`), so the watch-ci tasks are not blocked.

## Module placement

All edits to existing files:

- `skills/catchup/scripts/load-memories.sh`
- `tests/load-memories.bats`, `tests/README.md`
- `skills/catchup-upstream/SKILL.md`
- `skills/sync-plan-issue/SKILL.md`
- `skills/watch-ci/SKILL.md`
- `README.md`, `CHANGELOG.md`

## Interfaces & contracts

### load-memories.sh

`load-memories.sh [project-path]`. Replace line 7 with exactly:

```bash
MEMORY_DIR="$HOME/.claude/projects/$(printf '%s\n' "${1:-$(pwd)}" | tr '/.' '-')/memory"
```

Output format and exit codes are unchanged. The header comment says the argument is an optional project path, default the working directory. The path is encoded as given: no resolving, no trailing-slash trimming.

bats case name, verbatim: `load-memories: reads the memory dir of the path given as the first argument`. It passes a path other than `$(pwd)` (`/some/other.project`), seeds `$TEST_TEMP_DIR/home/.claude/projects/-some-other-project/memory/foo.md`, and asserts status 0 and the `--- foo.md ---` header.

`tests/README.md`, load-memories.sh section: `Branches (6 total):`; new row `| 6 | First argument given - its path is encoded instead of the working directory | \`load-memories: reads the memory dir of the path given as the first argument\` | yes |`; `**Coverage: 5/6 = 83%**`; Summary row `| load-memories.sh | 6 | 5 | 83% | yes |`.

### README.md

Directly before `## Why "git-ferry"`:

```markdown
## Platforms

macOS and Linux only. Windows is not supported: the skills' helper scripts are bash, and CI tests them on macOS and Linux.
```

### catchup-upstream, "Determine the default branch"

```bash
gh repo view <owner>/<repo> --json defaultBranchRef -q .defaultBranchRef.name
```

`<owner>/<repo>` is the upstream from Step 1; when the remote was inferred, read it from the remote URL already seen in Step 1. If that URL's host is not github.com, or the command exits non-zero or prints nothing (gh missing or unauthenticated, upstream not on GitHub), run, with no pipe:

```bash
git remote show <remote>
```

and read the branch from its `HEAD branch:` line. Keep the sentence "Use whatever branch upstream considers default (usually `main` or `master`)." The name printed is `<branch>` in the later steps.

### sync-plan-issue, step 6

The step starts with: run `mktemp` (no arguments) and use the path it prints, written out in full, in every later command of this step. `<body-file>` below is that path. On the update path, Read `<body-file>` after the dump, then edit it. On the create path, Read the empty `<body-file>` and write the formatted plan to it with the Write tool.

The four `/tmp/plan-issue-body.md` mentions become `<body-file>`:

- `gh issue view <issue-number> --json body -q .body > <body-file>`
- "Edit `<body-file>` with the Edit/Write tool: ..."
- `gh issue edit <issue-number> --body-file <body-file>`
- `gh issue create --title "<title>" --body-file <body-file>`

The sentence about shell variables not surviving between tool calls stays. The literal `--body-file <body-file>` appears exactly twice in the file.

### watch-ci

Table row `failure`, Action cell, verbatim: ``The script already printed failed-job names and `--log-failed` output above the RESULT line. Summarize them. Offer to debug the failure from the collected logs.``

Table rows `cancelled` and `timeout` drop "stop" (`Report it.` / `Report the last-seen status line printed just above RESULT.`), and one sentence under the table says: after every `RESULT:` line, continue with "PR checks". Without this the two rows would end the skill before the new step.

New section `## PR checks`, between the Workflow table and `## Error Handling`:

1. Run `gh pr view --json number,state -q 'select(.state == "OPEN") | .number'`. A non-zero exit or empty output means the branch has no open PR: skip this section and print nothing.
2. Run `gh pr checks <number> --json name,bucket,link` once. No polling; polling is the watcher's job.
3. Exit 0 or exit 8 (checks pending, per `gh pr checks --help`) is a result. Any other non-zero exit: print `(unavailable: gh pr checks failed)`.
4. On a result, print one line per check whose `bucket` is `fail`, `cancel` or `pending`: name, bucket, link. When there are none, print `PR checks: none failing or pending`.

The frontmatter `description` is unchanged.

### CHANGELOG.md, under `## [Unreleased]` (merge into the existing `### Fixed` / `### Added` headings)

Fixed:

- `- **catchup-upstream**: the upstream default branch is read without a pipe, so hook profiles that block pipes no longer stop the sync`
- `- **watch-ci**: a failed run offers debugging from the collected logs instead of naming a skill this plugin does not ship`
- `- **sync-plan-issue**: the issue body goes to a temp file of its own, not to a fixed path in /tmp, so two sessions cannot post each other's text`

Added:

- `- **watch-ci**: PR checks summary lists the open PR's failing and pending checks from every provider`
- `- **catchup**: load-memories.sh accepts a project path as its first argument`
## Data flow

- load-memories: `$1` or `pwd` -> `tr '/.' '-'` -> memory dir -> headers and file bodies on stdout.
- watch-ci: watcher `RESULT:` -> report -> `gh pr view` (PR number) -> `gh pr checks` JSON -> filtered lines.
- sync-plan-issue: `mktemp` path -> issue body dump or new summary -> `gh issue edit|create --body-file`.

## Reuse inventory

- `skills/watch-ci/scripts/watch-run.sh` - already watches the Actions run; the PR checks step is one-shot prose after it. No existing `gh pr checks` use (`rg -n "gh pr checks" skills` returned nothing; the same run matched other patterns).
- `tests/helpers/common` (loaded by `tests/load-memories.bats`) - provides `TEST_TEMP_DIR`; the new case uses it.
- Default-branch helper: PRD 00002's resolver answers for `origin`, not for an arbitrary upstream remote, so it is not used.
- Temp file: `mktemp`, the system tool; no repo helper found (`rg -n mktemp skills`).

## Alternatives considered

1. **Smallest diff (chosen for every item)**: inline prose and a one-line script change.
2. PR checks inside `watch-run.sh`: testable with the gh stub, but the PRD names a skill step, and the script's last line is a `RESULT:` contract that extra output would disturb. Larger, buys tests only.
3. Default branch via `git remote show` alone, no pipe: one command less, but needs the agent to parse free text in the normal case; `gh` gives the bare name.

## Risks & edge cases

- A relative or trailing-slash argument to load-memories encodes to a directory that does not exist and prints nothing. No caller passes one today.
- `>` onto the file `mktemp` created fails under `noclobber`; tool shells do not set it.
- `gh pr checks` exit 8 must not be read as failure. On a PR with no checks at all gh exits non-zero, and the step prints the unavailable line.
- Likely next changes: PRD 00005 rework of watch-ci (targets are found by text, not line), PRD 00015 on `github-state.sh` (no overlap), more load-memories arguments (positional `$1` is now taken).

## Test strategy outline

- `tests/lib/bats-core/bin/bats tests/load-memories.bats` (new case fails against the old script), then the whole `tests/` suite.
- `shellcheck -S warning skills/catchup/scripts/load-memories.sh`.
- The PRD's `rg` acceptance lines for the prose edits, which have no script surface; the completion note says so.

## Review log

- non-blocker: an upstream not on GitHub may not make `gh repo view` fail (a same-named GitHub repo answers); for a non-github.com remote host go straight to `git remote show <remote>`.
- non-blocker: the `git remote -v` mention would fail PRD 00024's acceptance (it requires that string gone, because remote URLs can hold tokens); word it as "the remote URL already seen in Step 1".
- non-blocker: backlog PRDs 00014, 00017 and 00024 also edit these files; do not repeat the `tr` expression in new comments or test helpers.
- non-blocker: a PR with no checks prints the unavailable line (accepted, PRD exit rule).
- non-blocker: a failed `gh pr view` is silent (PRD-mandated).
- question: exit 1 of `gh pr checks` with failed checks - resolved by observation: with `--json`, gh 2.108.0 exits 0 even when checks fail or are pending; keep `--json`.
dispatch 1 (claude): cardinal-sin 0, blocker 0, non-blocker 5, question 1
dispatch 2: codex unavailable, Claude fallback
- non-blocker: in watch-ci, make the `failure` debugging offer after the PR checks lines, so the question does not end the turn first.
- non-blocker: a PR with no checks prints the unavailable line (repeat of dispatch 1).
- non-blocker: sync-plan-issue should Read `<body-file>` after the dump (update path) and before writing the plan (create path), and name `<body-file>` as the file written on the create path, without repeating the `--body-file <body-file>` literal.
- non-blocker: update the `tests/load-memories.bats` header comment (script encodes its first argument, default pwd; do not copy the expression).
- non-blocker: the `tests/README.md` row uses plain backticks, not the escaped ones shown inline above.
- non-blocker: the `**readme**` CHANGELOG line is beyond the PRD (docs change, exempt); leave it out.
- question: detached HEAD or failed `gh pr view` skips PR checks silently (PRD-mandated, accepted).
dispatch 2 (claude-fallback): cardinal-sin 0, blocker 0, non-blocker 6, question 1
