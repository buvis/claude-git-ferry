# agoge strategy profile: claude-git-ferry

Recon by olivia on 2026-12-25 at `bbb8263aff45d88e83aa8e11bed92f9d0f0d7409`. Each claim
below comes from a command that ran or a file that was read during this recon, or names the
report or stub it comes from. Leads that were not verified are marked "lead".

Conventions for every command below:

- `T=/Users/bob/git/src/github.com/buvis/claude-git-ferry` is the target. It is read-only,
  git included.

- `<SCRATCH>` is the path your own `mktemp -d "${TMPDIR:-/tmp}/agoge-<lane>.XXXXXX"` printed.
  Open every writing Bash call with:

  ```bash
  set -eu
  SCRATCH=<SCRATCH>
  export GIT_CEILING_DIRECTORIES="$SCRATCH"
  T=/Users/bob/git/src/github.com/buvis/claude-git-ferry
  ```

- Scratch commits use a one-shot identity, never an export:
  `env GIT_AUTHOR_NAME=agoge-<lane> GIT_AUTHOR_EMAIL=agoge-<lane>@example.invalid GIT_COMMITTER_NAME=agoge-<lane> GIT_COMMITTER_EMAIL=agoge-<lane>@example.invalid git --git-dir="$SCRATCH/<repo>/.git" --work-tree="$SCRATCH/<repo>" <cmd>`

- Scratch clone, with the test framework copied in (a clone has an empty submodule; the
  copy leaves `git status` clean):

  ```bash
  git clone -q "$T" "$SCRATCH/ferry"
  mkdir -p "$SCRATCH/ferry/tests/lib/bats-core" "$SCRATCH/tmp" "$SCRATCH/home"
  cp -R "$T/tests/lib/bats-core/." "$SCRATCH/ferry/tests/lib/bats-core/"
  rm -f "$SCRATCH/ferry/tests/lib/bats-core/.git"
  ```

- Scratch gh stub (the stub finds fixtures at `../../fixtures` from its own dir):

  ```bash
  mkdir -p "$SCRATCH/t/helpers" "$SCRATCH/bin"
  cp -R "$T/tests/helpers/stubs" "$SCRATCH/t/helpers/"
  cp -R "$T/tests/fixtures" "$SCRATCH/t/"
  # then: PATH="$SCRATCH/t/helpers/stubs:$PATH" <script>
  ```

- Write-scope and command hooks are live in this environment. Use literal paths under your
  scratch root for redirects. Recon had refused: `cat` and `grep` on files, `$(( ))`, a
  redirect to a path built from a function argument, and one inline `env ... bash <script>`
  call. If a probe is refused, report it; do not route around the refusal.

## 1. Surfaces

### What the product is

Claude Code plugin `git-ferry`, version 0.5.2 in the manifests, with a non-empty
`[Unreleased]` section. HEAD is 322 commits ahead of `origin/master` (`b319ff3`): **the new
code is unpushed, CI has never run it, and no user has it.** Seven skills (`catchup`,
`catchup-upstream`, `prune-worktrees` (new), `resolve-git-conflicts`, `review-deps-prs`,
`sync-plan-issue`, `watch-ci`), bash helpers under `skills/*/scripts/` and `lib/`, four
`dev/bin/` tools. No hooks, server, UI or database.

Since the last profile: `list-task-sessions.sh` and `dump-tasks.sh` are deleted. New scripts
are `related-context.sh`, `watch-run.sh`, `list-worktree-states.sh`,
`resolve-upstream-remote.sh`, `lib/resolve-base.sh`, `dev/bin/lint-plugin` and
`dev/bin/print-release-notes`. PRD state: `backlog/` and `wip/` are empty; `hold/` holds
both unstarted PRDs and implemented-but-parked ones, so the folder does not tell you what
shipped.

### Runnable surfaces

Script paths are run from a scratch clone, never from `$T`.

| # | Surface | Exact command | State established in recon |
|---|---|---|---|
| 1 | Bats suite | `cd "$SCRATCH/ferry" && TMPDIR="$SCRATCH/tmp" tests/lib/bats-core/bin/bats tests/` | 277/277 ok, 0 skipped, exit 0, 220 s. Use a long timeout. |
| 2 | Plugin lint | `dev/bin/lint-plugin` (cwd = clone) | `LINT: ok`, exit 0. |
| 3 | shellcheck | `shellcheck -S warning skills/*/scripts/*.sh lib/*.sh dev/bin/release dev/bin/release-checks dev/bin/print-release-notes dev/bin/lint-plugin tests/helpers/common.bash tests/helpers/worktree-fixtures.bash tests/helpers/stubs/gh tests/helpers/stubs/engram` and `shellcheck --shell=bash -S warning tests/*.bats` | shellcheck 0.12.0. First command **exit 1**: SC2337 twice, `dev/bin/lint-plugin` lines 178 and 181. No other warnings. Second command exit 0. |
| 4 | Release gate | `TMPDIR="$SCRATCH/tmp" dev/bin/release-checks` | **Exit 1 on this machine**: bats passes, then row 3's SC2337 stops it. A release cannot pass this gate here as the tree stands. |
| 5 | Release notes | `dev/bin/print-release-notes 0.5.2` | Exit 0, 3 lines. |
| 6 | `catchup/scripts/branch-diff.sh` | `bash skills/catchup/scripts/branch-diff.sh` on a feature branch | Exit 0, base `origin/master`. Runs `git fetch` in the cwd repo. |
| 7 | `catchup/scripts/github-state.sh` | `PATH="$SCRATCH/t/helpers/stubs:$PATH" bash skills/catchup/scripts/github-state.sh` | Exit 0, 86 lines. Runs `git fetch --prune origin` in the cwd repo. |
| 8 | `catchup/scripts/load-memories.sh` | `HOME="$SCRATCH/home" bash skills/catchup/scripts/load-memories.sh <project path>` | Empty HOME: exit 0, no output. |
| 9 | `catchup/scripts/related-context.sh` | `bash skills/catchup/scripts/related-context.sh --base master`, engram stub or no engram on PATH | Exit 0, `engram unavailable` line. **With the real engram it runs `engram index` on the user's store.** |
| 10 | `review-deps-prs/scripts/list-dep-prs.sh` | `PATH="$SCRATCH/t/helpers/stubs:$PATH" bash skills/review-deps-prs/scripts/list-dep-prs.sh` | Stub: exit 0, classes `bot` and `manual` printed. Live it uses `gh search prs` in owner chunks. |
| 11 | `watch-ci/scripts/watch-run.sh` | `HOME="$SCRATCH/home" PATH="$SCRATCH/t/helpers/stubs:$PATH" TEST_TEMP_DIR="$SCRATCH/tmp" GH_STUB_RUN_SEQUENCE=completed:success WATCH_CI_POLL_SECONDS=0 WATCH_CI_RETRY_SECONDS=0 NTFY_URL= bash skills/watch-ci/scripts/watch-run.sh` | Ran without `GH_STUB_RUN_SEQUENCE`: `RESULT: no_runs`, exit 1 (fixture `runs.json` is empty). The sequence form above was not run: warden refused it. **The scratch HOME is mandatory**: the script runs `$HOME/.claude/hooks/notify.py`. |
| 12 | `prune-worktrees/scripts/list-worktree-states.sh` (`--orphans`) | `bash skills/prune-worktrees/scripts/list-worktree-states.sh` | Exit 0, one `main` row. |
| 13 | `catchup-upstream/scripts/resolve-upstream-remote.sh` | `bash skills/catchup-upstream/scripts/resolve-upstream-remote.sh [owner/repo]` | No argument, origin only: exit 3 with the remote list. With an argument it runs `git remote add` in the cwd repo. |
| 14 | Release pipeline | `dev/bin/release [patch\|minor\|major\|publish <v>]`, only in wendy's sandbox | Not run this recon (read). `../claude-plugins/scripts/release-plugin` now requires `gh`, commits, tags, pushes, bumps the central marketplace and **publishes a GitHub Release**. No dry run. |
| 15 | Skills through headless Claude Code | `claude -p "<prompt>" --plugin-dir "$SCRATCH/ferry" ...` cwd = scratch repo | claude 2.1.357. `--plugin-dir` loads the scratch copy as `git-ferry@inline` with all seven skills, in place of the installed one. **The model call failed**: `Failed to refresh OAuth token: can't save to the Keychain`, exit 1. So headless journeys do **not** work from this session now. The installed 0.5.2 is the old tagged code: never test it. |
| 16 | GitHub (external) | `gh` 2.108.0 | Read-only calls work (`gh run list`, `gh release list` returns `[]` with 10 tags). Writes not tested, off-limits. |
| 17 | Central marketplace sibling | `/Users/bob/git/src/github.com/buvis/claude-plugins` | Present, `git status --short` empty, `git-ferry` entry 0.5.2. |
| 18 | Other externals | - | `engram` on PATH (writes the user's store). `~/.claude/hooks/notify.py` exists (real notification). `~/.claude/tasks` absent. |
| 19 | Browser | none | `git ls-files` shows no HTML, JS app, CSS, `package.json` or server command. Playwright browser binaries exist, with nothing to load. |
| 20 | Database | none | State is git, gh output and files under `~/.claude/`. |

### Alarms (read before running anything)

- **github-state.sh, branch-diff.sh and resolve-upstream-remote.sh change the cwd repo**
  (fetch, remote add). Run them only in a scratch clone.
- **watch-run.sh and watch-ci fire a real notification** through `notify.py`. Scripts get a
  scratch `HOME`. Never run watch-ci headless (the CLI needs the real HOME).
- **`dev/bin/release` in a sandbox still calls `gh release create`.** Stub gh first on PATH,
  and `GH_REPO` unset. A real gh with `GH_REPO` set would publish to GitHub.
- **Write-side skills touch real systems** (dep PR merge and approve, issue create and edit,
  push, worktree and branch removal). Stub gh and scratch bares only.
- **catchup writes the user's engram store** (`harvest`, `index`). Stub `engram` first.
- Set `HOME` only for helper scripts, never for the `claude` CLI.

### Known defects (confirm them, do not report them as new)

Open, from parked triage stubs in `prds/hold/`. These are review findings on the new code,
so a reproduction is a confirmation with evidence, which is useful:

- 00025 (bare commit label `R3 e1d4b3c`, explained by 00028): resolver returns the short
  `origin/<base>`, so a tag of that name wins.
- 00026, 00027: resolver tests are tautological; fixtures use `git -C` on a bare repo.
- 00028: see 00025.
- 00029, 00031, 00032: print-release-notes tests and `tests/README.md` rows are weak or
  stale; `mapfile` in `tests/print-release-notes.bats` needs bash 4 (read: still there).
- 00033, 00035: watch-run drops a `completed` status that arrives with a rate-limit
  message; the sleep can overshoot the timeout (read: still so).
- 00034, 00036: watch-run prints `RESULT: skipped|timed_out|unknown`, which the SKILL.md
  table does not define (read: still so).
- 00037, 00038: lint-plugin script-reference regex accepts `..`.
- 00039 to 00042: prune-worktrees. Pre-removal recheck does not confirm the branch at the
  path, uses an unqualified `<base>` (read), and a failed `--orphans` enumeration exits 0.
- 00043, 00044: review-deps-prs truncation warning reads "0 scopes unavailable" (read).
- 00048 (bare label), 00049: catchup-upstream default-branch fallback `git remote show`
  still prints a token in a remote URL. 00050: a remote name with a leading hyphen reaches
  later git commands. PRD 00024 is parked with these.
- 00030 is **stale**: print-release-notes now extracts 0.5.2 (row 5).

Open, from agoge reports (`audit-results/agoge-2026-12-11.md`, `agoge-2026-12-13.md`):

- 12-11 findings deferred: 17 and 22 (date handling in the branch loop; read: still there),
  19 (serial `gh pr view`; read: still there), 24 and 26 (old CHANGELOG wording).
- PRD 00003 (`prds/hold/`) was never implemented: github-state.sh swallows gh errors
  (`2>/dev/null || true`, `echo "(none)"`). 12-11 finding 15 (network outage reported as
  "gh not authenticated") was folded into it and is still in the code.

Decided and implemented since those reports. Re-report only as a **regression or incomplete
fix**: 12-11 findings 1 (PRD 00014), 2-4, 9, 10, 16 (00015), 5, 23 (00016), 6 (00017),
7 (00018), 8 (00019), 11, 25 (00005), 13, 18, 20 (00008), 14 (00002), 21, 27 (00011).
12-13 findings 1 (00022), 2, 4 (00023), 3 (00005), 5, 6 (00024, partly: 00049, 00050),
7 (00011), 8 (00013).

Two follow-ups from 12-11 are still open in `plans/next-master.md`: run headless "sync
upstream" twice (PRD 00014), and one headless catchup over the diff line limit (00018).

New in this recon, not yet filed: rows 3 and 4 (release gate red under shellcheck 0.12.0).
Lead: CI's lint list omits `lib/*.sh` and `prune-worktrees/scripts`, and release-checks
also omits `watch-ci/scripts`.

## 2. Per-specialist strategy

olivia (recon) always runs. This profile is her output.

| Specialist | Verdict | Scope |
|---|---|---|
| walter | armed | Script journeys over repo states, prune-worktrees and upstream resolver end to end. Headless journeys only if the auth probe passes. |
| heidi | armed | gh contract and stub fidelity (`search prs`, job logs), git portability, Claude Code on-disk layout, engram output contract. No database. |
| judy | unarmed | No browser surface (row 19). |
| wendy | armed | Unreleased CHANGELOG against code, docs truth, release pipeline in a sandbox, upgrade path. |
| peggy | armed (narrow) | gh call counts, branch-diff cap, worktree classification scaling, suite wall time. |
| trudy | armed | Fencing of remote text, redaction and argument checks, dep-PR merge gate, watch-run notification, worktree removal safety. |

### walter (journeys): armed

1. **Script journeys (no model).** In scratch repos walk: master default, main default, no
   remote, detached HEAD, on the default branch, no commits, non-git dir, branch names with
   `/` and `.`, and a tag named `origin/master`. Run rows 6 to 9 in each, then catchup Phase 2
   `git diff $(git merge-base "$BASE" HEAD)..HEAD --name-only` with the printed base.
2. **prune-worktrees journey.** Build worktrees in scratch for each state (main, detached,
   dirty, merged, conflict, stale, merge-ready, prunable, locked), run row 12 both ways,
   then follow SKILL.md step 4 by hand on the `gc_safe=yes` rows. Check that nothing with
   unmerged or uncommitted work can be removed. Real git in scratch is `verified`.
3. **catchup-upstream resolver.** Bare `upstream` and `origin` in scratch; run row 13 with
   each argument form and exit code.
4. **Headless journeys (conditional).** First probe once:
   `claude -p "Reply OK" --model haiku --max-turns 1 --no-session-persistence --plugin-dir "$SCRATCH/ferry"`
   from a scratch cwd. If it fails on auth, report the headless surface `unverified`, quote
   the error, and stop there. Do not read credential files or renew logins. If it works:
   `PATH="$SCRATCH/bin:$SCRATCH/t/helpers/stubs:$PATH" claude -p "<trigger>" --plugin-dir "$SCRATCH/ferry" --allowedTools "Bash Read Write Edit" --max-budget-usd <cap> --output-format stream-json --verbose`
   with a logging `engram` stub in `$SCRATCH/bin`. Confirm from the tool calls that the
   scratch copy's scripts ran. In order of value:
   - "sync upstream" twice, scratch fork with one conflicting upstream commit. Pass: table
     printed, turn ends, no cherry-pick, merge or push (PRD 00014 Test Strategy).
   - catchup on a branch with more than 4000 changed lines. Pass: no full `git diff` rerun,
     selected files only.
   - catchup on a small feature branch: capsule written, "Related context" present.
   - resolve-git-conflicts on a seeded rebase conflict.
   The child loads the operator's global instructions (autonomy policy). Name that
   confounder on any stop-and-ask result.
5. **Never:** watch-ci headless, any real merge, approve, issue write or push.

### heidi (integration and db): armed

No database exists, so no db tactics.

1. **gh contract, live and read-only**, against `--repo buvis/claude-git-ferry` (and
   `--owner buvis` for search). Compare real JSON with each jq filter and stub fixture:
   `gh search prs --owner buvis --author app/renovate --state open --archived=false --limit 200 --json number,title,author,labels,createdAt,url,repository`,
   the title-keyword form with `--match title -- 'chore(deps)' OR ...` (boolean limit, chunk
   sizes 2 and 6, author login forms), `gh run list --commit <sha>`,
   `gh run view <id> --json jobs` and `gh run view --job <id> --log-failed`,
   `gh pr view` / `gh pr checks` as SKILL.md files call them. Run `list-dep-prs.sh` live
   from a scratch cwd (read-only; mind the search rate limit).
2. **Stub fidelity.** `tests/helpers/stubs/gh` still ignores `--state`, `--label`, `--limit`
   and `--repo`. Check whether the flag-logging assertions (`GH_STUB_LOG`) close that: mutate
   one flag at a time in a scratch clone and run the matching bats file.
3. **watch-run.sh failure modes** with the stub knobs listed at the top of the stub: gh
   transport failure, rate limit, no runs, run not yet registered, several workflows for
   one commit (it takes `.[0]` of `gh run list --commit`: check what that hides).
4. **Portability.** macOS `/bin/bash` 3.2 against every script (arrays, `set -u` with empty
   arrays); BSD and GNU `date`, `sed`, `awk`.
5. **On-disk and engram contract, read-only.** `load-memories.sh` project-dir encoding
   against real `ls ~/.claude/projects` names. `related-context.sh` parses tab-separated
   `engram query` rows: compare with `engram query --help`, and do not run index or harvest.

### judy (UX through a browser): unarmed

No browser surface: `git ls-files` shows no HTML, CSS, JS app, `package.json` or server
command. The output of this product goes to a model and a terminal. Playwright browser
binaries in `~/Library/Caches/ms-playwright` have nothing to load.

### wendy (release and changelog truth): armed

1. **`[Unreleased]` claims against code.** It is large. Check each bullet against the script
   or SKILL.md. Look for claims about PRDs parked at the review cap (rows of "Known
   defects"), for example "upstream remote selection no longer prints a token" (00049 says
   the fallback still does) and "shows error lines per failed job". Check for user-visible
   changes with no entry (for example the deleted task scripts and the release-notes tool),
   and `### Fixed` items that describe defects never released.
2. **Docs truth.** README skill and trigger table (seven skills) against each SKILL.md;
   README platform and release text against the shim and `release-plugin`;
   `tests/README.md` tables against the 277 tests.
3. **Release gate** (row 4): reproduce in a scratch clone. Check which shellcheck version
   CI gets on each OS; that is a lead unless you can show it.
4. **Release pipeline sandbox.** Siblings under `$SCRATCH/rel/`: bare-clone `$T` and
   `/Users/bob/git/src/github.com/buvis/claude-plugins`, clone each back as
   `rel/claude-git-ferry` and `rel/claude-plugins`, copy bats-core in as in Conventions.
   Add to the **scratch** gh stub: `release view` exits 1, `release create` appends argv to
   `$SCRATCH/gh-writes.log` and exits 0. Then, with `GH_REPO` unset and the stub first on
   PATH, run `dev/bin/release patch` with the lane identity in env. Expect a stop at
   release-checks. To test the later stages, neutralise `release-checks` in the scratch
   clone only, commit, push to the scratch bare, and say so in the finding. Check version
   in both manifests and the central entry, CHANGELOG stamp, tag, both pushes, and the
   notes passed to `release create`. Also the removed-skill gate. Never run it in `$T` or
   against the real sibling.
5. **Upgrade path.** Installed 0.5.2 to HEAD: deleted scripts, the new `lib/` directory that
   scripts source by relative path (check it survives a plugin-cache install layout), new
   `gh` and git version needs.

### peggy (performance): armed (narrow)

Time with `/usr/bin/time -p`. Do not install hyperfine.

1. **gh calls.** Count with `GH_STUB_LOG` for github-state.sh (1 and 20 PRs, finding 19 is
   known) and for list-dep-prs.sh with 1, 7 and 20 owners (formula from the chunk sizes).
   Live, read-only: time `list-dep-prs.sh`. The 12-11 baseline was 18.5 s.
2. **branch-diff.sh cap.** Scratch branches at 3999, 4001 and 200000 changed lines, plus a
   few very long lines (minified file: a line cap does not bound bytes), many small renames
   and a binary. Report output bytes.
3. **list-worktree-states.sh** with 10, 100 and 500 branches and worktrees.
4. **Suite:** 220 s for 277 tests (8 s for 38 before), and release-checks runs it all. Find
   the slow files (`bats --timing`); observation only, no budget is stated.

### trudy (runtime security): armed

Armed on surface alone. Use the scratch stub and poisoned scratch fixtures
(`GH_STUB_FIXTURES`, `GH_STUB_RUN_LOG`).

1. **Fence escape in github-state.sh.** Titles, bodies, review and comment text, logins, job
   and workflow names, branch names and CI logs that carry `>>>`, fake `=== ` headers, ANSI,
   C1 and bidi or zero-width characters, CR. Confirm every remote byte is inside a fence or
   a single cleaned line.
2. **Unfenced channels.** `watch-run.sh` `report_failure` prints job names and
   `--log-failed` output raw, with no fence (read). Also `gh issue view` / `gh pr view` in
   catchup Phase 2, the PR checks step, sync-plan-issue, and PR titles from
   list-dep-prs.sh.
3. **Argument and token handling** in resolve-upstream-remote.sh: URL forms that defeat
   `redact` or `slug_of`, hostile remote names, the prose guard. 00049 and 00050 are known.
4. **Notification.** Branch names with `$(...)` and backticks through `notify` in
   watch-run.sh with a recording fake `notify.py` under the scratch HOME and a local
   listener for `NTFY_URL`. Check credential leakage in the failure output.
5. **Dep-PR merge gate.** `class` by exact login, the CI-state table and the batch-merge
   prose in review-deps-prs SKILL.md: a manual PR or a red or empty check set that can
   still be merged.
6. **prune-worktrees removal.** Paths and branch names with spaces, newlines, tabs, leading
   hyphens or shell syntax pasted into `git worktree remove <path>` and
   `git branch -d <branch>`; the TSV parsing of them.
7. **related-context.sh.** Hostile PRD text and engram rows reaching the capsule.

Forbidden: any write to real GitHub, any push to a non-scratch remote, running the real
`notify.py`, reading credential files.

## 3. Mocking strategy

Anything probed against a mock reports `mocked`, never `verified`.

| External | Reachable | Policy | How |
|---|---|---|---|
| GitHub reads through gh | yes | Live allowed, read-only | `--repo` / `--owner`, or a scratch clone of `https://github.com/buvis/claude-git-ferry.git` (that one is the old pushed code, use it as gh context only). `verified`. |
| GitHub writes (issues, pr merge and review, release create, push) | off-limits | Mock only | Scratch copy of the gh stub; add cases that append argv to `$SCRATCH/gh-writes.log` and exit 0. `mocked`. |
| git remotes (origin, upstream, marketplace) | local | Scratch bares only | `git clone --bare`. Real git on scratch is `verified`. |
| `notify.py` (desktop or phone) | present | Off-limits | Scratch `HOME` with a fake that records argv. `mocked`. |
| ntfy server | not exercised | Mock | Local listener in scratch (`python3 -m http.server` answers POST with 501 for the error path). `mocked`. |
| engram | present, writes user store | Mock for index, harvest | Logging stub first on PATH (`tests/helpers/stubs/engram` is a starting point). `mocked`. |
| Claude Code on-disk state | present | Real reads allowed | Scenarios use `HOME="$SCRATCH/home"` for helper scripts. |
| Model (headless `claude -p`) | **no** (auth failed) | Not mockable | Probe once; else `unverified`. A lane reading prose and acting as the model is `mocked`. |

## 4. Authoring assignments

No specialist executes this. The master authors on a branch after the lanes report. A
specialist that proposes a test puts it in its finding's `fix` field only.

Runner: `tests/lib/bats-core/bin/bats tests/` from the repo root, plus
`shellcheck --shell=bash -S warning tests/*.bats`. Fixtures go under `tests/fixtures/`, gh
behaviour through knobs in `tests/helpers/stubs/gh`, and every new branch updates the
tables in `tests/README.md`.

- `skills/watch-ci/scripts/watch-run.sh`: status with a rate-limit message, timeout budget,
  unknown conclusion, if confirmed and fixed; the untested failing ntfy `curl` (branch 18).
- `skills/prune-worktrees/scripts/list-worktree-states.sh`: failed `--orphans` enumeration
  and hostile path or ref names.
- `skills/catchup-upstream/scripts/resolve-upstream-remote.sh`: leading-hyphen existing
  remote and any redaction bypass.
- `lib/resolve-base.sh`: a tier-1 test whose value no other tier can produce, and the
  tag-named-`origin/<base>` case.
- `dev/bin/release-checks`: branches 7 to 12 are uncovered.
- Tests of unfixed behaviour ship with the fix, not before it.
- SKILL.md prose has no behaviour runner; `dev/bin/lint-plugin` checks packaging only.

## 5. Pins and vetoes

<!-- Human-owned. Machines copy this section through byte-identically and never edit it. -->

Authorization: this project is the operator's own or explicitly authorized.

## 6. Freshness stamp

- Recon date: 2026-12-25
- Target HEAD: bbb8263aff45d88e83aa8e11bed92f9d0f0d7409
