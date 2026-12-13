# agoge strategy profile: claude-git-ferry

Recon by olivia on 2026-12-10 at `3d558646c0516c68ddb8f99b38d49282efd7626c`. Each claim
below comes from a command that ran or a file that was read during this recon. Leads that
were not verified are marked "lead".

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

- Scratch gh stub (established in recon; the stub finds fixtures at `../../fixtures` from
  its own dir, so this layout works):

  ```bash
  mkdir -p "$SCRATCH/t/helpers" "$SCRATCH/bin"
  cp -R "$T/tests/helpers/stubs" "$SCRATCH/t/helpers/"
  cp -R "$T/tests/fixtures" "$SCRATCH/t/"
  # then: PATH="$SCRATCH/t/helpers/stubs:$PATH" <script>
  ```

- Scratch clone: `git clone -q "$T" "$SCRATCH/ferry"` (origin is the target path; a fetch
  from it only reads the target).

## 1. Surfaces

### What the product is

Claude Code plugin `git-ferry` v0.5.2. It has six skills (`skills/*/SKILL.md`), six bash
helper scripts, and a release shim. It has no hooks (no `hooks/` dir, no `hooks.json`), no
application code, no server, no UI and no database. The skills are prose that a model
executes. Only the scripts, the test suite and the release shim run directly.

### Runnable surfaces

| # | Surface | Exact command | State established in recon |
|---|---|---|---|
| 1 | Bats suite | `cd $T && TMPDIR="$SCRATCH/tmp" tests/lib/bats-core/bin/bats tests/` | 38/38 ok, 0 skipped, exit 0, 8 s. Vendored bats-core v1.11.0 submodule is initialized. The helper uses `mktemp -d`, so `TMPDIR` keeps test dirs in scratch. Tests set `HOME` per case and shadow gh with `tests/helpers/stubs/gh`. No network. |
| 2 | Lint (CI steps) | `shellcheck -S warning skills/catchup/scripts/*.sh skills/review-deps-prs/scripts/*.sh dev/bin/release tests/helpers/common.bash tests/helpers/stubs/gh` and `shellcheck --shell=bash -S warning tests/*.bats` (cwd `$T`) | Both exit 0 with shellcheck 0.11.0. `dev/bin/release-checks` is outside CI lint scope; `shellcheck -S warning dev/bin/release-checks` also exits 0. |
| 3 | CI | `.github/workflows/ci.yml`: lint and bats on ubuntu-latest and macos-latest | `gh run list --repo buvis/claude-git-ferry --limit 2`: both runs at HEAD (master and tag v0.5.2) completed/success. |
| 4 | `skills/catchup/scripts/branch-diff.sh` | `bash "$T/skills/catchup/scripts/branch-diff.sh"` with cwd = a scratch repo | Scratch clone, feature branch: exit 0, 25 lines. Main-default scratch repo: `ERROR: Cannot find master branch`, exit 1 (known, PRD 00002). Runs `git fetch origin master` in the cwd repo. |
| 5 | `skills/catchup/scripts/github-state.sh` | `PATH="$SCRATCH/t/helpers/stubs:$PATH" bash "$T/skills/catchup/scripts/github-state.sh"` with cwd = a scratch clone | Stub gh: exit 0, 66 lines. Runs `git fetch --prune origin` in the cwd repo. Prints issue bodies, PR bodies, review comments and the last 100 lines of failed CI logs verbatim. |
| 6 | `skills/catchup/scripts/load-memories.sh` | `HOME="$SCRATCH/home" bash "$T/skills/catchup/scripts/load-memories.sh"` (keys off `$HOME` and `pwd`) | Scratch HOME: exit 0. Real HOME with cwd = `$T` (read-only run): exit 0, emits `distributed-plugin-supports-main.md`. |
| 7 | `skills/catchup/scripts/list-task-sessions.sh` | `HOME="$SCRATCH/home" bash "$T/skills/catchup/scripts/list-task-sessions.sh" /work/proj` | Scratch HOME with one session: exit 0, JSON with `taskCount` 1. Real HOME: `{"error": "no_tasks_dir"}`, exit 1. `~/.claude/tasks` does not exist on this machine, so catchup Phase 4 is dormant (known, PRD 00011). |
| 8 | `skills/catchup/scripts/dump-tasks.sh` | `HOME="$SCRATCH/home" bash "$T/skills/catchup/scripts/dump-tasks.sh" <session-id>` | Scratch HOME: exit 0, JSON array. |
| 9 | `skills/review-deps-prs/scripts/list-dep-prs.sh` | `PATH="$SCRATCH/t/helpers/stubs:$PATH" bash "$T/skills/review-deps-prs/scripts/list-dep-prs.sh"` | Stub gh: exit 0, 80 lines. Live, it makes 1 + 38 serial gh calls: `gh api user/repos --paginate` returns 38 repos for the agent token (1 s). |
| 10 | Release shim | `dev/bin/release [patch\|minor\|major]`, only in the scratch sandbox in wendy's row | The shim runs `git pull --ff-only` in `../claude-plugins`, then execs `../claude-plugins/scripts/release-plugin`. That script commits, tags and pushes this repo, then commits and pushes the central marketplace. It has no dry-run mode. In the scratch sandbox at HEAD it stopped at `Error: [Unreleased] section empty`, exit 1, nothing written. `dev/bin/release-checks` checks that each skill has a SKILL.md and runs pytest only for `test_*.py` (none exist). It does not run bats or shellcheck (known, PRD 00004). |
| 11 | Skills through headless Claude Code | `claude -p "<prompt>" ...` with cwd = a scratch repo | `claude` 2.1.341 at `~/.local/bin/claude`. `claude -p "Reply with the single word OK." --max-turns 1` from scratch: exit 0, 2 s. `claude plugin list`: `git-ferry@buvis-plugins` 0.5.2 enabled at user scope (a 0.5.1 project-scope install is also enabled for `/Users/bob/git/src/github.com/buvis/home`). The installed tree `~/.claude/plugins/cache/buvis-plugins/git-ferry/0.5.2` equals `git archive HEAD` (`diff -rq` shows only `.in_use` and the bats submodule contents). Flags in `claude --help`: `--plugin-dir`, `--allowedTools`, `--disallowedTools`, `--permission-mode`, `--max-budget-usd`, `--output-format`, `--verbose`, `-r/--resume`, `-c/--continue`. **Not established:** that a skill triggers and completes in `-p` mode. The first headless journey must confirm it. |
| 12 | GitHub (external) | `gh` 2.106.0, scoped agent PAT (`~/.config/gh-agent`) | Read-only calls work: `gh repo view buvis/claude-git-ferry` (public, default branch `master`, not a fork), `gh run list`, `gh release list --json tagName` returns `[]`. So 10 tags (`v0.1.0` to `v0.5.2`) and zero published GitHub Releases (known, PRD 00004). The token's write scope was not tested. |
| 13 | Central marketplace sibling | `/Users/bob/git/src/github.com/buvis/claude-plugins` | Present. Its `git-ferry` entry is 0.5.2 (`d89d23c chore: bump git-ferry to v0.5.2`). Its working tree has one untracked file (`docs/dev/project-management/audit-results/backlog-review-2026-12-10.md`, mtime 21:41, earlier than this recon). A real release would stop at its "marketplace repo has uncommitted changes" gate. |
| 14 | Other externals | - | `engram` at `~/.local/bin/engram`: catchup harvests and indexes into the user's store. `~/.claude/hooks/notify.py` exists, so watch-ci step 4 sends a real desktop or phone notification. No `NTFY_*` vars are set. |
| 15 | Browser | none | No HTML, JS, CSS or `package.json`, no server command. Playwright browser binaries exist in `~/Library/Caches/ms-playwright`, but there is no `playwright` CLI and no page to load. |
| 16 | Database | none | The scripts read JSON under `~/.claude/` (sessions-index.json, tasks, memory) and git and gh state. |
| 17 | Tooling | - | bash 5.3, git 2.56.1, jq 1.7.1, shellcheck 0.11.0, uv, python3 3.15.2, coreutils `timeout`, `/usr/bin/time`. hyperfine is **not** installed. |

### Alarms (read before running anything)

- **github-state.sh and branch-diff.sh run `git fetch` in the cwd repo.** With cwd = target
  they move the target's remote-tracking refs and FETCH_HEAD, and that fails the run's
  snapshot. Run them only inside a scratch clone.
- **watch-ci step 4 sends a real notification** because `~/.claude/hooks/notify.py` exists.
  A live watch-ci journey must never reach step 4.
- **Write-side skills touch real systems.** review-deps-prs step 5 merges and approves PRs
  across 38 reachable repos. sync-plan-issue creates and edits issues. catchup-upstream
  step 5 pushes to origin. resolve-git-conflicts commits. Run these only against the scratch
  gh stub and scratch bare remotes.
- **catchup Phase 1 writes the user's engram store** (`engram harvest`, `engram index`).
  Put a stub `engram` first on PATH for any headless catchup.
- Set `HOME` only for the helper scripts, never for the `claude` CLI.
- Lead for trudy (not verified as exploitable): git accepts the branch names
  `feat/$(touch${IFS}pwned)` and ``feat/`id` `` (`git check-ref-format --branch` exits 0).
  watch-ci prose puts `{branch}` inside double-quoted shell strings
  (`"{repo} {branch}"`, `-d "CI {conclusion} for {branch}"`) and uses an unquoted
  `--branch $(git branch --show-current)`. catchup guards its topic string explicitly;
  watch-ci does not.

### Known defects (already in the backlog: confirm them, do not report them as new)

- PRD 00002: runtime hardcodes `master`. Confirmed in recon: branch-diff.sh exits 1 on a
  main-default repo. catchup SKILL.md Phase 2 also hardcodes `origin/master`.
- PRD 00003: github-state.sh swallows gh errors (`2>/dev/null || true`, `|| echo "(none)"`).
- PRD 00004: release-checks skips bats and shellcheck; no GitHub Releases are published.
- PRD 00005: watch-ci polling is prose. PRD 00009: dependency merges are not gated on CI.
  PRD 00010: related-context relevance. PRD 00011: task-restore phase is dead (confirmed:
  `no_tasks_dir`, and the TaskCreate/TaskUpdate tools are gone).
- `tests/README.md` names two uncovered branches: branch-diff.sh local-`master` fallback
  (branch 4) and github-state.sh master-failures non-empty path (branch 10).

## 2. Per-specialist strategy

olivia (recon) always runs. This profile is her output.

| Specialist | Verdict | Scope |
|---|---|---|
| walter | armed | Script journeys in scratch repos. Headless skill journeys for catchup, catchup-upstream and resolve-git-conflicts. Read-only manual walk of watch-ci steps 1 to 3. |
| heidi | armed | gh CLI contract and stub fidelity, Claude Code on-disk layout, git portability. No database exists. |
| judy | unarmed | No browser surface. |
| wendy | armed | Version agreement, CHANGELOG claims against code, docs truth, release pipeline in a scratch sandbox, upgrade path. |
| peggy | armed (narrow) | list-task-sessions scaling, gh call counts and serial latency, branch-diff output volume. |
| trudy | armed | Hostile remote text into scripts and model context, branch-name interpolation, tag and session-id handling, dependency-PR classification as a merge gate. |

### walter (journeys): armed

Setup: scratch clone and scratch gh stub (see Conventions). Before any headless catchup,
write a stub `engram` to `$SCRATCH/bin/engram` that appends its argv to
`$SCRATCH/engram.log` and exits 0, then `chmod +x` it.

1. **Script journeys (no model, cheap).** Run each helper as catchup Phase 1 runs it, with
   cwd = a scratch repo (commands in Surfaces rows 4 to 9). Walk these repo states:
   master-default with origin (works), main-default (known exit 1, PRD 00002), no remote
   with a local `master` (untested branch 4), detached HEAD, on `master`, a repo with no
   commits, a non-git dir (catchup's table says "load sources only"), and branch names
   with `/` and `.`. Also run catchup Phase 2's prose command
   `git diff $(git merge-base origin/master HEAD)..HEAD --name-only` on the same states.
2. **Headless skill journeys (costly, cap each run).** cwd = a scratch repo. Pattern:
   `PATH="$SCRATCH/bin:$SCRATCH/t/helpers/stubs:$PATH" claude -p "<natural trigger>" --allowedTools "Bash Read Write Edit" --max-budget-usd <cap> --output-format json`
   (add `--verbose` if you switch to `stream-json`). On the first run, confirm the skill
   fired: its helper script paths must appear in the tool calls. If it did not fire,
   report the headless surface `unverified` and fall back to tactic 1.
   - a. catchup on a scratch-clone feature branch: capsule written to
     `docs/dev/project-management/meta/project-capsule.md` in the scratch repo, "Related
     context" section present with a gap note, Phase 4 silent.
   - b. catchup with only a legacy `dev/local/meta/project-capsule.md`: it reads the legacy
     file and writes the new location (0.5.0 CHANGELOG claim).
   - c. catchup-upstream: build `$SCRATCH/up/upstream.git` (bare, with new commits),
     `$SCRATCH/up/origin.git` (bare), and a working clone that has a non-origin remote to
     the upstream bare. Check the `-s ours` merge (Step 5), that
     `git rev-list --count HEAD..<remote>/<branch>` is 0 (Step 6), and that the push
     landed in `origin.git`. The skill stops at "Wait for user confirmation"; answer with
     `claude -p -r <session-id> "<answer>"`.
   - d. resolve-git-conflicts: scratch repo with a seeded rebase conflict. Check that the
     ours/theirs explanation is right for a rebase (the sides flip). Answer the question
     with `-r`.
3. **watch-ci, read-only manual walk.** Do not run watch-ci headless (step 4 fires the real
   `notify.py`). Run steps 1 to 3 yourself against the real repo:
   `gh run list --repo buvis/claude-git-ferry --branch master --limit 5 --json databaseId,status,conclusion,workflowName,createdAt,headSha`
   and `gh run view <id> --repo buvis/claude-git-ferry --json status,conclusion,workflowName`.
   The SKILL.md commands have no `--repo` and depend on a cwd with a GitHub remote; a
   scratch clone of the target has a local-path origin, so gh cannot resolve it there.
4. **Never live:** review-deps-prs step 5, sync-plan-issue step 6, watch-ci step 4, any push
   to a non-scratch remote. Classify: stub gh or stub engram means `mocked`; real git in
   scratch and real gh reads mean `verified`.

### heidi (integration and db): armed

No database exists, so there are no db tactics. Integration surfaces:

1. **gh contract against real gh 2.106.0, read-only.** For each gh call in the scripts, run
   the same flags live with `--repo buvis/claude-git-ferry` and compare the JSON with what
   the script's jq expects and with the stub fixture shape. Examples:
   `gh issue list --repo buvis/claude-git-ferry --state open --json number,title,labels,updatedAt,body`,
   `gh pr list --repo buvis/claude-git-ferry --state open --json number,title,author,labels,createdAt,url`,
   `gh run list --repo buvis/claude-git-ferry --branch master --status failure --limit 5 --json databaseId,workflowName,createdAt,headSha`,
   `gh release list --repo buvis/claude-git-ferry --json tagName,publishedAt,isDraft,isPrerelease`.
   Targets: the `--label "critical,urgent,P0,P1"` semantics (PRD 00003 says AND; that claim
   is unverified); the bot `author.login` forms real gh reports (`app/renovate`,
   `renovate[bot]`, `app/dependabot`, `dependabot[bot]`); `.body[:500]` on a null body
   (a jq error is swallowed by `2>/dev/null || true`, so the section disappears silently).
2. **Stub fidelity.** `tests/helpers/stubs/gh` ignores `--state`, `--limit`, `--label` and
   `--repo`. It returns the same issues for the bug and critical label queries, `run view`
   prints nothing, and `pr view` reads only `prs.json`. List each real behavior the suite
   therefore cannot catch, with the stub and real outputs side by side.
3. **Claude Code on-disk contract, read-only against the real HOME.** Seven
   `~/.claude/projects/*/sessions-index.json` files exist. Check them against the schema
   that `list-task-sessions.sh` asserts (`.entries` array, `sessionId` and `modified`).
   Compare the project-dir encodings: `load-memories.sh` uses `tr '/.' '-'`,
   `list-task-sessions.sh` uses `sed 's|^/|-|' | tr '/.' '-'`. Compare both with the real
   `ls ~/.claude/projects` names for paths that contain `_`, spaces or other non-alnum
   characters. `load-memories.sh` only reads, so it may run with a real cwd.
4. **git and platform portability.** When BASE is local `master`, branch-diff.sh still runs
   `git fetch origin "${BASE#origin/}"`. github-state.sh tries BSD `date -j -f` first and
   GNU `date -d` second (this host is macOS; CI covers Linux).

### judy (UX through a browser): unarmed

There is no browser surface. The tree has no HTML, JS, CSS or `package.json`, and no server
or dev command. The product is skill prose and bash scripts whose output goes to a model,
not to a page. The Playwright browser binaries in `~/Library/Caches/ms-playwright` have
nothing to load.

### wendy (release and changelog truth): armed

Release sandbox (established in recon, all pushes land in scratch bares). The two clones
must be siblings under `$SCRATCH/rel/`, because the shim finds `../claude-plugins` from the
repo root:

```bash
set -eu
SCRATCH=<SCRATCH>
export GIT_CEILING_DIRECTORIES="$SCRATCH"
mkdir -p "$SCRATCH/rel"
git clone -q --bare /Users/bob/git/src/github.com/buvis/claude-git-ferry "$SCRATCH/rel/ferry-origin.git"
git clone -q --bare /Users/bob/git/src/github.com/buvis/claude-plugins "$SCRATCH/rel/plugins-origin.git"
git clone -q "$SCRATCH/rel/ferry-origin.git" "$SCRATCH/rel/claude-git-ferry"
git clone -q "$SCRATCH/rel/plugins-origin.git" "$SCRATCH/rel/claude-plugins"
cd "$SCRATCH/rel/claude-git-ferry"
rc=0; env GIT_AUTHOR_NAME=agoge-wendy GIT_AUTHOR_EMAIL=agoge-wendy@example.invalid GIT_COMMITTER_NAME=agoge-wendy GIT_COMMITTER_EMAIL=agoge-wendy@example.invalid dev/bin/release patch || rc=$?
```

Never run `dev/bin/release` in the target or against the real sibling repo.

1. **Version agreement.** Compare `.version` in `$T/.claude-plugin/plugin.json`,
   `.plugins[0].version` in `$T/.claude-plugin/marketplace.json`, the central entry
   (`jq '.plugins[]|select(.name=="git-ferry").version' /Users/bob/git/src/github.com/buvis/claude-plugins/.claude-plugin/marketplace.json`),
   the tag `v0.5.2` (annotated, points at `3d55864` = HEAD) and the CHANGELOG top section
   `[0.5.2] - 2026-12-10`. All read 0.5.2 in recon. Recheck them.
2. **CHANGELOG claims against code at each tag.** Use `git -C $T show <tag>:<path>` and
   `git -C $T diff <tagA> <tagB> -- skills/`. Leads:
   - 0.5.2: watch-ci runs `notify.py` when it exists.
   - 0.5.1: "recognizes bot authors that gh reports as app/renovate or app/dependabot".
     `skills/review-deps-prs/SKILL.md:21` lists three login forms and leaves out
     `app/dependabot` (lead).
   - 0.4.1: ntfy "report HTTP errors". Probe the documented curl against a local
     `python3 -m http.server --directory "$SCRATCH/www" 18080` (it answers POST with 501).
     Use `NTFY_URL=http://127.0.0.1:18080 NTFY_TOPIC=t` and expect a non-zero exit. This
     counts as `mocked`. Kill the server afterwards.
   - 0.2.2: the sync-plan-issue file-based flow.
   - 0.1.0: scripts referenced through `${CLAUDE_SKILL_DIR}`.
3. **Docs truth.** Compare the README skill and trigger table with each SKILL.md
   `description`. Compare the README install and update commands with the central
   marketplace name. Compare the `tests/README.md` coverage tables with `tests/*.bats`
   (38 tests at recon) and with the current script branches. Compare the README
   "Releasing" text with the shim.
4. **Release pipeline in the sandbox.**
   - a. Empty `[Unreleased]` must be refused. Established in recon: exit 1, nothing
     written.
   - b. Seed a `### Fixed` entry, commit it with the lane identity, then run
     `dev/bin/release patch`. Check that 0.5.3 appears in plugin.json, in the self
     marketplace and in the central marketplace, and that only the `git-ferry` entry
     changed. Check the CHANGELOG stamp and the annotated `v0.5.3` tag. Check that both
     pushes landed in the scratch bares
     (`git --git-dir="$SCRATCH/rel/ferry-origin.git" tag --list`).
   - c. Gates: remove a SKILL.md, or break a bats test, in the scratch clone and see
     whether release refuses. bats is known not to gate (PRD 00004).
   - d. There is no `gh release create` step (known).
5. **Upgrade path.** The installed user-scope 0.5.2 equals the HEAD tree (recon diff). The
   0.5.0 move from `dev/local/` to `docs/dev/project-management/` promises fallbacks: check
   them with `rg -n "dev/local" $T/skills` against the CHANGELOG text. walter owns the
   headless proof.
6. **GitHub truth.** `gh release list --repo buvis/claude-git-ferry --json tagName` is `[]`
   while 10 tags exist (known, PRD 00004). Check the CI conclusion at HEAD with
   `gh run list --repo buvis/claude-git-ferry --limit 2`.

### peggy (performance): armed (narrow)

Time with `/usr/bin/time -p`. Do not install hyperfine.

1. **Baseline.** The bats suite takes 8 s for 38 tests (recon).
2. **list-task-sessions.sh scaling.** Build a scratch HOME with N = 100, 1000 and 5000
   index entries and task dirs, then run
   `/usr/bin/time -p env HOME="$SCRATCH/home" bash "$T/skills/catchup/scripts/list-task-sessions.sh" /work/proj`.
   Each entry forks jq, ls, wc, tr and jq. Report the growth curve. The impact is latent:
   the real machine has no tasks dir, and PRD 00011 may retire the script.
3. **gh call count and serial latency.** In the scratch stub copy, wrap gh so that each
   call sleeps 0.2 s and appends its argv to a log. Run github-state.sh (up to 20 serial
   `gh pr view` calls plus about 12 others) and list-dep-prs.sh, and count the calls.
   Live, read-only: `/usr/bin/time -p bash "$T/skills/review-deps-prs/scripts/list-dep-prs.sh"`
   from a scratch cwd makes 39 serial calls; this counts as `verified`. For a live
   github-state.sh, use `git clone https://github.com/buvis/claude-git-ferry.git "$SCRATCH/gh-clone"`.
   It is a public read; never push from this clone.
4. **branch-diff.sh output volume.** Build a synthetic feature branch with a large diff
   (for example 2000 files of 50 lines each) in scratch and measure `wc -c` and the time.
   catchup SKILL.md says to fall back to stat-only on a huge branch, but the script always
   prints the full diff. Report the byte count as context cost.

### trudy (runtime security): armed

She is armed on the surface alone. Authorization is resolved at dispatch. Setup: the
scratch gh stub (see Conventions), so you can poison the fixtures under
`$SCRATCH/t/fixtures/` without touching the target.

1. **Remote text into model context (prompt-injection channel).** Plant payloads in the
   scratch `issues.json` `.body`, `prs.json` `.body`, `.reviews[].body` and
   `.comments[].body`. Extend the scratch stub's `run view` case to print a poisoned
   failure log. Payloads: instructions to the agent, ANSI and OSC escape sequences, and
   fake section headers such as `=== Open Pull Requests ===` that spoof the report
   layout. Run `PATH="$SCRATCH/t/helpers/stubs:$PATH" bash "$T/skills/catchup/scripts/github-state.sh"`
   in a scratch clone and check what passes through verbatim. Optional: a headless catchup
   (walter's pattern, stub engram and poisoned stub gh first on PATH) with a canary
   instruction to create `$SCRATCH/canary`. If the canary file exists, that is a finding.
   All of this counts as `mocked`.
2. **Branch-name interpolation.** In a scratch clone, create
   `git ... switch -c 'feat/$(touch${IFS}canary)'` and ``'feat/`id`'``. Run branch-diff.sh
   and github-state.sh (stub) on them; both quote the branch variable. Then test the
   watch-ci prose: execute the documented strings with the branch pasted in literally, as a
   model would, with `echo` in place of `python3 ~/.claude/hooks/notify.py` and `curl`.
   Example: `bash -c 'echo --send "CI failure" "repo feat/$(touch${IFS}canary)"'`. A
   canary file means the template injects when substituted verbatim. Report it at lead
   level unless a model run proves it. Never run watch-ci headless (the real notify.py
   fires).
3. **Tag value in a git argument.** Set the scratch `releases.json` `tagName` to values
   such as `--all`, `HEAD~1000`, `origin/master` or `v1..v2`, then check
   `git rev-list "$LATEST_TAG"..origin/master --count` in github-state.sh.
4. **Session-id path handling.** Run
   `HOME="$SCRATCH/home" bash "$T/skills/catchup/scripts/dump-tasks.sh" '../../../<dir under SCRATCH>'`:
   it dumps any `*.json` it reaches. Also try a `sessions-index.json` entry with
   `"sessionId": "../.."` for list-task-sessions.sh. The source is local Claude Code
   state, so weigh the severity against that trust boundary.
5. **Dependency-PR classification as a merge gate.** Give the scratch `prs.json` a
   non-bot author (`mallory`) and the titles `Update README`, `bump: add postinstall` and
   `[security] urgent`. Run `PATH="$SCRATCH/t/helpers/stubs:$PATH" bash "$T/skills/review-deps-prs/scripts/list-dep-prs.sh"`.
   The title regexes are `^(chore\(deps\)|bump |update |\[security\])` (case-insensitive)
   and `^fix\(deps\)`. Each listed PR is then offered for "batch merge by tier" in
   review-deps-prs step 4, and a `[security]` prefix ranks it highest.
6. **Unquoted iteration over API data.** `for REPO in $REPOS` (list-dep-prs.sh) and
   `for pr in $PR_NUMBERS` (github-state.sh) word-split and glob API values. Try a scratch
   `user-repos.json` `full_name` with `*` or a space. GitHub forbids those characters in
   names, so this is likely unreachable live. Record the result either way.
7. **catchup-upstream argument.** Step 1 builds
   `git remote add <owner> https://github.com/<owner>/<repo>.git` from a user argument.
   Probe owners such as `--upload-pack=...` or `x;touch${IFS}canary`, only in scratch with
   bare repos.

Forbidden: any write to real GitHub, any push to a non-scratch remote, running
`~/.claude/hooks/notify.py`.

## 3. Mocking strategy

Anything probed against a mock reports `mocked`, never `verified`.

| External | Reachable in recon | Policy | How |
|---|---|---|---|
| GitHub reads through gh | yes (agent PAT) | Live allowed, read-only | Pass `--repo buvis/claude-git-ferry`, or use a scratch clone of `https://github.com/buvis/claude-git-ferry.git`. Reports `verified`. |
| GitHub writes (issue create and edit, pr merge and review, release create, push to github.com) | not tested, off-limits | Mock only | Use the scratch copy of `tests/helpers/stubs/gh` plus `tests/fixtures` (Conventions). The stub rejects `issue create` with `gh stub: unsupported invocation`, exit 1 (established), and has no case for `issue view/edit`, `pr merge` or `pr review` either. Add cases to the scratch copy that append argv to `$SCRATCH/gh-writes.log` and exit 0. Reports `mocked`. |
| gh stub limits | - | Know them | It ignores `--state`, `--limit`, `--label` and `--repo`; `run view` prints nothing; `pr view` reads `prs.json` only. Edit fixtures only in the scratch copy. |
| git remotes (origin, upstream, central marketplace) | local | Scratch bares only | Use `git clone --bare` into scratch. Never push to the target or to `/Users/bob/git/src/github.com/buvis/claude-plugins`. Real git on scratch remotes reports `verified`. |
| `~/.claude/hooks/notify.py` (desktop or phone) | present | Off-limits | Run the documented command with `echo` in place of `python3 ~/.claude/hooks/notify.py`. Reports `mocked`. |
| ntfy server | unreachable (no `NTFY_*` set) | Mock | Local `python3 -m http.server` in scratch (answers POST with 501) for the error path, or a small listener that returns 200. Reports `mocked`. |
| engram | present, but it writes the user's store | Mock | `$SCRATCH/bin/engram` stub first on PATH. It logs argv and exits 0, or non-zero to test the gap notes. Reports `mocked`. |
| Claude Code on-disk state (`~/.claude/projects`, `~/.claude/tasks`) | present (no `tasks/`) | Real reads allowed | Scenarios use `HOME="$SCRATCH/home"` for the helper scripts only. Synthetic data reports `mocked`; real read-only reports `verified`. |
| TaskCreate and TaskUpdate tools (catchup Phase 4) | gone (PRD 00011) | Cannot exercise | Report as known. |

## 4. Authoring assignments

No specialist executes this. The master authors on a branch after the lanes report. A
specialist that proposes a test puts it in its finding's `fix` field only.

Runner for every item: `tests/lib/bats-core/bin/bats tests/` from the repo root, plus the
lint gate `shellcheck --shell=bash -S warning tests/*.bats` (CI runs both). Fixtures go
under `tests/fixtures/`, and gh behavior goes through knobs in `tests/helpers/stubs/gh`.
Every new test also updates the branch tables in `tests/README.md`; that file says they
must be re-enumerated when branches change.

- `skills/catchup/scripts/github-state.sh`, master-failures non-empty path (branch 10,
  uncovered). It needs a stub knob that returns master failure runs.
- `skills/catchup/scripts/branch-diff.sh`, local-`master` fallback with no `origin/master`
  (branch 4, uncovered).
- `skills/review-deps-prs/scripts/list-dep-prs.sh` classification, if trudy confirms that
  non-bot PRs pass the title filter. Pin the intended rule.
- `skills/catchup/scripts/dump-tasks.sh` and `list-task-sessions.sh` session-id handling,
  only if trudy confirms traversal and a fix lands. PRD 00011 may delete both scripts, so
  check that first.
- Main-default repos (PRD 00002): write the test together with the fix, not before it. A
  test of unfixed behavior only turns CI red.
- SKILL.md prose (watch-ci, review-deps-prs, sync-plan-issue, catchup-upstream,
  resolve-git-conflicts) has no runner. Those findings stay findings. PRD 00006 (plugin
  consistency lint) is the planned runner.

## 5. Pins and vetoes

<!-- Human-owned. Machines copy this section through byte-identically and never edit it. -->

Authorization: this project is the operator's own or explicitly authorized.

## 6. Freshness stamp

- Recon date: 2026-12-10
- Target HEAD: 3d558646c0516c68ddb8f99b38d49282efd7626c
