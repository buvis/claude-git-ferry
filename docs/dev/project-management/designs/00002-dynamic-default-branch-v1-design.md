# Design: Dynamic Default-Branch Detection in Catchup

## Architecture fit

This plugin is skills-only (no application code); deterministic work lives in
bash scripts under `skills/*/scripts/`, never in `SKILL.md` prose
(`project-capsule.md` § Architecture Decisions). This PRD adds one new
cross-skill primitive — a default-branch resolver — at the **plugin root**
(`lib/`), not inside `skills/catchup/scripts/`, because two backlog PRDs
(00007 `prune-worktrees`, confirmed; 00005 `watch-ci` was removed from this
list by the 2026-12-10 backlog review since it needs no branch name) already
plan to consume it. `lib/` is a new top-level module, sibling to `skills/`.

`branch-diff.sh` and `github-state.sh` source the resolver and use its output
as `$BASE` instead of their own master-only lookups. `catchup/SKILL.md`
(agent-facing prose, not a script) is updated to reuse `branch-diff.sh`'s
*printed* `Base branch:` value rather than re-deriving or hardcoding one,
because the SKILL.md commands run in the orchestrating model's shell, which
has no access to the resolver's internal variable — only to what the script
printed.

## Module placement

**New file:**
- `lib/resolve-base.sh` — the shared resolver. Plugin root, not
  `skills/catchup/scripts/lib/` (PRD amendment 2026-07-09).

**Edited files:**
- `skills/catchup/scripts/branch-diff.sh` — sources the resolver, drops its
  own master-only `BASE` detection (lines 16-29 today) and its own
  `[ "$CURRENT" = "master" ]` skip check.
- `skills/catchup/scripts/github-state.sh` — sources the resolver, drops the
  three literal `master` uses: `UNRELEASED=$(git rev-list "$LATEST_TAG"..origin/master ...)`,
  the two `gh run list --branch master` calls (master-failures block and the
  `"$CURRENT_BRANCH" != "master"` guard for the branch-failures block).
- `skills/catchup/SKILL.md` — Phase 1's `# skip if on master` comment and
  `git log --oneline -20 master` line, Phase 2's heading and its two
  `git merge-base origin/master HEAD` uses, and the Error Handling table's
  three `master`-literal rows. See § Interfaces & contracts for the exact
  replacement text — all are prose/comments read by the orchestrating model,
  not executable by a shell, so "replacement" here means literal text edits
  to the Markdown, not a variable substitution.
- `tests/branch-diff.bats`, `tests/github-state.bats` — updated per the new
  behavior (§ Test strategy outline).
- `tests/README.md` — branch tables re-enumerated.
- `tests/helpers/stubs/gh`, `tests/fixtures/repo.json` — extended so the
  resolver's `gh` fallback tier is testable (§ Reuse inventory).
- `.github/workflows/ci.yml` — not edited by this PRD; `lib/*.sh` is not
  covered by the existing shellcheck glob (capsule-noted gap, PRD 00006
  owns packaging lint). Flagged here, not fixed here — out of scope.
- `CHANGELOG.md` — one `### Fixed` entry under `[Unreleased]`.

**New test file:**
- `tests/resolve-base.bats` — the resolver's own characterization tests.

## Interfaces & contracts

### `lib/resolve-base.sh`

Exports one function, `resolve_base_branch()`, which prints the resolved
branch name (no `origin/` prefix) to stdout via plain `echo`, and returns 0
always (the final fallback
`master` guarantees a return value; a function this specific never fails the
caller. `echo`'s own trailing newline is harmless here: every call site
captures the result via `$(...)` command substitution, which strips it):

```bash
resolve_base_branch() {
  local ref
  # Tier 1: the remote's reported default via the local HEAD symref.
  ref=$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null) && {
    echo "${ref#origin/}"
    return 0
  }
  # Tier 2: ask GitHub directly (covers a repo cloned without `origin/HEAD` set).
  if command -v gh >/dev/null 2>&1; then
    ref=$(gh repo view --json defaultBranchRef -q '.defaultBranchRef.name' 2>/dev/null) || ref=""
    if [ -n "$ref" ] && [ "$ref" != "null" ]; then
      echo "$ref"
      return 0
    fi
  fi
  # Tier 3: a remote-tracking ref exists even without origin/HEAD.
  if git rev-parse --verify -q origin/main >/dev/null; then
    echo "main"
    return 0
  fi
  if git rev-parse --verify -q origin/master >/dev/null; then
    echo "master"
    return 0
  fi
  # Tier 4: no remote at all — fall back to a local branch.
  if git rev-parse --verify -q refs/heads/main >/dev/null; then
    echo "main"
    return 0
  fi
  if git rev-parse --verify -q refs/heads/master >/dev/null; then
    echo "master"
    return 0
  fi
  # Tier 5: nothing resolved — the documented last resort.
  echo "master"
}
```

Five tiers, matching the PRD's resolver-contract fix from the 2026-12-10
backlog review (local-ref tier inserted before the final literal fallback).
`set -e` IS in effect for callers (both `branch-diff.sh` and
`github-state.sh` run under it), so every fallible call inside the function
is individually guarded with `if`/`&&`/`||` — a bare assignment whose RHS
can exit nonzero is never left unguarded (tier 1's `ref=$(...) && { ...; }`
and tier 2's `ref=$(...) 2>/dev/null) || ref=""` both follow this rule; the
`rev-parse --verify -q` calls in tiers 3-4 are themselves `if` conditions, so
they need no extra guard). The assignment being inside a command
substitution does **not** by itself exempt it from `-e` — a command
substitution's subshell inherits `errexit` from its parent when the
assignment itself is a plain statement; only being on the guarded side of
`if`/`&&`/`||` does. `BASE_BRANCH=$(resolve_base_branch)` at the call site
is safe only because `resolve_base_branch` itself always returns 0 (every
path through the function ends in an `echo` with no unguarded failing
command after it) — the caller's own assignment needs no extra guard as a
result, not because of subshell semantics.

**Sourcing mechanism — the one mechanism, not a placeholder with a fallback.**
Per the 2026-12-10 backlog review's `[00007] B` fix (identical defect, same
root cause) and the standing tooling rule that a script never uses
`${CLAUDE_PLUGIN_ROOT}` (it resolves only in `SKILL.md` prose and
`hooks.json`, never inside a script's own text — `~/.claude/rules/claude-tooling.md`
§ "Where the path placeholders resolve"), this design **supersedes the PRD's
Amendment text** ("referenced via `${CLAUDE_PLUGIN_ROOT}/lib/resolve-base.sh`,
with a `$(dirname "$0")`-relative fallback"): there is no placeholder attempt
and no fallback branch, because the placeholder path never executes. Both
scripts and the bats harness use the single `BASH_SOURCE`-relative form:

```bash
# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../lib" && pwd)/resolve-base.sh"
```

(`skills/catchup/scripts/` is three levels below the plugin root: `scripts/`
→ `catchup/` → `skills/` → root, hence `../../../lib`.) This resolves
correctly whether the script is invoked directly (`bash branch-diff.sh`) or
sourced by bats (`BASH_SOURCE[0]` still points at the real file path in both
cases, unlike `$0`, which bats can rewrite).

### `branch-diff.sh` changes

Replace lines 15-29 (the `CURRENT = "master"` skip check and the `BASE`
detection) with:

```bash
BASE_BRANCH=$(resolve_base_branch)

if git rev-parse --verify -q "origin/$BASE_BRANCH" >/dev/null; then
    BASE="origin/$BASE_BRANCH"
elif git rev-parse --verify -q "$BASE_BRANCH" >/dev/null; then
    BASE="$BASE_BRANCH"
else
    echo "ERROR: Cannot find $BASE_BRANCH branch"
    exit 1
fi

if [ "$CURRENT" = "$BASE_BRANCH" ]; then
    echo "SKIP: On base branch ($CURRENT), no branch diff needed"
    exit 0
fi
```

The skip check moves *after* resolution (it must compare against the
*resolved* name, not the literal `master`) but stays *before* the fetch and
diff logic, matching today's control flow. The `ERROR` message substitutes
the resolved name so a `main`-default repo with no `main` ref anywhere still
gets an accurate message, not a stale literal.

**Absorbed fixes already in the PRD's Phase 1 task list** (unrelated to
default-branch detection but touching the same lines, so implemented in the
same file edit): the merge-base guard
(`FORK_POINT=$(git merge-base "$BASE" HEAD) || { echo "ERROR: no merge base with $BASE" >&2; exit 1; }`)
and the fetch-status capture:

```bash
if [ "$BASE" = "origin/$BASE_BRANCH" ]; then
    echo "Fetching latest from ${BASE}..."
    if ! git fetch origin "$BASE_BRANCH" 2>/dev/null; then
        echo "WARN: fetch failed, base $BASE may be stale"
    fi
fi
```

No "Fetching latest" line and no fetch attempt when `$BASE` is local
(`$BASE_BRANCH` itself, no `origin/` prefix) — matches the PRD's no-remote
acceptance.

### `github-state.sh` changes

Source the resolver the same way, then:

```bash
BASE_BRANCH=$(resolve_base_branch)
```

Replace every literal `master` with `$BASE_BRANCH`:

- `UNRELEASED=$(git rev-list "$LATEST_TAG"..origin/master --count ...)` →
  `git rev-list "$LATEST_TAG".."origin/$BASE_BRANCH" --count ...` (falls back
  to the bare `$BASE_BRANCH` ref if `origin/$BASE_BRANCH` is unresolvable is
  **not** needed here: this whole block already runs inside a `LATEST_TAG`
  conditional that assumes a GitHub remote exists, same precondition as the
  rest of the script).
- `echo "Unreleased commits on master since $LATEST_TAG: $UNRELEASED"` →
  `echo "Unreleased commits on $BASE_BRANCH since $LATEST_TAG: $UNRELEASED"`.
- `gh run list --branch master ...` (master-failures block, `echo "--- master failures ---"`)
  → `gh run list --branch "$BASE_BRANCH" ...`, `echo "--- $BASE_BRANCH failures ---"`.
- `if [ "$CURRENT_BRANCH" != "master" ] && [ "$CURRENT_BRANCH" != "detached" ]`
  → `if [ "$CURRENT_BRANCH" != "$BASE_BRANCH" ] && [ "$CURRENT_BRANCH" != "detached" ]`.

No other lines in this file mention `master`.

### `catchup/SKILL.md` changes (prose, not shell)

This file is instructions the orchestrating model reads and executes as
individual Bash tool calls — it has no shared shell state with
`branch-diff.sh`, so "the base branch" must be threaded through as **prose
that tells the model to read `branch-diff.sh`'s own printed output**, not a
shell variable:

- Phase 1 comment: `"${CLAUDE_SKILL_DIR}/scripts/branch-diff.sh"   # skip if on master`
  → `# skip if on the repo's default branch` (the script itself now decides
  this; the comment is informational only).
- Phase 1's `**Recent master:**` heading and
  `git log --oneline -20 master` block → `**Recent default branch:**` and
  `git log --oneline -20 "$(bash "${CLAUDE_SKILL_DIR}/scripts/branch-diff.sh" 2>&1 | grep -m1 '^Base branch:' | awk '{print $NF}' || echo master)"`
  is too fragile for prose the model executes literally. Instead, instruct
  the model directly: *"Run `branch-diff.sh` first (Phase 1 above); take the
  **exact** value printed after `Base branch:` in its output — verbatim,
  including any `origin/` prefix it does or doesn't have — as `$BASE` for
  this and the Phase 2 commands below. Do not add or strip an `origin/`
  prefix yourself: `branch-diff.sh` already decided whether the base is a
  remote-tracking ref or a local one (a no-remote repo has no `origin/`
  prefix at all, and adding one would make the Phase 2 commands fail). If
  `branch-diff.sh` was skipped (SKIP output, no `Base branch:` line — meaning
  you're already on the default branch), use the current branch name as
  `$BASE`. If `branch-diff.sh` instead exits non-zero with `ERROR: Cannot
  find <name> branch` (no resolvable default anywhere), `$BASE` cannot be
  captured: skip both this Phase 1 log line and all of Phase 2 for this
  session, and note the gap in Phase 5's report, the same treatment as the
  Detached HEAD row below."* This is the one place prose must explain
  the data flow, because
  Success Metric 3 (grep finds no hardcoded `master`) applies to this file's
  command blocks too, including this one.
- Phase 2 heading: `## Phase 2: Branch context (feature branches only, skip on master)`
  → `## Phase 2: Branch context (feature branches only, skip on the default branch)`.
- Phase 2's two `git merge-base origin/master HEAD` →
  `git merge-base $BASE HEAD` (reusing the verbatim `$BASE` the model
  captured above — no re-added `origin/` prefix; prose explains this is a
  shell variable the model sets once from branch-diff.sh's output, then
  reuses in every subsequent command in this phase).
- Error Handling table, three rows:
  - `| On master, no capsule | ... |` → `| On the default branch, no capsule | ... |`
  - `| On master, capsule exists | ... |` → `| On the default branch, capsule exists | ... |`
  - `| No remote | Use local master as base for branch diff |` →
    `| No remote | Use the local default branch as base for branch diff |`
  - New row: `| branch-diff.sh exits with "ERROR: Cannot find ... branch" | Skip Phase 2, note the gap in Phase 5 |`

## Data flow

1. `branch-diff.sh` (or `github-state.sh`) sources `lib/resolve-base.sh` and
   calls `resolve_base_branch()`, which queries `git`/`gh` state in tier
   order and prints one branch name.
2. `branch-diff.sh` turns that name into a concrete ref (`origin/<name>` if
   it exists, else the bare local `<name>`) and either exits (skip/error) or
   proceeds to print `Base branch: <ref>` as part of its existing
   `=== Branch Info ===` block — this line already exists today; only its
   *value* changes from always-master to the resolved ref.
3. `github-state.sh` uses the resolved name directly as a `gh`/`git` query
   parameter; it never prints a "Base branch" line today and this PRD does
   not add one (out of scope — SKILL.md doesn't read github-state.sh's
   output for this value).
4. The orchestrating model (running `catchup/SKILL.md`) reads
   `branch-diff.sh`'s stdout, extracts the `Base branch:` value itself (model
   reasoning, not a script), and reuses it verbatim in the Phase 2 git
   commands it runs as separate Bash tool calls.

## Reuse inventory

- **`buvis/agent-skills/skills/brush/scripts/collect_facts.py:83-92`**
  (`detect_default_branch`) — found via `engram query --scope portfolio`.
  **Not reusable**: it's Python (this plugin is pure bash, shellcheck +
  bats), and its tier order differs from this PRD's contract (it checks the
  local `master` ref *before* `origin/HEAD`, so a repo with both a stale
  local `master` branch and a `main`-default remote would silently prefer
  `master` — exactly the bug this PRD fixes, inverted). Pattern noted, not
  ported.
- **`catchup-upstream/SKILL.md` "Determine the default branch" block**
  (`git remote show <remote> | grep 'HEAD branch'`) — a different problem
  (upstream remote's default, for a fork-sync workflow) solved with a pipe
  that PRD 00013 (backlog) is slated to replace with
  `gh repo view --json defaultBranchRef`. Same *tier 2* idea as this PRD's
  resolver, independently arrived at; not shared code today because the two
  skills resolve different remotes (`origin` here, an arbitrary upstream
  there) — not consolidated by this PRD, flagged for whoever picks up 00013
  to consider whether a shared `gh`-query helper is worth it then.
- **`skills/catchup/scripts/branch-diff.sh`'s own `FORK_POINT=$(git merge-base ...)`
  pattern** — reused directly for the resolver's command-substitution-in-a-subshell
  convention (`set -e` safety), not re-derived.
- Greps tried and empty, proving the search works (control: `rg -n master
  skills` returns many hits, so absence elsewhere is real): `rg -n
  'defaultBranchRef' skills lib 2>/dev/null` (none before this PRD — the
  `gh repo view` call this PRD adds is new), `rg -n 'resolve.base|resolve_base'
  skills lib 2>/dev/null` (none).

## Alternatives considered

1. **Smallest-diff: inline the five-tier check into `branch-diff.sh` only,
   duplicate it into `github-state.sh`.** Two copies, ~15 lines each. Works
   for this PRD alone. Rejected: 00007 (`prune-worktrees`) already commits in
   its own PRD text to consuming a shared resolver at the plugin root: a
   duplicated inline version here would force 00007 to either duplicate a
   third time or refactor this PRD's work. The extra size of the chosen
   design (one new file, one new test file) buys exactly that de-duplication
   for a cost already paid for by a sibling PRD's stated dependency.
2. **A single resolver script that both scripts call as a subprocess** (not
   `source`d) — `BASE=$("${PLUGIN_ROOT}/lib/resolve-base.sh")` with the file
   itself executable and self-running. Rejected: adds a subprocess fork per
   call for no benefit (the function form costs nothing extra and is what
   `source` + a plain function name gives for free), and loses the
   `set -e`-subshell safety the command-substitution-around-a-function
   pattern already relies on elsewhere in these scripts — a standalone
   executable's own `set -e` failures would need their own guard duplicated
   at the call site.
3. **Chosen: `lib/resolve-base.sh` sourced as a function, five tiers,
   `BASH_SOURCE`-relative path, no placeholder.** Matches the PRD's intent,
   matches the sibling PRD's stated dependency shape, matches the
   already-corrected tooling rule for cross-skill script sourcing.

## Risks & edge cases

- **`origin/HEAD` is often unset** on a freshly cloned or long-lived local
  repo (noted in the PRD's own Risks). Tiers 2-5 cover it; `git remote
  set-head origin -a` is never run by this code (would mutate the user's
  repo state uninvited).
- **The `gh` tier adds a network call on the fallback path only** — the fast
  path (tier 1, pure `git`) never touches the network, so the common case
  (an already-cloned repo with `origin/HEAD` set) has no added latency.
- **Two PRDs touch the same files** (00002, 00003 both edit
  `github-state.sh` and `catchup/SKILL.md` — PRD's own stated risk). This
  design's edits to `github-state.sh` are additive substitutions of literal
  `master` for `$BASE_BRANCH`; 00003's fail-loud marker work should land
  cleanly after, since neither touches the other's target lines directly
  (00003 wraps `gh` calls in status capture, this PRD only changes their
  arguments).
- **Likely next changes**: (1) PRD 00007 (`prune-worktrees`) sources this
  exact resolver for its own `--base` default — the `BASH_SOURCE`-relative
  path documented above is written to be copy-pasteable into a script three
  levels deep under a *different* skill directory (`skills/prune-worktrees/scripts/`
  is also three levels from root, so the same `../../../lib` relative path
  applies unchanged); (2) PRD 00013 may eventually want a shared `gh
  defaultBranchRef` helper between this resolver and
  `catchup-upstream`'s upstream-remote lookup — this design does not
  preempt that refactor, since the two solve different remotes today.
  Nothing in this design blocks either.
- **CI lint gap**: `.github/workflows/ci.yml`'s shellcheck glob does not cover
  `lib/*.sh` (confirmed: existing glob lists `skills/catchup/scripts/*.sh`,
  `skills/review-deps-prs/scripts/*.sh`, `dev/bin/release` only — the
  2026-12-10 backlog review already flagged this gap for PRD 00006, not
  00002). `lib/resolve-base.sh` ships *without* CI shellcheck coverage until
  00006 lands; local `shellcheck lib/resolve-base.sh` should still be run by
  hand before commit as a stopgap, but is not a task this PRD's acceptance
  criteria require.
- **Accepted risk, not fixed now**: if the `BASH_SOURCE`-relative `cd` in the
  sourcing line ever fails (e.g. a future relocation changes a script's
  depth below the plugin root), the command substitution yields an empty
  string and `source ""` errors with a generic "filename argument required"
  under `set -e`, rather than a clear "resolver not found" message. Not a
  risk today (depth is fixed and verified above), but PRD 00007 copies this
  exact line into a different skill directory — whoever implements that PRD
  should re-verify the `../../../lib` depth math for its own script's
  location, since a silent off-by-one here fails cryptically rather than
  loudly.

## Test strategy outline

**`tests/resolve-base.bats`** (new) — one `@test` per tier, each isolating
the tiers above it so only the target tier can fire:
- Tier 1 (`origin/HEAD` symref set) → `main`. Fixture: a bare "remote" repo
  created via `git init --bare`, cloned, with `origin/HEAD` pointing at
  `main` (`git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main`
  after `git clone`, or directly via `git clone` of a bare repo whose default
  branch is `main` — the usual `clone` already sets `origin/HEAD` for a
  reachable remote, so no stub needed).
- Tier 2 (`origin/HEAD` unset, `gh` stubbed to return `defaultBranchRef.name`)
  → the stubbed name. Uses `tests/helpers/stubs/gh`, extended: the existing
  `"repo view")` case already does `emit repo.json`, which today applies
  whatever `-q` query gh was given against that one fixture file — adding a
  `defaultBranchRef` key to `tests/fixtures/repo.json` (
  `{ "nameWithOwner": "buvis/claude-git-ferry", "defaultBranchRef": { "name": "main" } }`)
  is additive and does not change `nameWithOwner`-only queries elsewhere, so
  the existing github-state tests are unaffected. Unset `origin/HEAD` for
  this case via `git symbolic-ref -d refs/remotes/origin/HEAD` after cloning
  (or simply never create it in a fixture that has no real clone — use
  `git remote add origin <path>` without cloning, so no `origin/HEAD` symref
  exists at all).
- Tier 2 failure fallthrough (`gh` on `PATH` but failing — unauthenticated,
  offline, or not a GitHub repo — stubbed via `GH_STUB_EXIT=1` or similar;
  `origin/HEAD` unset; `origin/main` ref exists locally) → `main` (tier 3).
  This case exists specifically to prove the tier-2 `gh` failure is
  swallowed (`|| ref=""`) rather than propagated: without that guard the
  function — and the calling script, under `set -e` — would abort instead
  of falling through.
- Tier 3 (no `origin/HEAD`, no `gh` on `PATH`, `origin/main` ref exists
  locally via `git update-ref refs/remotes/origin/main <sha>`) → `main`.
  Tier 3 fallback (`origin/master` exists, `origin/main` does not) → `master`.
- Tier 4 (no remote refs at all, local `main` branch exists) → `main`
  (mirrors the PRD's explicit "no-remote fixture whose only branch is `main`"
  acceptance). Tier 4 fallback (local `master` exists, no local `main`) →
  `master`.
- Tier 5 (nothing resolves — no remote, only a branch named neither `main`
  nor `master`, e.g. `trunk`) → `master` (the documented last resort).
- **Precedence case**: a fixture with *competing* signals present at once —
  `origin/HEAD` symref set to `main` (tier 1) AND a local branch literally
  named `master` also present (tier 4) — asserts tier 1's `main` wins. Every
  other case above isolates its target tier so only it can fire; this one
  exists specifically to catch a future reordering/duplication bug in
  `resolve-base.sh` (the exact class of bug the rejected
  `collect_facts.py` pattern has, per § Reuse inventory).

**`tests/branch-diff.bats`** (updated) — re-target the existing
`master`-literal tests at the resolved name:
- `"branch-diff: on master prints SKIP and exits 0"` stays as-is (default
  fixture repo still has `master` as its only branch — tier 5/4 resolves to
  `master`, so the skip message is unchanged).
- New: `"branch-diff: on main-default repo's main branch prints SKIP"` —
  rename the repo's branch to `main`, confirm `SKIP: On base branch (main), ...`.
- `"branch-diff: missing master base exits 1 with ERROR"` → rename to assert
  the resolved-name-aware message: with no remote and only `master` deleted
  and no other local branch, expect `ERROR: Cannot find master branch` (tier
  5 still resolves `master` as the literal fallback name even though no ref
  by that name exists — this is intentional: the resolver's job is to name
  the *expected* default, not to confirm it exists; `branch-diff.sh` itself
  performs the existence check and produces the ERROR).
- New: `"branch-diff: main-default feature branch produces a diff"` — rename
  `master`→`main`, create a feature branch, assert the diff sections appear
  (PRD's explicit happy-path scenario).
- New (absorbed fixes, already in PRD Phase 1 tasks): a merge-base-guard
  case (unrelated-history fixture → exit 1 with the ERROR line) and two
  fetch-status cases (dead-remote WARN, no-remote no-"Fetching latest"-line).

**`tests/github-state.bats`** (updated) — re-target the three
`master`-literal assertions (`"--- master failures ---"` section header, the
`master`-branch guard test, the unreleased-count message) to use a
main-default fixture repo for at least one new case each, keeping the
existing master-default cases as regression coverage (PRD's "zero behavior
change on master-default repos" success metric).

**`tests/README.md`** — re-enumerate the branch-coverage tables for all
three touched scripts plus the new resolver file.

## Review log

Dispatch 1 (fresh Claude subagent) findings:
- blocker: tier 2's `gh repo view` command substitution was unguarded,
  so a `gh` failure (unauthenticated/offline/non-GitHub-repo) would abort
  the whole caller script under `set -e` instead of falling through to
  tier 3 — fixed: `|| ref=""` guard added.
- blocker: SKILL.md Phase 2 prose re-added a hardcoded `origin/` prefix to
  the captured `$BASE`, breaking the no-remote case (no `origin` remote to
  prefix) — fixed: prose now says to use the printed value verbatim, and
  the `git merge-base` commands use `$BASE` with no re-added prefix.
- non-blocker: the doc's stated rationale for `set -e` safety (command
  substitution exempts a subshell) was factually wrong — fixed: corrected
  to "guarded by if/&&/|| at each fallible call site".
- non-blocker: no test case covered the tier-2-failure fallthrough, so the
  first blocker above would have shipped untested — fixed: added a
  resolve-base.bats case for it (§ Test strategy outline).

dispatch 1 (claude): cardinal-sin 0, blocker 2, non-blocker 2, question 0

Dispatch 2 (mandatory cross-model slot; codex itself failed to start —
`sandbox-exec: sandbox_apply: Operation not permitted` at session startup,
a sandbox/environment failure, not a design defect — degraded to a fresh
Claude subagent per the skill's Claude-fallback rule) findings:
- blocker: the new SKILL.md Phase 2 prose covered only two of
  `branch-diff.sh`'s three outcomes (`Base branch:` printed, or `SKIP`) and
  left `$BASE` undefined for the third (`ERROR: Cannot find <name> branch`,
  an outcome the design's own test plan still exercises) — fixed: prose now
  tells the model to skip Phase 2 and note the gap in Phase 5 on that
  outcome, matching the Detached HEAD row's treatment; added a matching
  Error Handling table row.
- non-blocker: the resolver's tier tests each isolated their own tier, with
  no case proving tier *precedence* when signals conflict — fixed: added a
  competing-signals test case (tier 1 vs. tier 4) to `resolve-base.bats`.
- non-blocker: the doc incorrectly claimed `echo` adds no trailing newline
  — fixed: corrected to say the newline is harmless because every caller
  strips it via `$(...)`.
- question: a future `BASH_SOURCE`-relative `cd` failure (e.g. a relocated
  script with different depth) would fail cryptically rather than loudly —
  recorded as an accepted risk in § Risks & edge cases, not fixed now;
  flagged for whoever implements PRD 00007's copy of this sourcing line.

dispatch 2 (claude-fallback): cardinal-sin 0, blocker 1, non-blocker 2, question 1

Dispatch 3 (conditional verification pass, required because dispatch 2 found
a blocker; codex still unavailable at session startup — same sandbox
failure as dispatch 2 — degraded to a fresh Claude subagent per the skill's
Claude-fallback rule) findings: verified all three prior blockers' fixes
hold as written, and found one new gap the dispatch-2 fix introduced:
- blocker: the dispatch-2 ERROR-outcome fallback told the model to skip
  Phase 2, but the same paragraph also feeds the captured `$BASE` into the
  Phase 1 "Recent default branch" `git log` line — the fix never told the
  model to skip that line too, so on the ERROR outcome `git log --oneline
  -20 ""` would still run with `$BASE` undefined before Phase 2's skip
  logic was ever reached — fixed: the ERROR-outcome sentence now covers
  both the Phase 1 log line and all of Phase 2.

No cardinal sins found at any dispatch. No open cardinal sins or blockers
remain after dispatch 3.

dispatch 3 (claude-fallback): cardinal-sin 0, blocker 1, non-blocker 0, question 0
