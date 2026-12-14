# Design: Prune worktrees safely via deterministic lifecycle states

## Architecture fit

git-ferry is a skills-only plugin (per the project capsule's Architecture
Decisions): each capability is `SKILL.md` + optional `scripts/` + optional
`references/`, with deterministic work living in bash scripts, not skill
prose. This PRD adds a seventh skill, `skills/prune-worktrees/`, following
the same shape as `skills/catchup/` and `skills/watch-ci/`: one pure,
read-only bash script that emits facts, and a `SKILL.md` that drives a
present-confirm-execute workflow around it. The script consumes the shared
`lib/resolve-base.sh` resolver (PRD 00002, already merged to master) for its
`--base` default, per the project's "never hardcode `master`" invariant and
the PRD's own Dependency Graph sequencing note.

## Module placement

New files only — no existing file is edited except the two integration
touchpoints the PRD's Repository Structure table marks `(EDIT)`:

- `skills/prune-worktrees/SKILL.md` — NEW
- `skills/prune-worktrees/scripts/list-worktree-states.sh` — NEW
- `tests/list-worktree-states.bats` — NEW
- `tests/helpers/worktree-fixtures.bash` — NEW
- `CHANGELOG.md` — EDIT (one `### Added` entry)

## Interfaces & contracts

### `skills/prune-worktrees/scripts/list-worktree-states.sh`

CLI:

```
list-worktree-states.sh [--base <branch>] [--orphans] [--stale-days <n>]
```

- `--base <branch>`: override the base branch. Default: `resolve_base_branch`
  from `lib/resolve-base.sh` (sourced the same way `branch-diff.sh` does:
  `source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../lib" && pwd)/resolve-base.sh"`
  — never `${CLAUDE_PLUGIN_ROOT}`/`${CLAUDE_SKILL_DIR}`, per
  `rules/claude-tooling.md`: scripts locate siblings from `$0`, not a
  placeholder).
- `--orphans`: switch to orphan-branch-listing mode (see below) instead of
  the worktree table. Mutually exclusive output shape, not an additional
  section — the PRD's Feature description calls it "a separate `--orphans`
  mode or trailing section"; this design picks the separate-mode form because
  it keeps each invocation's stdout schema fixed (one TSV shape per call),
  which is what the bats assertions and the skill's two call sites each want
  without string-splitting a combined blob.
- `--stale-days <n>`: override the stale threshold. Default: the
  `GIT_FERRY_WORKTREE_STALE_DAYS` environment variable if set, else `14`
  (env var name fixed by the PRD's Inputs section).
- Exit codes: `0` on success (TSV on stdout, even when the result set is
  empty — zero data rows, not zero exit-with-message). `1` with a message on
  stderr and no stdout when not run inside a git repository (`git worktree
  list --porcelain` exits non-zero) — this is the PRD's Error case. No other
  non-zero exit path exists: the script's own git calls either succeed or are
  guarded (see Data flow for the conflict-prediction degrade path, which is
  not an error, and for the `prunable` directory-missing path, which is a
  per-row state, not a script-level error).
- `git worktree list --porcelain` annotates an entry `prunable` when its
  directory was removed outside git (e.g. a manual `rm -rf` instead of
  `git worktree remove`) — the entry still has a branch/HEAD, but no
  filesystem path to run `status`/`log` against. This is checked **before**
  row 1 of the decision table (a `prunable` entry is never `main`, since
  `git worktree list --porcelain` never marks the primary worktree
  `prunable`): a `prunable` entry emits `state=prunable`, `gc_safe=no`,
  `reason=directory-missing`, with `ahead`/`behind`/`dirty`/
  `last_commit_date` left empty (no directory to query) — never shelling
  `git -C <path> ...` into a path the porcelain output already said does
  not exist. This keeps the decision table's own seven rows exactly as the
  PRD specifies (a `prunable` tree was never going to be `gc_safe=yes`
  regardless of its would-be state, so the extra check costs nothing further
  down).

**Worktree-table mode output** (default, one TSV header row + one row per
worktree, tab-separated, columns in this exact order):

```
path	branch	state	ahead	behind	dirty	last_commit_date	gc_safe	reason
```

- `path`: absolute worktree path, verbatim from `git worktree list
  --porcelain`'s `worktree` line.
- `branch`: short branch name (no `refs/heads/` prefix), or the literal
  string `(detached)` when the porcelain output has a `detached` line for
  that entry.
- `state`: one of `main`, `detached`, `dirty`, `merged`, `conflict`, `stale`,
  `merge-ready` — exactly the PRD's decision table, first matching row wins,
  later rows never checked.
- `ahead`, `behind`: integers from `git rev-list --left-right --count
  <base>...<tip>` (`<tip>` = the worktree's branch tip, or its current
  `HEAD` commit for a detached entry) — `behind	ahead` is the command's
  natural output order, so the script prints them swapped into this header's
  `ahead	behind` order. Both are empty string (not `0`) for the `main` and
  `detached` rows, since "ahead/behind of base" is not a meaningful fact for
  the primary tree or a detached checkout — the row never reaches the
  rev-list call for those two states (see Data flow).
- `dirty`: `yes` or `no`, from `git -C <path> status --porcelain` being
  non-empty or empty.
- `last_commit_date`: ISO 8601 date (`git -C <path> log -1
  --format=%cI <tip>`), empty for `main` when `main` is also the ahead==0
  base tip with no distinct last commit beyond base's own HEAD — in practice
  always populated, since every worktree has at least one commit.
- `gc_safe`: `yes` only for `state=merged`; `no` for every other state —
  fixed by the PRD's Safe GC planning feature, not derived per-row logic
  beyond "is state merged".
- `reason`: exactly the decision table's reason string for the matched row;
  for `merge-ready` specifically either `unmerged-commits` or
  `conflict-prediction-unavailable` depending on the git-version branch
  below.

**Orphan mode output** (`--orphans`, one TSV header row + one row per
candidate branch):

```
branch	last_commit_date
```

- Source: `git branch --merged <base>`, intersected with "no worktree has
  this branch checked out" (cross-reference against the same `git worktree
  list --porcelain` parse), and excluding `<base>` itself. `last_commit_date`
  is `git log -1 --format=%cI <branch>`.
- This mode does not print `gc_safe`/`reason` columns — the PRD's Orphan
  Branch Listing feature defines only "branch, last_commit_date" as the
  candidate signal; deletion safety for a branch is "merged into base and no
  worktree holds it", which membership in this list already proves, so there
  is no second safety axis to report per row (unlike the worktree table,
  where multiple non-`merged` states all mean "not safe" for different
  reasons that are worth distinguishing).

### Decision table (verbatim from the PRD, the single source of truth for `state`/`gc_safe`/`reason`)

| order | state | condition | gc_safe | reason |
|---|---|---|---|---|
| 1 | `main` | tree is the primary worktree (first entry of the porcelain list) | no | `primary-worktree` |
| 2 | `detached` | no branch line (porcelain `detached`) | no | `detached-head` |
| 3 | `dirty` | `git -C <path> status --porcelain` non-empty | no | `uncommitted-changes` |
| 4 | `merged` | ahead == 0 AND `git merge-base --is-ancestor <tip> <base>` exits 0 | yes | `merged-into-base` |
| 5 | `conflict` | ahead > 0 AND merge-tree predicts a conflict | no | `predicted-conflict` |
| 6 | `stale` | ahead > 0 AND last commit older than stale-days | no | `unmerged-commits-stale` |
| 7 | `merge-ready` | any other ahead > 0 | no | `unmerged-commits` (`conflict-prediction-unavailable` on git < 2.38) |

### Git version gate for conflict prediction

`GIT_VERSION_SUPPORTS_MERGE_TREE`: computed once at script start via
`git --version` parsed as `major.minor`, compared against `2.38`
lexicographically on the two integers (not a string compare, which would
misorder e.g. `2.9` vs `2.38`), **unless the environment variable
`GIT_FERRY_FORCE_NO_MERGE_TREE` is set (to any non-empty value)**, in which
case the gate is forced false regardless of the installed git version. This
override exists solely so bats can exercise the fallback branch
deterministically on a CI runner whose git is always >= 2.38 (the PRD's own
Risks row requires "bats covers the fallback", which is otherwise
unreachable on modern runners). When false (either because of the real
version check or the override), row 5 (`conflict`) is never checked for any
tree — every ahead>0, non-stale tree falls through to row 7 with reason
`conflict-prediction-unavailable`.

### `tests/helpers/worktree-fixtures.bash`

Exports one function, `build_worktree_fixtures`, called from each bats
test's own `setup()` (alongside the existing `tests/helpers/common.bash`
`setup()`/`teardown()`/`make_stub_path`, not replacing them — this file adds
a fixture builder, it does not touch the temp-dir/git-init/PATH-stub
machinery `common.bash` already owns). It builds, inside `$TEST_TEMP_DIR`:

- the primary worktree on `master` (state `main`),
- a worktree on a branch with no new commits (state `merged`),
- a worktree on a branch ahead of base editing a *different* file (state
  `merge-ready`, no conflict),
- a worktree on a branch ahead of base editing the *same line* base also
  changed after the branch point (state `conflict` on git >= 2.38),
- a worktree on a branch ahead of base, backdated via `GIT_COMMITTER_DATE`/
  `GIT_AUTHOR_DATE` beyond the default 14-day threshold (state `stale`),
  authored so its content does not conflict with base (isolates the
  stale-vs-conflict row ordering: row 5 before row 6 only matters when both
  conditions could apply, so this fixture deliberately keeps them
  independent — the PRD's own "stale tree with 3 unmerged commits and no
  predicted conflict" test strategy row),
- a worktree checked out at a detached commit (`git worktree add --detach`,
  state `detached`),
- a worktree with an uncommitted change on disk (state `dirty`),
- one more branch, fully merged into base, with **no worktree** (the orphan
  candidate for `--orphans`).

That is eight constructs for seven worktree states plus one orphan branch —
the PRD's Phase 0 task says "a repo whose worktrees reproduce all seven
states"; the orphan branch is the eighth construct the Orphan listing task
(Phase 1) needs from the same helper, built in the same call so both bats
files share one fixture repo.

## Data flow

1. `list-worktree-states.sh` parses `git worktree list --porcelain` once into
   an in-memory list of `{path, branch|detached, is_primary, prunable}`
   records (first record = primary, matching row 1's "first entry" rule;
   `prunable` = true when the entry carries a porcelain `prunable` line).
2. Default mode, before any decision-table row: any record with
   `prunable=true` emits `state=prunable`, `gc_safe=no`,
   `reason=directory-missing`, and the remaining columns empty, then moves
   to the next record — no `git -C <path> ...` call is ever made for it.
3. `--orphans` mode: compute `git branch --merged <base>`, subtract branches
   present in the parsed worktree list, subtract `<base>` itself, emit TSV,
   exit 0. This path never touches rows 1-7 (including the `prunable` check
   in step 2, which applies to default-mode output only).
4. Default mode, per non-`prunable` worktree record in porcelain order:
   - row 1 (`main`): if `is_primary`, emit `main` immediately, no further
     git calls for ahead/behind/dirty/conflict on this row (those fields are
     left empty per the column spec above) — `dirty` is still computed,
     since "is the primary tree dirty" is informative and cheap, but
     ahead/behind/conflict checks are skipped because "ahead of base" is
     meaningless when the tree likely *is* on base.
   - row 2 (`detached`): if no branch line, emit `detached`, compute `dirty`
     and `last_commit_date` (from `HEAD`), leave ahead/behind empty, no
     merge-base/conflict calls.
   - row 3 (`dirty`): `git -C <path> status --porcelain` non-empty → emit
     `dirty` with `ahead`/`behind` computed (still informative) but no
     merge-base/conflict calls — dirty already wins gc_safe=no, so the
     conflict prediction's cost is skipped.
   - row 4 (`merged`): compute ahead/behind via `rev-list --left-right
     --count <base>...<tip>`; if `ahead == 0` AND `merge-base
     --is-ancestor <tip> <base>` exits 0 → emit `merged`.
   - row 5 (`conflict`): if `ahead > 0` AND
     `GIT_VERSION_SUPPORTS_MERGE_TREE` AND `git merge-tree --write-tree
     <base> <tip>` exits non-zero (or prints a conflict marker per its own
     contract — see Risks) → emit `conflict`.
   - row 6 (`stale`): if `ahead > 0` AND `last_commit_date` is older than
     `stale-days` → emit `stale`.
   - row 7 (`merge-ready`): any remaining ahead > 0 tree → emit
     `merge-ready`, reason `unmerged-commits` or
     `conflict-prediction-unavailable` per the version gate.
5. Each row's `gc_safe`/`reason` are a pure function of `state` (the decision
   table's two trailing columns, plus the `prunable` row from step 2) — no
   additional git calls.

`git merge-tree --write-tree` is read-only: it does not touch the working
tree or any ref, exits non-zero on conflict (git >= 2.38 documented
behavior), and the script never pipes its stdout anywhere but a conflict
check — no `--write-tree`-produced commit object is ever referenced further,
so nothing leaks into the repo's object store in a way that matters (git GC
reclaims unreferenced objects normally).

## Reuse inventory

- `lib/resolve-base.sh` (`resolve_base_branch`) — reused verbatim for the
  `--base` default, sourced the same way `skills/catchup/scripts/
  branch-diff.sh:8` does. This is the PRD's own named dependency, confirmed
  present and already merged (git log shows PRD 00002 commits through
  `e1d4b3c..2e5e460`, and `lib/resolve-base.sh` exists on disk at HEAD).
- `tests/helpers/common.bash` (`setup`/`teardown`/`make_stub_path`) — reused
  unmodified by the new bats file; `worktree-fixtures.bash` is an additional
  helper file, not a replacement.
- No existing script does worktree enumeration, branch merge-state
  classification, or conflict prediction. Greps tried (verb and noun
  synonyms, both confirmed working via a control term before concluding
  absence):
  - `rg -il worktree` (noun) — only prose/doc hits (SKILL.md mentions,
    capsule, this PRD, dispatch-metrics ledger lines), no script.
  - `rg -il "merge-base|merge-tree|is-ancestor"` (verb/mechanism) — no hits
    outside this PRD's own text.
  - `rg -il "gc_safe|orphan.*branch|prune"` (feature-specific nouns) — no
    hits outside this PRD's own text.
  - Control term `rg -il resolve-base` — hit `branch-diff.sh` and
    `github-state.sh` as expected, proving the search tooling itself works
    and the worktree-related misses above are genuine absence, not a broken
    query.
- `skills/watch-ci/scripts/watch-run.sh` and `skills/review-deps-prs/scripts/
  list-dep-prs.sh` were read for script-style convention (shebang, `set -e`/
  `set -euo pipefail`, local-var helper functions, TSV/stdout contract) —
  no logic reused, since neither does worktree work; this script follows
  `branch-diff.sh`'s plainer `#!/bin/bash` + `set -e` style (no `gh`
  dependency, so `watch-run.sh`'s stricter `pipefail` is not needed here
  either, though pipefail costs nothing and this design adopts it anyway
  for the same reason `common.bash`-style scripts default defensively).

## Alternatives considered

1. **Single TSV with a trailing `--orphans` section appended to the same
   stdout stream**, selectable instead of exclusive. Smallest-diff version:
   one invocation, one stdout, orphan rows after a blank-line separator.
   Rejected as the primary design because it forces every caller (bats and
   the skill) to split stdout on a marker before parsing either half, and
   the PRD's own TSV contract (`path branch state ahead behind dirty
   last_commit_date gc_safe reason`) has no column shape in common with
   orphan rows (`branch last_commit_date`) — concatenating two different
   TSV schemas into one stream is the kind of implicit coupling the fixed
   `--orphans` mode avoids. Chosen design pays one extra `--orphans` flag
   and one extra script invocation from the skill in exchange for two clean,
   independently parseable schemas.
2. **Shell out to a separate `list-orphan-branches.sh` script** instead of a
   mode flag on the same script. Rejected: the PRD's Repository Structure
   table names exactly one new script
   (`list-worktree-states.sh`), and orphan detection needs the same parsed
   worktree list (to exclude checked-out branches) that the main pass
   already builds — a second script would re-parse `git worktree list
   --porcelain` redundantly or need its own IPC with the first, for no
   benefit.
3. **Python instead of bash** for the classification logic (more comfortable
   string/date handling, easier TSV emission). Rejected: violates the
   project's Key Invariant "helper scripts are pure shell, offline-testable"
   and the existing `skills/**/scripts/` convention (all six current scripts
   are bash); introducing the one Python script in a bash-only plugin would
   also need its own interpreter-availability guard with no comparable
   precedent in this repo.

Chosen design (one script, `--orphans` as a mode switch, decision table as a
literal if/elif cascade in porcelain-parse order) is the smallest version
that keeps the PRD's two output schemas honest and independently testable.

## Risks & edge cases

- **`git merge-tree --write-tree`'s exact conflict signal varies by git
  minor version** (some versions exit non-zero on conflict, others exit 0
  and print a `<<<<<<<` style path in a structured section of stdout).
  Mitigation: treat non-zero exit as conflict (documented since 2.38 as the
  authoritative signal for `--write-tree` with no `-z`/merge-strategy
  flags); the bats suite pins against the CI matrix's actual git version
  (ubuntu/macos, per `.github/workflows/ci.yml`) rather than asserting a
  specific stdout shape, so a future git minor-version change in exit
  semantics would be caught by a real fixture going red, not silently
  misclassified forever.
- **Backdating commit dates in fixtures (`stale` state) is git-version- and
  timezone-sensitive** (the PRD's own named risk). Mitigation: set both
  `GIT_AUTHOR_DATE` and `GIT_COMMITTER_DATE` to a fixed ISO 8601 UTC
  instant far enough in the past (`stale-days` default 14 → use 30+ days
  back) rather than a relative "N days ago" shell computation, and assert
  on the *state* column (`stale`), never on the literal
  `last_commit_date` string — committer-date formatting differs across git
  versions in ways the state classification does not care about.
- **Next likely change 1**: a `prune-worktrees` skill invocation flag to
  auto-confirm removals for CI/cron use (no interactive confirmation). This
  design's present-confirm-execute split (script computes facts, SKILL.md
  owns confirmation) already isolates that from the script — the script
  never needs to change, only the skill's confirmation step would.
- **Next likely change 2**: classifying worktrees across multiple base
  branches in one pass (e.g. a repo migrating `master` → `main` mid-flight).
  The current single `--base` flag assumes one base per invocation; boxed in
  by that assumption, a multi-base need would require either multiple
  invocations (works today, just slower) or a new `--base` list form (would
  need the TSV to grow a `base` column) — not blocked, but not free either.
- **Next likely change 3**: surfacing the orphan list and the gc-safe
  worktree list together as one combined cleanup report. Alternative 1
  above shows why that is deliberately not done inside the script; a
  wrapper (skill-level, or a third script) composing both TSVs is the
  natural extension point, and nothing in this design prevents it.
- **`prunable` is an eighth, pre-table state not named in the PRD's seven-
  state enum** (added during design review to close a blocker: a worktree
  whose directory was deleted outside git). This is an intentional,
  reviewer-verified extension beyond the PRD's literal Success Metrics
  wording, not scope drift — a `prunable` tree was never going to be
  `gc_safe=yes` under any of the PRD's seven states either, so the extension
  adds a distinguishable reason (`directory-missing`) for a case the PRD's
  table would otherwise have no row to assign, rather than changing any of
  the seven's semantics. Flagged here so a blind-spec reviewer does not
  mistake it for drift.
- Removal commands (`git worktree remove`, `git branch -d`) live entirely in
  `SKILL.md`, never in the read-only script — this design does not change
  that boundary, so no cardinal-sin-class "no rollback plan" concern applies
  to the script itself; the skill-level safety rules (never `--force`, never
  `-D`) are a SKILL.md authoring concern, not this script's contract, and
  are listed here only so the planner does not re-derive them.

## Test strategy outline

- `tests/helpers/worktree-fixtures.bash`: one bats test asserting the helper
  builds a repo with all eight constructs present (7 worktree states + 1
  orphan branch) without error, as its own first test case before any
  classification assertion depends on it.
- Per-state classification (one bats case per state): run
  `list-worktree-states.sh`, assert the TSV row for that fixture's path has
  the expected `state`, and for `conflict`/`merge-ready` specifically assert
  the git-version-gated reason (`predicted-conflict` vs
  `unmerged-commits`/`conflict-prediction-unavailable`) matches the CI
  runner's actual git version rather than a hardcoded expectation.
- `gc_safe`/`reason` columns: assert `merged` fixture → `gc_safe=yes`,
  every other fixture → `gc_safe=no` with its row's exact reason string.
- `--orphans`: assert the merged-no-worktree branch is listed, `<base>` is
  not, and any branch backing a worktree (including the `merged` worktree's
  own branch) is not.
- Error case: run the script from a non-git directory (a fresh `mktemp -d`
  outside `$TEST_TEMP_DIR`'s git repo), assert non-zero exit, stderr message,
  empty stdout.
- Decision-table ordering: a fixture that is simultaneously dirty AND would
  otherwise classify as `merged` (uncommitted change on a branch with
  ahead==0) must classify `dirty`, proving row 3 is checked before row 4.

## Review log

- non-blocker: `last_commit_date`'s spec for the `main` row reads as
  self-contradictory ("empty for main when..." vs "in practice always
  populated"). Not fixed now — recorded for the implementor: always populate
  from `HEAD`'s commit date; delete the conditional-empty clause when
  writing the script.
- non-blocker: decision-table row 4's `merge-base --is-ancestor` check looks
  redundant given `ahead==0` from the same `rev-list --left-right --count`
  call already implies ancestry. Kept as defensive redundancy against a
  future refactor of the ahead/behind computation; not removed now.
- question: orphan-mode exclusion only named "no worktree holds it" (per the
  PRD literally) — whether a branch merged into base but referenced by some
  other non-worktree ref should also be excluded is unresolved; implementor
  should match the PRD's literal criterion unless testing surfaces a need.
- non-blocker: no explicit up-front validation that `--base`/the resolved
  default branch names a real ref; an invalid base would cascade into
  every row's `rev-list`/`merge-base`/`branch --merged` call rather than
  failing once with a clear message. Not fixed now — recorded for the
  implementor: validate `<base>` resolves (`git rev-parse --verify -q
  refs/heads/<base>` or the `origin/<base>` remote-tracking form) once at
  script start, same exit-1/stderr contract as the not-a-git-repo case.
- question: locked worktrees (`git worktree list --porcelain`'s `locked`
  annotation) are not addressed — a locked `merged` tree would still get
  `gc_safe=yes` under the table as designed, relying on `git worktree
  remove` itself to refuse at execution time (the SKILL.md's safety net,
  not the script's). Left as-is: the script's job is classification, not
  removal, and `git worktree remove` already refuses a locked tree without
  `--force`; the SKILL.md's closing-report wording should account for "git
  itself refused a gc_safe=yes removal" as a possible outcome, not assume
  every confirmed removal always succeeds.
- non-blocker: the `prunable` fix (closing dispatch-2's blocker) has no
  fixture or bats case of its own in the Test strategy outline. Not fixed in
  this doc now — recorded for the planner/implementor: add a ninth fixture
  (worktree added then its directory `rm -rf`'d, leaving the porcelain
  `prunable` annotation) and a bats case asserting
  `state=prunable`/`gc_safe=no`/`reason=directory-missing` with other
  columns empty, plus a case proving the script does not error on a
  fixture repo containing one.
- dispatch 1 (claude): cardinal-sin 0, blocker 1, non-blocker 2, question 1
- dispatch 2 (claude-fallback): cardinal-sin 0, blocker 1, non-blocker 1, question 1
- dispatch 3 (claude-fallback): cardinal-sin 0, blocker 0, non-blocker 1, question 1
