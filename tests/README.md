# Test Coverage

## Method

Coverage is measured by explicit per-script branch enumeration, not an automated
tool. kcov and bashcov were evaluated and ruled out: kcov requires a Linux
kernel build, and neither tool integrates cleanly with the macOS/Linux CI matrix
used here. Instead, each script's logical branches (if/case/loop guards/early
exits) are enumerated by reading the source, then mapped to the bats tests that
exercise them. Fractions are counted by hand and stated below. "Covered" means
a test drives that branch and asserts the resulting output or exit code.
"Uncovered" means no test reaches that path.

Run the full suite locally:

```
tests/lib/bats-core/bin/bats tests/
```

---

## lib/resolve-base.sh

`resolve_base_branch()` — the shared five-tier default-branch resolver
(PRD 00002), sourced by `branch-diff.sh` and `github-state.sh`.

Branches (8 total):

| # | Branch | Test | Covered |
|---|--------|------|---------|
| 1 | `origin/HEAD` symref set - tier 1 returns its target, strips `origin/` | `resolve-base: tier 1 - origin/HEAD symref set to main` | yes |
| 2 | `origin/HEAD` unset, `gh` present and returns a `defaultBranchRef` - tier 2 returns it | `resolve-base: tier 2 - gh defaultBranchRef when origin/HEAD unset` | yes |
| 3 | `origin/HEAD` unset, `gh` present but fails (exits nonzero / prints nothing) - falls through to tier 3 rather than aborting under `set -e` | `resolve-base: tier 2 failure falls through to tier 3, not an abort` | yes |
| 4 | `gh` absent from PATH - tier 2 skipped entirely, falls through | `resolve-base: tier 3 - origin/main ref exists locally, no gh` | yes |
| 5 | `origin/main` ref exists locally - tier 3 returns `main` | `resolve-base: tier 3 - origin/main ref exists locally, no gh` | yes |
| 6 | `origin/main` absent, `origin/master` exists locally - tier 3 fallback returns `master` | `resolve-base: tier 3 fallback - origin/master exists, origin/main does not` | yes |
| 7 | No remote refs at all, local `main` branch exists - tier 4 returns `main` | `resolve-base: tier 4 - no remote at all, local main branch exists` | yes |
| 8 | No remote refs, local `main` absent, local `master` exists - tier 4 fallback returns `master` | `resolve-base: tier 4 fallback - no remote, local master branch exists` | yes |

**Coverage: 8/8 = 100%**

Two more tests exercise this file without adding a new branch: tier 5 (nothing
resolves anywhere - literal `master`) is the fall-through default, not a
guarded branch, and the precedence test (`origin/HEAD` set to `main` with a
conflicting local `master` branch also present) proves tier ordering rather
than a new code path.

---

## skills/catchup/scripts/branch-diff.sh

Branches (11 total; `resolve_base_branch()`'s own tiers are covered separately
above):

| # | Branch | Test | Covered |
|---|--------|------|---------|
| 1 | `CURRENT` empty - detached HEAD - exit 0 SKIP | `branch-diff: detached HEAD prints SKIP and exits 0` | yes |
| 2 | `CURRENT` = resolved default branch - exit 0 SKIP | `branch-diff: on master prints SKIP and exits 0`, `branch-diff: on main-default repo's main branch prints SKIP` | yes |
| 3 | `origin/<default>` exists - `BASE="origin/<default>"`, fetch succeeds silently | `branch-diff: live origin remote is fetched without WARN` | yes |
| 4 | `origin/<default>` absent, local `<default>` present - `BASE="<default>"` (bare, no fetch attempted) | `branch-diff: no-remote repo prints no Fetching latest line` | yes |
| 5 | Neither `origin/<default>` nor local `<default>` exists - exit 1 ERROR | `branch-diff: missing master base exits 1 with ERROR` | yes |
| 6 | `BASE` is `origin/`-prefixed and the fetch fails - WARN printed, diff still completes | `branch-diff: dead origin remote prints WARN but still completes` | yes |
| 7 | `git merge-base` finds no common ancestor - exit 1 ERROR (never a silent `set -e` death) | `branch-diff: no merge base between HEAD and base exits 1 with ERROR` | yes |
| 8 | On feature branch - all output sections rendered | `branch-diff: feature branch prints info, stats, log, and diff sections`, `branch-diff: main-default feature branch produces a diff` | yes |
| 9 | `BRANCH_DIFF_MAX_LINES` is not a whole number - WARN printed, limit falls back to 4000 | `branch-diff: a non-integer BRANCH_DIFF_MAX_LINES warns and keeps the default guard` | yes |
| 10 | Changed lines over the limit - prints the `FULL_DIFF_OMITTED` marker instead of the diff | `branch-diff: branch over the line limit omits the full diff and prints the marker`, `branch-diff: default limit prints 4000 changed lines and omits 4001` | yes |
| 11 | Changed lines at or under the limit - prints the full diff | `branch-diff: branch under the line limit still prints the full diff`, `branch-diff: default limit prints 4000 changed lines and omits 4001` | yes |

**Coverage: 11/11 = 100%**

The `BRANCH_DIFF_MAX_LINES` override (`:-4000`) is a parameter default, not a
branch. `branch-diff: BRANCH_DIFF_MAX_LINES lowers the limit` and
`branch-diff: BRANCH_DIFF_MAX_LINES accepts an arbitrary limit` test it. The
other tests in the file also add no branch: they pin how changed lines are
counted, which base and fork point are used, and that the output goes to stdout.

---

## skills/catchup/scripts/github-state.sh

Branches (33 total; `resolve_base_branch()`'s own tiers are covered
separately above — this script uses `GH_STUB_DEFAULT_BRANCH` to drive it to
`main` for the main-default cases below):

| # | Branch | Test | Covered |
|---|--------|------|---------|
| 1 | `gh` not in PATH - exit 1 | `github-state: missing gh exits 1 with CLI-not-installed error` | yes |
| 2 | `gh auth status` fails - exit 1 | `github-state: unauthenticated gh exits 1 with auth error` | yes |
| 3 | `gh repo view` fails - exit 1 | `github-state: not a GitHub repo exits 1 with repo error` | yes |
| 4 | `PR_NUMBERS` non-empty - PR loop runs | `github-state: populated repo renders fixture issue #42 and PR #101` | yes |
| 5 | `PR_NUMBERS` empty - prints "(none)" | `github-state: no open PRs prints (none) in the pull requests section` | yes |
| 6 | Active-branch filter: branch_epoch >= cutoff - branch included | `github-state: active-branch age filter includes recent branch and excludes old branch` | yes |
| 7 | Active-branch filter: branch_epoch < cutoff - branch excluded | `github-state: active-branch age filter includes recent branch and excludes old branch` | yes |
| 8 | `LATEST_TAG` non-empty - print unreleased commit count against `$BASE_BRANCH` | `github-state: populated repo renders release v0.2.1`, `github-state: main-default repo reports unreleased count against main` | yes |
| 9 | `LATEST_TAG` empty - prints "No releases found" | `github-state: no releases prints 'No releases found'` | yes |
| 10 | `DEFAULT_FAIL_IDS` non-empty - print run list + fetch error log, against `$BASE_BRANCH` | `github-state: workflow name with spaces renders whole`, `github-state: multi-job failure prints an error excerpt per failed job` | yes |
| 11 | `DEFAULT_FAIL_IDS` empty - prints "(none)" for the default branch | `github-state: populated repo renders all sections`, `github-state: main-default repo renders main failures header` | yes |
| 12 | `CURRENT_BRANCH` != `$BASE_BRANCH` and != "detached" - enter per-current-branch block | `github-state: non-master branch failure block renders run list and error-log header`, `github-state: current-branch guard compares against detected default, not literal master` | yes |
| 13 | `BRANCH_FAIL_IDS` non-empty - print run list + fetch error log | `github-state: non-master branch failure block renders run list and error-log header` | yes |
| 14 | `BRANCH_FAIL_IDS` empty - prints "(none)" for branch | `github-state: non-master branch with no failures prints (none) for branch` | yes |
| 15 | Detached HEAD - `CURRENT_BRANCH` is "detached", per-current-branch block skipped | `github-state: detached HEAD prints detached and skips the branch failures block` | yes |
| 16 | `CURRENT_BRANCH` = `$BASE_BRANCH` - per-current-branch block skipped | `github-state: workflow name with spaces renders whole` (the run line prints exactly once) | yes |
| 17 | PR `reviewDecision` empty - prints "none required" | `github-state: empty review decision and conclusion print fallback words` | yes |
| 18 | Active-branch loop skips `origin` (the short name of `origin/HEAD`) | `github-state: origin/HEAD is not listed as an active branch` | yes |
| 19 | Active-branch loop skips a literal `origin/HEAD` name | (none) | no |
| 20 | Failed-job list fetch fails - prints "(could not fetch logs)" | `github-state: failed job-list fetch says so and the report continues` | yes |
| 21 | Run has no failed job - prints "(no failed jobs listed)" | `github-state: failed run with no failed job says so` | yes |
| 22 | More than 3 failed jobs - only the first 3 get logs | `github-state: at most 3 failed jobs get logs` | yes |
| 23 | Job loop: empty `job_id` - `continue` | (none) | no |
| 24 | Job log holds `##[error]` - per-job loop prints an excerpt for each failed job | `github-state: multi-job failure prints an error excerpt per failed job` | yes |
| 25 | Job log holds no `##[error]` - prints the last 100 lines | `github-state: job log without an error marker prints only its last 100 lines` | yes |
| 26 | Job log fetch fails - prints "(could not fetch logs)" | `github-state: failed job-log fetch says so under each job and the report continues` | yes |
| 27 | Workflow run `conclusion` empty - prints "running" | `github-state: empty review decision and conclusion print fallback words` | yes |
| 28 | Issue body holds control bytes - they are removed | `github-state: control bytes in an issue body are removed` | yes |
| 29 | PR body holds a fake section header - it stays behind the fence prefix | `github-state: a fake section header in a PR body stays behind the fence prefix` | yes |
| 30 | Review body holds an instruction - it is printed inside a fence | `github-state: an instruction in a review body is printed inside a fence` | yes |
| 31 | Failed-run log holds control bytes - they are removed | `github-state: control bytes in a failed-run log are removed` | yes |
| 32 | Release tag is shaped like a git option - no file is created | `github-state: an option-shaped release tag creates no file` | yes |
| 33 | Cleaning a branch name rejoins a control character - it is removed | `github-state: a control character rejoined by cleaning a branch name is removed` | yes |

**Coverage: 31/33 = 94%**

The remote-text cases use these `gh` stub knobs (case 33 uses neither):

| Knob | When non-empty | Used by cases |
|------|----------------|---------------|
| `GH_STUB_FIXTURES` | The stub reads every fixture from this directory, not `tests/fixtures/` | 28-32 |
| `GH_STUB_RUN_LOG` | `run view --log-failed` prints this file instead of a fixed log | 31 |

Uncovered branches: a literal `origin/HEAD` name (19 - git shortens that ref
to `origin`, so branch 18 is the one that fires) and the empty-`job_id` guard
(23, defensive: an empty job list already returns at branch 21).

The query flags add no branch. `github-state: every gh call after repo detection
passes --repo` checks `--repo`, `github-state: every issue and pr list call asks
for open items` checks `--state open`, and `github-state: master failure query
asks for failure status on master` checks `--status failure`. The `||` fallbacks on other `gh` and `git` calls (for
example "(failed to fetch)" for a PR) are not counted as branches, and no test
listed here covers them.

---

## skills/catchup/scripts/load-memories.sh

Branches (6 total):

| # | Branch | Test | Covered |
|---|--------|------|---------|
| 1 | `MEMORY_DIR` does not exist - exit 0, no output | `load-memories: no memory dir produces no output and exits 0` | yes |
| 2 | Dir exists, glob yields no `.md` files - `[ -f ]` false, loop body never runs | (none) | no |
| 3 | File is `MEMORY.md` - skip via `continue` | `load-memories: only MEMORY.md is skipped, no output, exits 0` | yes |
| 4 | File is not `MEMORY.md` - print header + content | `load-memories: emits each memory file header but skips MEMORY.md` | yes |
| 5 | `found` stays false after loop - exit 0 | `load-memories: only MEMORY.md is skipped, no output, exits 0` | yes |
| 6 | First argument given - its path is encoded instead of the working directory | `load-memories: reads the memory dir of the path given as the first argument` | yes |

**Coverage: 5/6 = 83%**

`load-memories: finds the memory dir for a project path containing an
underscore` and `load-memories: turns every non-alphanumeric character of the
path argument into a dash` add no branch. They pin the path encoding: every
non-alphanumeric character becomes `-`.

Uncovered branch: the empty-directory case (dir exists, no `.md` files at all).
The glob yields a literal path, `[ -f ]` is false, the loop body never runs, and
the script exits 0 silently. Correct behavior; not tested.

---

## skills/catchup-upstream/scripts/resolve-upstream-remote.sh

Branches (20 total):

| # | Branch | Test | Covered |
|---|--------|------|---------|
| 1 | `redact`: a `://` URL with an `@` - the userinfo part is removed | `resolve-upstream-remote: the userinfo part of a remote URL is never printed` | yes |
| 2 | `redact`: a local path (`/`, `./`, `../`, `~`) - printed unchanged | `resolve-upstream-remote: with no argument and two non-origin remotes, exit 3 lists both` | yes |
| 3 | `redact`: any other value - cut up to the last `@`, if there is one | `resolve-upstream-remote: a remote that already points at the repo is reused`, `resolve-upstream-remote: with no argument and one non-origin remote, that remote is used` | yes |
| 4 | `slug_of`: the value does not match the pattern (including an owner that starts with a hyphen) - prints nothing | `resolve-upstream-remote: an owner with shell syntax is refused and no remote is added`, `resolve-upstream-remote: an owner that starts with a hyphen is refused before git runs`, `resolve-upstream-remote: with no argument and one non-origin remote, that remote is used` (empty `REPO=`) | yes |
| 5 | `slug_of`: the value matches - prints `OWNER/REPO` without a final `.git` | `resolve-upstream-remote: a valid owner/repo adds a remote named after the owner`, `resolve-upstream-remote: an owner with a hyphen after its first character is accepted` | yes |
| 6 | `slug_of`: the value matches but the repo name is empty without `.git` - prints nothing | `resolve-upstream-remote: an owner with shell syntax is refused and no remote is added` | yes |
| 7 | More than one argument - exit 2 | `resolve-upstream-remote: more than one argument is refused before git runs` | yes |
| 8 | Argument is not a GitHub owner/repo or URL - exit 2 | `resolve-upstream-remote: an owner with shell syntax is refused and no remote is added`, `resolve-upstream-remote: an owner that starts with a hyphen is refused before git runs` | yes |
| 9 | With an argument, the repo has no remote - the empty line is skipped | `resolve-upstream-remote: an owner with a hyphen after its first character is accepted` | yes |
| 10 | With an argument, `git remote get-url` fails - exit 1 with no result, git's own message hidden | `resolve-upstream-remote: a failing get-url with an argument fails and prints no result`, `resolve-upstream-remote: git's warning about credentials in a URL does not print a token`, `resolve-upstream-remote: one unreadable remote fails the run even if a later one matches` | yes |
| 11 | With an argument, a remote already points at the repo - it is reported, exit 0 | `resolve-upstream-remote: a remote that already points at the repo is reused` | yes |
| 12 | With an argument, no remote matches and a remote named after the owner exists - exit 1 | `resolve-upstream-remote: a valid owner/repo adds a remote named after the owner` | yes |
| 13 | With an argument, no remote matches and the owner's name is free - the remote is added, exit 0 | `resolve-upstream-remote: a valid owner/repo adds a remote named after the owner` | yes |
| 14 | With no argument, the repo has no remote - the empty line is skipped | `resolve-upstream-remote: with no argument and one non-origin remote, that remote is used` | yes |
| 15 | With no argument, `git remote get-url` fails - exit 1 with no result, git's own message hidden | `resolve-upstream-remote: a failing get-url with no argument fails and prints no result`, `resolve-upstream-remote: git's warning about credentials in a URL does not print a token` | yes |
| 16 | With no argument, `origin` is listed but is not a candidate | `resolve-upstream-remote: with no argument and one non-origin remote, that remote is used` | yes |
| 17 | With no argument, a remote other than `origin` is a candidate | `resolve-upstream-remote: with no argument and one non-origin remote, that remote is used` | yes |
| 18 | With no argument, the candidate count is not 1 - remotes are listed, exit 3 | `resolve-upstream-remote: with no argument and one non-origin remote, that remote is used`, `resolve-upstream-remote: with no argument and two non-origin remotes, exit 3 lists both` | yes |
| 19 | With no argument, exactly one candidate - it is reported, exit 0 | `resolve-upstream-remote: with no argument and one non-origin remote, that remote is used`, `resolve-upstream-remote: an existing remote whose name starts with a hyphen is reported by that name`, `resolve-upstream-remote: a URL that shows github.com only after redaction has no REPO` | yes |
| 20 | `git remote` or `git remote add` fails - exit 1 with no result | `resolve-upstream-remote: a git failure exits 1, never with the status of a bad argument` | yes |

**Coverage: 20/20 = 100%**

`tests/catchup-upstream-commands.bats` adds no row. It runs each fenced git
block of `skills/catchup-upstream/SKILL.md` as one call, through a fake ssh. No
block may print a token held in a remote URL, also when the remote refuses the
login, or when git warns about credentials in a URL. A failed fetch must fail its
block. A rejected push must stay visible and leave origin as it is, and the next
sync must count the local commits as not pushed. An upstream tag named like the
tracking branch must not hide new commits. A remote name with a leading hyphen
and a dollar sign, and a current branch with a dollar sign, must reach git as
names (the skill refuses the dollar sign earlier; the quoting is the second
guard). Of the commands inside sentences and tables, only the cherry-pick is run: a
change that the fork already has must not make it print a token.

---

## skills/review-deps-prs/scripts/list-dep-prs.sh

These tests pin the `gh search prs`-based contract (owner flags, scope
guard, dedupe, per-query truncation and gap-count reporting), strengthened
per an adversarial review that found the original 9 cases gameable by a
hard-coded script.

With `GH_STUB_MANUAL_PRS` set, the `gh` stub answers the title query with
`tests/fixtures/prs-manual-authors.json`.

Branches (19 total):

| # | Branch | Test | Covered |
|---|--------|------|---------|
| 1 | `gh api user/repos` fails - print message on stderr, exit 1 | `list-dep-prs: failed repo enumeration exits 1 with a message` | yes |
| 2 | Owner list empty (`user-repos.json` is `[]`) - print no-repos message on stderr, exit 1 | `list-dep-prs: empty owner list exits 1 with the no-repos message` | yes |
| 3 | Happy path: all three queries' results print, grouped by repo (sorted), deduped, in the exact designed shape (each PR line carrying `class` as its last key), ending with `Gap count: 0` as the last line, with no truncation marker | `list-dep-prs: happy path prints the full exact grouped output ending with Gap count: 0` | yes |
| 4 | Dependency filter: a title-query result not matching the anchored jq regex is dropped even though the stub returns it, including titles that carry a pattern word anywhere but at the start | `list-dep-prs: a title-fixture PR not matching the dependency filter is absent from output` | yes |
| 5 | One query returns an empty result array - no crash, the other queries' results still print | `list-dep-prs: renovate-author query returning an empty array omits its PR from output` | yes |
| 6 | Dedupe: the same repo+number PR returned by two different queries prints once, identified by exact full URL | `list-dep-prs: a PR in both the dependabot and title fixtures is deduped to one appearance (exact URL)` | yes |
| 7 | Dedupe keys on (repo, number), not number alone: the same PR number in two different repos both print | `list-dep-prs: the same PR number in two different repos is not collapsed by dedupe` | yes |
| 8 | Scope guard: a PR under a real owner (derived from the actual `gh api user/repos` payload, not an env override) whose repo is absent from that owner's real repo list is dropped; the `gh api user/repos` call carries `--paginate` | `list-dep-prs: scope guard derived from the real gh api user/repos call drops a repo absent from the owner's actual repo list` | yes |
| 9 | `GIT_FERRY_DEP_PR_LIMIT` reached by a query - a `(truncated: ... query, limit N)` line is printed for the renovate, dependabot and title-keywords queries that hit it (and not for those under it), and the logged calls carry the matching `--limit N` | `list-dep-prs: GIT_FERRY_DEP_PR_LIMIT at the renovate fixture's row count prints a truncated marker and the matching --limit` | yes |
| 10 | The title-keywords query fails, or exits 0 with output that is not a JSON array (plain text or a JSON object) - `(unavailable: title-keywords[owners: ...] query)` printed (named by owner chunk), `Gap count` incremented, the other queries' results still print | `list-dep-prs: a failed title-keywords query reports unavailable (named by owner chunk) and Gap count 1, other queries still print` | yes |
| 11 | Both author queries fail, title query healthy - two `(unavailable: ...)` markers, `Gap count: 2`, exit 0, title results still print | `list-dep-prs: both author queries failing reports two unavailable markers, Gap count 2, title results still print` | yes |
| 12 | Every query across every chunk fails - exit 1 (truly nothing searchable) | `list-dep-prs: every search query failing (both authors and every title chunk) exits 1` | yes |
| 13 | Every `search prs` call (exactly 3 for a 2-owner account) carries `--owner` flags for every fixture owner, `--archived=false`, `--state open`, `--limit 200` and the full `--json` field list | `list-dep-prs: every search prs call carries the owner, state, archived, limit and json flags, exactly 3 calls` | yes |
| 14 | The title-keywords query's exact 5-term/4-`OR` token sequence is passed as separate argv elements, in order, not folded into fewer/joined tokens | `list-dep-prs: the title query's search terms and OR operators reach gh as separate, exact argv elements in order` | yes |
| 15 | `gh api user/repos` returns unparseable output - print message on stderr, exit 1 | (none) | no |
| 16 | Class: a non-bot author with a dependency title is listed as `manual` | `list-dep-prs: a non-bot author with a dependency title is classed manual` | yes |
| 17 | Class comes from the login, not from the query: a non-bot login returned by either author query is `manual` | `list-dep-prs: a non-bot login returned by an author query is classed manual` | yes |
| 18 | Class needs an exact login: `renovate` without the bot marker, and logins that only resemble a bot, are `manual` | `list-dep-prs: a renovate login without the bot marker is classed manual` | yes |
| 19 | Class: `renovate[bot]`, `dependabot[bot]`, `app/renovate` and `app/dependabot` are `bot`, and are listed even when the title matches no pattern | `list-dep-prs: the four bot logins are classed bot` | yes |

**Coverage: 18/19 = 95%**

`list-dep-prs: seven owners split each author-axis query into owner-chunked
calls within the operator budget` adds no row. It checks that each call stays
within its owner limit (6 for author queries, 2 for title queries) and that the
chunks of each axis cover every owner exactly once.

---

## skills/watch-ci/scripts/watch-run.sh

Branches (20 total):

| # | Branch | Test | Covered |
|---|--------|------|---------|
| 1 | `gh` not in PATH - exit 1 | `watch-run: gh not installed exits 1 with the install message and no RESULT line` | yes |
| 2 | `gh auth status` fails - exit 1 | `watch-run: gh unauthenticated exits 1 with the auth message and no RESULT line` | yes |
| 3 | `resolve_run`: run found on first `run list` call | `watch-run: success path reports RESULT success and exit 0` | yes |
| 4 | `resolve_run`: empty on first call, found on retry | `watch-run: no run on first query, present on retry, watches normally to success` | yes |
| 5 | `resolve_run`: empty on both calls - `RESULT: no_runs` | `watch-run: no run on either query reports RESULT no_runs` | yes |
| 6 | `poll_run`: rate-limit stderr detected - interval doubles (incl. the 0-guard) | `watch-run: rate-limited run still respects the timeout and honors the doubled sleep` | yes |
| 7 | `poll_run`: `status == completed` - break with conclusion | `watch-run: success path reports RESULT success and exit 0` | yes |
| 8 | `poll_run`: elapsed `>= WATCH_CI_TIMEOUT_SECONDS` - `RESULT: timeout` | `watch-run: timeout reached while in_progress reports last-seen status and RESULT timeout` | yes |
| 9 | `CONCLUSION == success` | `watch-run: success path reports RESULT success and exit 0` | yes |
| 10 | `CONCLUSION == failure` - `report_failure` runs, `RESULT: failure` | `watch-run: failure path shows failed-job and log-failed sections, RESULT failure, exit 1` | yes |
| 11 | `CONCLUSION == cancelled` | `watch-run: a cancelled run reports RESULT cancelled and sends a cancelled notification` | yes |
| 12 | `CONCLUSION` is an unrecognized value | `watch-run: an unrecognized conclusion reports it verbatim in both notify and RESULT, with failure detail` | yes |
| 13 | `notify`: `notify.py` exists and succeeds - ntfy never tried | `watch-run: a fake notify.py in the temp HOME is called when it exists` | yes |
| 14 | `notify`: `notify.py` absent, `NTFY_URL`/`NTFY_TOPIC` set - ntfy fires | `watch-run: ntfy fires with both vars set and receives the expected payload` | yes |
| 15 | `notify`: `notify.py` present but exits non-zero - falls through to ntfy | `watch-run: notify.py exiting 1 falls through to ntfy` | yes |
| 16 | `notify`: neither `notify.py` nor ntfy vars - `(notification not sent: ...)` | `watch-run: ntfy not fired and not reported sent when neither notify.py nor NTFY vars are set` | yes |
| 17 | `notify`: branch name holds shell metacharacters - passed as a quoted variable value, never re-evaluated | `watch-run: a branch named with shell syntax reaches the notification as text and runs nothing` | yes |
| 18 | `notify`: the ntfy `curl` fails - `(notification not sent: curl to ntfy failed)` | (none) | no |
| 19 | `resolve_run`: `gh run list` writes to stderr - reported as `ERROR: gh run list failed` | `watch-run: a gh run-list transport failure on both attempts is reported, not swallowed` | yes |
| 20 | `poll_run`: `gh run view` writes a non-rate-limit error - reported as `ERROR: gh run view failed` | `watch-run: a gh run-view transport failure is reported, not swallowed` | yes |

**Coverage: 19/20 = 95%**

The `detached HEAD` and the resolve-by-commit tests add no new branch of their own — they exercise data paths of branches 3/9 (a detached-HEAD repo still reaches the same `resolve_run`/success code paths; the design's own point is that commit-based resolution needs no branch-name special case).

---

## dev/bin/print-release-notes

Prints one version's `CHANGELOG.md` section body. It is maintainer release
tooling, not a skill script.

Branches (8 total):

| # | Branch | Test | Covered |
|---|--------|------|---------|
| 1 | Argument count is not 1 - usage on stderr, exit 1 | `print-release-notes: called with no argument exits non-zero with empty stdout`, `print-release-notes: called with two arguments exits non-zero with empty stdout` | yes |
| 2 | `CHANGELOG.md` missing two levels above the script - error naming the path, exit 1 | `print-release-notes: missing CHANGELOG.md exits non-zero naming the missing file` | yes |
| 3 | No line equals `## [<version>]` exactly (fixed-string, full-line) - not-found error, exit 1 | `print-release-notes: unknown version exits non-zero with stderr message and empty stdout`, `print-release-notes: version that is a strict prefix of another heading's version is not found`, `print-release-notes: v-prefixed version is not found when only a bare heading exists` | yes |
| 4 | awk opening match is exact full-line equality - a near-match heading does not open the section | `print-release-notes: near-match draft heading does not leak into the real section`, `print-release-notes: version containing a regex metacharacter matches exactly as a literal string` | yes |
| 5 | Section ends at the next `## [` heading | `print-release-notes: newest version's section ends at the next heading` | yes |
| 6 | Section ends at EOF (no later heading) | `print-release-notes: oldest version's section ends at EOF` | yes |
| 7 | Trimmed section is empty (no lines, or only blank/whitespace lines) - error, exit 1 | `print-release-notes: section empty via two adjacent headings exits non-zero`, `print-release-notes: section empty via a single blank line exits non-zero`, `print-release-notes: section containing only spaces and tabs exits non-zero` | yes |
| 8 | Trimmed section is non-empty - body on stdout, exit 0 | `print-release-notes: happy path prints the requested version's section body`, `print-release-notes: embedded blank line inside a section is preserved`, `print-release-notes: section body with a lower-level subheading and indented line is preserved intact` | yes |

**Coverage: 8/8 = 100%**

`print-release-notes: invoked from a different CWD still finds the real
CHANGELOG.md` adds no branch. It proves that the script finds `CHANGELOG.md`
from its own path, not from the current directory.

---

## dev/bin/lint-plugin

Aggregate plugin-consistency checker: script references, SKILL.md
frontmatter, version agreement across `.claude-plugin/plugin.json`,
`.claude-plugin/marketplace.json` and `CHANGELOG.md`, and the README skill
table. Maintainer tooling, not a skill script.

Branches (35 total):

| # | Branch | Test | Covered |
|---|--------|------|---------|
| 1 | `script-ref`: a referenced script path does not exist | `lint-plugin: missing-script flags a referenced script that does not exist` | yes |
| 2 | `script-ref`: a referenced path exists but is a directory | `lint-plugin: directory-as-script flags a referenced path that is a directory, and its contents separately` | yes |
| 3 | `script-ref`: a referenced path is a regular file but not executable | `lint-plugin: nonexecutable-script flags a referenced script that is not executable` | yes |
| 4 | `script-ref`: a referenced path is a regular, executable file - no violation | `lint-plugin: clean tree prints LINT: ok and exits 0`, `lint-plugin: sourced-lib-exempt does not flag a helper sourced via the anchored BASH_SOURCE idiom` | yes |
| 5 | `script-ref`: a nested reference (e.g. `scripts/lib/foo.sh`) resolves by its full relative path, not truncated at the first `/` | `lint-plugin: nested-script-ref resolves a nested scripts/lib/foo.sh reference with no false directory violation` | yes |
| 6 | `script-ref` reverse: a `scripts/` file is neither referenced nor sourced | `lint-plugin: unreferenced-script flags a script no SKILL.md references` | yes |
| 7 | `script-ref` reverse: a `scripts/` file is sourced via the anchored `${BASH_SOURCE[0]}` idiom - exempt | `lint-plugin: sourced-lib-exempt does not flag a helper sourced via the anchored BASH_SOURCE idiom` | yes |
| 8 | `script-ref` reverse: a file nested under a referenced-but-invalid (directory) path is a separate, exact-path violation, never covered by the directory reference | `lint-plugin: directory-as-script flags a referenced path that is a directory, and its contents separately` | yes |
| 9 | `script-ref` reverse: an unsourced file sharing a basename with a referenced top-level script (different path) is still flagged | `lint-plugin: sourced-lib-exempt-same-skill-basename flags an unsourced same-basename file (path-exactness)` | yes |
| 10 | `script-ref` reverse: an unrelated skill's own unreferenced/unsourced file, same basename as another skill's exempted helper, is still flagged (same-skill scoping) | `lint-plugin: sourced-lib-exempt-other-skill-basename flags an unrelated skill's own unsourced lib file (same-skill scoping)` | yes |
| 11 | `script-ref` reverse: a non-anchored `source ./lib/foo.sh` line is never recognized as an exemption | `lint-plugin: sourced-lib-exempt-nonanchored flags a helper sourced via a non-anchored source line` | yes |
| 12 | `script-ref` reverse: a skill has no `scripts/` directory - early return, no violation | `lint-plugin: two-violations reports the aggregate count across two check classes` | yes |
| 13 | `script-ref` reverse: a skill has no `SKILL.md` - the reverse scan still runs, with an empty referenced set | (none) | no |
| 14 | `script-ref`/`frontmatter`: the repo has no `skills/` directory at all - both scans skipped | `lint-plugin: version-skew flags plugin.json/CHANGELOG.md disagreement`, `lint-plugin: invalid-version-shape flags all three non-semver sources`, `lint-plugin: invalid-newest-heading flags the malformed newest heading, not the older valid one` | yes |
| 15 | `frontmatter`: first line isn't `---`, or no closing `---` within 20 lines | `lint-plugin: bad-frontmatter flags a SKILL.md with no closing frontmatter block` | yes |
| 16 | `frontmatter`: `name:` key absent from the block | `lint-plugin: bad-frontmatter-missing-name flags a SKILL.md with no name: key` | yes |
| 17 | `frontmatter`: `description:` key absent from the block | `lint-plugin: bad-frontmatter-missing-description flags a SKILL.md with no description: key` | yes |
| 18 | `frontmatter`: `name:`'s value doesn't equal the skill directory | `lint-plugin: bad-frontmatter-name-mismatch flags name: not equal to the directory` | yes |
| 19 | `frontmatter`: well-formed block - no violation | `lint-plugin: clean tree prints LINT: ok and exits 0` (and every other fixture with a valid SKILL.md) | yes |
| 20 | `version`: a source fails to parse (invalid JSON) | `lint-plugin: malformed-json flags an unparseable plugin.json` | yes |
| 21 | `version`: a source's value doesn't match the `X.Y.Z` shape | `lint-plugin: invalid-version-shape flags all three non-semver sources`, `lint-plugin: invalid-newest-heading flags the malformed newest heading, not the older valid one` | yes |
| 22 | `version`: `plugin.json` and `CHANGELOG.md` disagree (both valid shape) | `lint-plugin: version-skew flags plugin.json/CHANGELOG.md disagreement` | yes |
| 23 | `version`: `plugin.json` and `marketplace.json` disagree (both valid shape) | `lint-plugin: version-skew-marketplace flags plugin.json/marketplace.json disagreement` | yes |
| 24 | `version`: `.claude-plugin/marketplace.json` is missing - itself a violation, never a silent skip | `lint-plugin: version-missing-marketplace flags a missing marketplace.json instead of silently passing` | yes |
| 25 | `version`: `CHANGELOG.md` is missing - itself a violation | `lint-plugin: version-missing-changelog flags a missing CHANGELOG.md instead of silently passing` | yes |
| 26 | `version`: `CHANGELOG.md` has no released heading (only `[Unreleased]`) - itself a violation | `lint-plugin: version-no-released-heading flags a CHANGELOG.md with no released heading` | yes |
| 27 | `version`: all three sources agree - no violation | `lint-plugin: clean tree prints LINT: ok and exits 0` | yes |
| 28 | `version`: newest `## [...]` heading selected by position, skipping a leading `## [Unreleased]` but never an older, merely valid-looking heading further down | `lint-plugin: invalid-newest-heading flags the malformed newest heading, not the older valid one` | yes |
| 29 | `readme-table`: a row matches the well-formed `` | `name` | ... | `` shape | `lint-plugin: clean tree prints LINT: ok and exits 0` (and most others) | yes |
| 30 | `readme-table`: a row doesn't match that shape | `lint-plugin: readme-malformed-row-hides-stale keeps scanning past a malformed row to find the stale one` | yes |
| 31 | `readme-table`: scan keeps going past a malformed row instead of stopping | `lint-plugin: readme-malformed-row-hides-stale keeps scanning past a malformed row to find the stale one` | yes |
| 32 | `readme-table`: an unrelated table using the same row shape, above or below the skill table, is never read as skill rows | `lint-plugin: readme-unrelated-table/above ignores an unrelated table above the skill table`, `lint-plugin: readme-unrelated-table/below ignores an unrelated table below the skill table` | yes |
| 33 | `readme-table`: a `skills/<skill>/` directory has no matching README row | `lint-plugin: readme-drift flags both a missing skill and a stale row`, `lint-plugin: two-violations reports the aggregate count across two check classes` | yes |
| 34 | `readme-table`: a README row names a nonexistent skill directory | `lint-plugin: readme-drift flags both a missing skill and a stale row`, `lint-plugin: readme-malformed-row-hides-stale keeps scanning past a malformed row to find the stale one` | yes |
| 35 | `readme-table`: `README.md` is missing - itself a violation, never a silent skip | `lint-plugin: readme-missing flags a missing README.md instead of silently passing` | yes |

**Coverage: 34/35 = 97%**

The one uncovered branch is `script-ref` reverse running with an empty
referenced set when a skill's `SKILL.md` is missing entirely - the orphan
report for that skill's `scripts/` tree still runs (fixed alongside the
nested-path truncation), but no fixture isolates a missing-`SKILL.md` case on
its own. Not unreachable code; the fixture set simply doesn't exercise it.

---

## dev/bin/release-checks

Pre-release gate, run from the repo root. The tests cover its removed-skill
gate: a `skills/*/SKILL.md` deleted since the last tag needs a `### Removed`
heading in the `[Unreleased]` section of `CHANGELOG.md`. Maintainer tooling, not
a skill script.

Branches (12 total; 1-6 are the removed-skill gate):

| # | Branch | Test | Covered |
|---|--------|------|---------|
| 1 | No tag exists - gate skipped | `release-checks: skips the removal check when no tag exists` | yes |
| 2 | Tag exists, no `SKILL.md` removed since it - gate passes | `release-checks: compares against the latest tag only`, `release-checks: ignores a skill deleted and restored since the last tag`, `release-checks: ignores an edited SKILL.md and deletions of other files` | yes |
| 3 | `SKILL.md` removed, `### Removed` in `[Unreleased]` - gate passes | `release-checks: allows a skill deletion recorded under Removed` | yes |
| 4 | `SKILL.md` removed, no `### Removed` in `[Unreleased]` - error naming each removed file, exit 1 | `release-checks: refuses a skill deletion with no Removed entry`, `release-checks: refuses when only an older released section has a Removed heading`, `release-checks: refuses when Unreleased mentions Removed only outside a Removed heading`, `release-checks: names every removed skill and no kept skill`, `release-checks: compares against the latest tag only` | yes |
| 5 | Skill renamed - counts as a removal of the old name, exit 1 without `### Removed` | `release-checks: refuses a renamed skill with no Removed entry` | yes |
| 6 | `SKILL.md` removed, `CHANGELOG.md` missing or without `[Unreleased]` - exit 1 | `release-checks: refuses a skill deletion when CHANGELOG.md is missing`, `release-checks: refuses when CHANGELOG.md has no Unreleased section` | yes |
| 7 | A `skills/*/` directory has no `SKILL.md` - exit 1 | (none) | no |
| 8 | `tests/` missing - exit 1 | (none) | no |
| 9 | `tests/lib/bats-core/bin/bats` missing or not executable - exit 1 | (none) | no |
| 10 | bats suite runs - a failure stops the script | (none) | no |
| 11 | `shellcheck` not installed - exit 1 | (none) | no |
| 12 | shellcheck runs on the scripts and the bats files - a warning stops the script | (none) | no |

**Coverage: 6/12 = 50%** (removed-skill gate: 6/6)

Uncovered branches: everything outside the removed-skill gate (7-12). The temp
repo has no `tests/` directory, so tests that pass the gate stop at branch 8.
They match its message only as proof that the script went past the gate. No test
targets branch 8 or checks its exit code, so it is listed as uncovered.

---

## Summary

| Script | Branches | Covered | % | Meets 80% |
|--------|----------|---------|---|-----------|
| lib/resolve-base.sh | 8 | 8 | 100% | yes |
| branch-diff.sh | 11 | 11 | 100% | yes |
| github-state.sh | 33 | 31 | 94% | yes |
| load-memories.sh | 6 | 5 | 83% | yes |
| resolve-upstream-remote.sh | 20 | 20 | 100% | yes |
| list-dep-prs.sh | 19 | 18 | 95% | yes |
| watch-run.sh | 20 | 19 | 95% | yes |
| dev/bin/print-release-notes | 8 | 8 | 100% | yes |
| dev/bin/lint-plugin | 35 | 34 | 97% | yes |
| dev/bin/release-checks | 12 | 6 | 50% | no |

Nine of the ten scripts/files meet the 80% target. `dev/bin/release-checks`
does not: only its removed-skill gate is tested. The uncovered branches are:

- github-state.sh 19 and 23: the literal `origin/HEAD` name and the empty
  `job_id` guard, both defensive.
- load-memories.sh 2: a memory dir with no `.md` files.
- list-dep-prs.sh 15: unparseable `gh api user/repos` output.
- watch-run.sh 18: a failing ntfy `curl`.
- dev/bin/lint-plugin 13: the `script-ref` reverse scan of a skill with no
  `SKILL.md`.
- dev/bin/release-checks 7-12: missing `SKILL.md`, missing `tests/`, missing
  bats, the bats run, missing shellcheck, and the shellcheck runs.
