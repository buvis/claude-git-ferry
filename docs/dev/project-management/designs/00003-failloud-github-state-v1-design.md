# Design: Fail-Loud GitHub State Reporting

## Architecture fit

`skills/catchup/scripts/github-state.sh` is one of the five tested pure-shell
helpers under `skills/catchup/scripts/` (capsule § Component Boundaries). It is
a deterministic data-gathering script invoked by `skills/catchup/SKILL.md`
Phase 1 — the skill prose never runs `gh`/`git` itself, per the
"deterministic work lives in bash scripts, not skill prose" architecture
decision. This PRD stays inside that boundary: all behavior changes land in
the script; `SKILL.md` only gains instructions to *read* the script's new
gap summary. It builds on PRD 00002's `lib/resolve-base.sh` (already merged,
commit range `af66a28..2e5e460`), which this script already sources — nothing
here touches base-branch resolution.

## Module placement

Edits only, no new files:

- `skills/catchup/scripts/github-state.sh` — rework per-section error
  handling, the label filter, and the pipe-defeated log guards.
- `skills/catchup/SKILL.md` — Phase 5 gains a gap-surfacing instruction;
  the error-handling table gains a row.
- `tests/github-state.bats` — extend (11 existing tests; add failure-marker,
  empty-vs-failure, label-dedup, gap-summary, and auth-message tests).
- `tests/helpers/stubs/gh` — add the `GH_STUB_AUTH_MSG` knob.
- `tests/README.md` — re-enumerate the branch table for this script
  (capsule invariant: tables must be re-enumerated whenever script branches
  change).
- `CHANGELOG.md` — one `Fixed` entry under `[Unreleased]`.

## Interfaces & contracts

### Marker convention (header comment in `github-state.sh`)

Add a header comment block directly below the existing top-of-file comment
(after line 4, before `set -e`):

```bash
# Output conventions (PRD 00003):
#   - A section with no failure prints its normal content, or the literal
#     string "(none)" when the query legitimately returned nothing.
#   - A section whose underlying gh/git call failed prints exactly:
#       (unavailable: <what> failed)
#     where <what> is a short noun phrase naming the failed call (e.g.
#     "issue list", "pr list", "release list", "run list", "log fetch").
#     It never prints "(none)" on failure.
#   - Every failure marker also appends one line to the GAPS array, so the
#     trailing "=== Gaps ===" section lists every section that failed, or
#     "(none)" when nothing failed.
```

### Shared helper: explicit status capture

Introduce one helper function near the top of the script, after the
`resolve_base_branch` source line:

```bash
GAPS=()

# Runs the command given as "$1" (a single pre-assembled command STRING, used
# only with fixed literal text this script writes — never with a value that
# embeds external/env-derived text, since it goes through eval) with stdout
# captured; prints it on success, else prints the fail marker
# ("(unavailable: $2 failed)"), appends "$2" to GAPS, and returns 1. $2 is
# the <what> noun phrase for the marker.
#
# set -e note: a bare `output=$(eval "$1")` assignment is NOT exempt from
# errexit (only a command inside an if/while condition or a &&/|| list is),
# so a failing call would kill the whole script before `status=$?` ever
# runs — exactly the single-section-abort bug this helper exists to avoid.
# The `|| status=$?` below is what makes the failure path a tested,
# errexit-exempt `||` list instead of a bare assignment.
run_or_gap() {
    local output status=0
    output=$(eval "$1") || status=$?
    if [ "$status" -ne 0 ]; then
        echo "(unavailable: $2 failed)"
        GAPS+=("$2")
        return 1
    fi
    if [ -z "$output" ]; then
        echo "(none)"
    else
        echo "$output"
    fi
    return 0
}
```

**Calling convention (mandatory): every call site invokes `run_or_gap` as
`run_or_gap "<cmd-string>" "<what>" || :`, never wrapped in `$(...)` or a
pipeline.** Two separate requirements, both necessary:

1. **Never capture its output.** `run_or_gap` already `echo`s its own
   result straight to the script's stdout — that IS the section's printed
   output — so callers never do `SECTION=$(run_or_gap ...)`. A caller that
   did would run `run_or_gap` in a subshell, where its `GAPS+=(...)`
   mutates a copy that vanishes when the subshell exits, silently
   dropping the gap from the trailing summary.
2. **Always append `|| :` (a no-op true).** `run_or_gap` intentionally
   `return`s 1 on failure so its own `if [ "$status" -ne 0 ]` branch is
   reachable — but that same `return 1`, left unguarded, is itself a
   failing simple command under `set -e`: the bare statement
   `run_or_gap "cmd" "what"` aborts the whole script exactly like the
   bare `var=$(...)` bug this design otherwise fixes everywhere else.
   `|| :` absorbs that nonzero status in the main shell (not a subshell,
   so `GAPS` is unaffected) without needing an `if` around every call.

Every `run_or_gap` call site in this script is therefore exactly
`run_or_gap "<cmd-string>" "<what>" || :` on its own line. There is
nothing left to check after it — the function already printed the right
thing and recorded the gap; `|| :` exists solely to keep `set -e` from
treating "a failure happened and was handled" as "the script failed".

**`pipefail` and a pipeline inside `$1`:** when `$1` itself is a pipeline
(the two log-fetch sites, `gh run view ID --log-failed | tail -100`), the
script's own `set -o pipefail` (adopted project-wide per PRD capability 7)
makes that pipeline's exit status the rightmost non-zero stage — so `gh`
failing still yields a non-zero status for `eval "$1"` to return, with
`tail`'s always-0 exit never masking it. This is the actual fix for the
pipe-defeated guards (finding 15's sibling bug), not merely "capturing
eval's status" in the abstract: `pipefail` is what makes that status
trustworthy in the first place.

Every section below replaces its own `... 2>/dev/null || echo "(none)"` /
`|| true` pattern with a call through `run_or_gap`, so emptiness and failure
can never collapse into the same string.

**`run_or_gap`'s `$1` carries only fixed literal command text — never a
per-label or otherwise externally-derived string.** The high-priority
label loop below therefore does NOT route its per-label `gh issue list`
calls through `run_or_gap`'s `eval`: each label comes from
`GIT_FERRY_PRIORITY_LABELS`, an env var a user or CI job sets, and handing
label text into an `eval`'d string would be a shell-injection path (a label
containing `` ` `` or `$(...)` would execute, not just fail to match). The
per-label loop instead calls `gh issue list --label "$label" ...` directly,
with `"$label"` double-quoted and never eval'd, and checks its own exit
status inline (see below) — `run_or_gap` stays reserved for the sections
that have no externally-supplied text in their command (issue totals, PR
list, branches, releases, run list/view, auth status).

### `GIT_FERRY_PRIORITY_LABELS` (new env var)

```bash
GIT_FERRY_PRIORITY_LABELS="${GIT_FERRY_PRIORITY_LABELS:-bug,critical,urgent,P0,P1}"
```

Read once, near the top of the script (after `CURRENT_BRANCH`/`BASE_BRANCH`
resolution). Comma-separated; split with `IFS=',' read -ra LABELS <<<
"$GIT_FERRY_PRIORITY_LABELS"`.

### High-priority section rework

Replace the two existing calls (lines 42-45: the `bug`-only call and the
`critical,urgent,P0,P1` AND-joined call) with a per-label loop that merges
and dedups by issue number:

Direct per-label calls (no `eval`, no `run_or_gap`), each label captured to
its own array slot so the merge step is one fixed `jq -s` pass over every
captured slot, succeeded or not — a slot a failed call never wrote is
simply absent from the slurp input, so a failure can never inject an empty
array as if it were a real empty result:

```bash
echo "--- High Priority ($GIT_FERRY_PRIORITY_LABELS) ---"
HP_FAILED=0
HP_PARTS=()
for label in "${LABELS[@]}"; do
    # A doubled comma, a leading/trailing comma, or a stray newline in
    # GIT_FERRY_PRIORITY_LABELS yields an empty element here. Treat it as
    # a no-op, not as "--label ''" (gh's behavior on an empty label value
    # is not guaranteed across versions, and must never silently widen
    # the query to all open issues).
    [ -z "$label" ] && continue
    if ! one=$(gh issue list --state open --label "$label" --limit 10 \
        --json number,title,labels,updatedAt,body 2>/dev/null); then
        HP_FAILED=1
        continue
    fi
    # A call that exits 0 with blank stdout is not a valid empty JSON
    # array — jq -s would otherwise silently fold a non-JSON blank line
    # into the merge. Treat it the same as a failure.
    if [ -z "$one" ]; then
        HP_FAILED=1
        continue
    fi
    HP_PARTS+=("$one")
done
if [ "${#HP_PARTS[@]}" -eq 0 ]; then
    echo "(unavailable: high-priority issue list failed)"
    GAPS+=("high-priority issue list")
else
    if ! HP_OUT=$(printf '%s\n' "${HP_PARTS[@]}" | jq -s -r 'add | unique_by(.number) | .[] | "### #\(.number) \(.title)\nupdated: \(.updatedAt[:10])\n\(.body[:500])\n"'); then
        echo "(unavailable: high-priority issue merge failed)"
        GAPS+=("high-priority issue merge")
    elif [ "$HP_FAILED" -eq 1 ]; then
        # At least one label query failed: never print the bare "(none)"
        # sentinel here, since that would read as "confirmed empty" when it
        # is really "empty among the labels that happened to succeed".
        if [ -n "$HP_OUT" ]; then
            echo "$HP_OUT"
        else
            echo "(no high-priority issues among the labels that succeeded)"
        fi
        echo "(partial: one or more label queries failed)"
        GAPS+=("high-priority issue list (partial)")
    else
        [ -n "$HP_OUT" ] && echo "$HP_OUT" || echo "(none)"
    fi
fi
```

`if ! var=$(...); then` is used at every assignment that can fail in this
section (the per-label fetch and the `jq` merge) — a bare `var=$(...)`
followed by a separate `if [ $? -ne 0 ]` line does NOT work under `set -e`:
the assignment statement itself is what `errexit` inspects, and a non-zero
status there aborts the script before the `if` line is ever reached. (This
is the same class of bug `run_or_gap`'s `|| status=$?` fixes; the per-label
loop and the merge step need their own `if !`/`||` guard because they are
direct assignments outside `run_or_gap`, per the eval-injection boundary
above.)

Two more defects a verification pass caught in the loop body itself (not
just the assignment form): an empty element from a malformed
`GIT_FERRY_PRIORITY_LABELS` (doubled comma, stray newline) must be skipped
with `[ -z "$label" ] && continue` *inside the loop*, not only described in
prose — a prose-only fix that never lands in the actual loop code changes
nothing; and a `gh issue list` call that exits 0 with blank stdout (no
JSON at all, not even `[]`) must be treated as a failure
(`[ -z "$one" ] && { HP_FAILED=1; continue; }`), because handing a blank
string into `jq -s` alongside real JSON array elements is not a validated
empty-array result — it is unparsed input that happens not to have
tripped the merge's own `if !` guard in every `jq` version.

`jq -s` ("slurp") reads each of the newline-joined `HP_PARTS` elements as a
separate top-level JSON value and wraps them in one array, so
`add | unique_by(.number)` flattens and dedups them in a single pass — this
is the concrete mechanism (fixed now, not left to the implementer) for
"merged/deduped by issue number" (PRD capability 2). A `jq` parse/exec
failure (e.g. a label call returned HTML from a proxy instead of JSON) is
itself now a gap, not a silent script abort. **Decision, not left open for
review**: a per-label failure that leaves at least one label successful
renders the successful results (or the explicit "no high-priority issues
among the labels that succeeded" line when that subset is empty) plus a
`(partial: ...)` note — never the bare `(none)` sentinel, which is reserved
for a fully-successful, genuinely-empty result. This is accepted now as the
PRD's own Risk section already anticipates partial handling ("a failed
per-label call gets the failure marker, never an empty list") and no
PRD-owner sign-off is needed before planning; only total failure (zero
successful labels, or a failed merge) produces an `(unavailable: ...)`
marker.

### Auth-check rework (finding 15)

Replace lines 14-17:

```bash
if ! AUTH_MSG=$(gh auth status 2>&1); then
    echo "ERROR: gh auth status failed:"
    echo "$AUTH_MSG"
    echo "(run 'gh auth login' if this is an authentication error)"
    exit 1
fi
```

Same `if ! var=$(...); then` guard as the high-priority section — a bare
`AUTH_MSG=$(gh auth status 2>&1)` followed by `if [ $? -ne 0 ]` on the next
line would abort under `set -e` before that `if` ever runs, so the
diagnostic would never print and the script would exit 1 with no visible
cause (exactly the finding-15 symptom this rework is meant to fix). This
remains the one intentional `exit 1` in the whole script (auth failure is a
precondition, not a per-section gap) — it runs before `GAPS` would have
anything useful to report.

### Gap summary (new trailing section)

At the very end of the script, after the existing "Latest workflow runs"
block:

```bash
echo "=== Gaps ==="
if [ "${#GAPS[@]}" -eq 0 ]; then
    echo "(none)"
else
    printf '%s\n' "${GAPS[@]}"
fi
```

### `catchup/SKILL.md` changes

Phase 5 bullet list gains one new flag line, inserted after the existing
**CI status** bullet:

```markdown
- **GitHub state gaps**: three distinguishable outcomes from
  `github-state.sh`, not two:
  - Trailing `=== Gaps ===` section present and `(none)` → the survey is
    clean; report normally.
  - Trailing `=== Gaps ===` section present and non-empty → report
    "GitHub state partial: <gaps> unavailable" — never imply clean state.
  - The script exited non-zero before printing a `=== Gaps ===` section at
    all (e.g. the `gh auth status` preflight failed) → report "GitHub
    state unavailable: <the script's own error output>", not a partial
    gap list — there was no survey to be partial about.
  - The script's own exit code is the authority, checked first, before
    reading any of its output: a non-zero exit is always "unavailable"
    regardless of what text happens to appear in stdout (an issue body or
    a workflow log could coincidentally contain a line that looks like
    `=== Gaps ===` or `(none)` — this script's own section headers are
    not a security boundary against survey *content*, only against its
    own control flow, so Phase 5 must not pattern-match stdout before
    checking the exit code).
```

Error-handling table gains one row, inserted after the existing
`gh missing/unauthenticated, no GitHub remote, or rate limited` row:

```markdown
| `github-state.sh` prints a non-empty `=== Gaps ===` section | Report "GitHub state partial: <gaps> unavailable" in Phase 5; the rest of the survey is still trustworthy |
| `github-state.sh` exits non-zero with no `=== Gaps ===` section at all (e.g. auth preflight failed) | Report "GitHub state unavailable: <script's own error output>" in Phase 5 — this is a total failure, not a partial gap list |
```

### `tests/helpers/stubs/gh` — `GH_STUB_AUTH_MSG`

```bash
#   GH_STUB_AUTH_MSG  if non-empty, `auth status` prints this text on stderr
#                      and exits 1 (simulate a specific auth/network failure).
```

In the `auth` command dispatch:

```bash
if [[ "$1" == "status" ]]; then
    if [[ -n "${GH_STUB_AUTH_MSG:-}" ]]; then
        echo "$GH_STUB_AUTH_MSG" >&2
        exit 1
    fi
    exit 0
fi
```

## Data flow

No change to the script's overall data flow (git/gh → stdout → consumed by
catchup Phase 1 → synthesized into the capsule by Phase 3). The only new
data path is the `GAPS` array, accumulated during the single top-to-bottom
pass and flushed once at the end — no new persistence, no new file.

## Reuse inventory

- `lib/resolve-base.sh` (`resolve_base_branch`) — already sourced at line 20;
  untouched by this PRD.
- `tests/helpers/stubs/gh` — existing stub framework; extended with one new
  knob (`GH_STUB_AUTH_MSG`) rather than a new stub file, following the
  existing `GH_STUB_*` convention (`GH_STUB_EXIT`, `GH_STUB_REPO_FAIL`,
  `GH_STUB_NO_PRS`, etc. — see stub header comment).
- `jq`'s `unique_by` — standard jq builtin, no helper needed; no existing
  git-ferry code does cross-call JSON merging, so this is genuinely new
  logic, not a missed reuse opportunity. Greps tried: `rg -n "unique_by|add\b" skills/ lib/` (nothing), `rg -n "jq -s" skills/ lib/` (nothing) — confirms no existing merge/dedup helper exists to reuse.
- No existing "unavailable"/gap-marker convention exists anywhere in the
  codebase yet (`rg -n "unavailable|GAPS" skills/ lib/` returns nothing
  before this change) — this PRD originates the convention `00015` is
  written to reuse.

## Alternatives considered

1. **Smallest-diff: patch only the exact six failure modes named in the PRD's
   acceptance criteria, keep the blanket `|| true` elsewhere.** Rejected as
   insufficient: the PRD's Success Metrics require *every* fallible call to
   emit a distinguishable marker, and `set -euo pipefail` (task list item)
   would immediately break any call left under a bare `|| true` that assumes
   failure is silently swallowed. A partial patch also leaves the gap summary
   inaccurate (sections that can still fail silently wouldn't appear in
   `GAPS`).
2. **One `run_or_gap` helper applied uniformly to every fallible call
   (chosen).** Matches the PRD's own "explicit status capture" framing
   exactly, keeps each call site a one-line change plus a marker, and gives
   the gap summary a single source of truth (the `GAPS` array) instead of
   scattered per-section bookkeeping.
3. **Rewrite the script as a sequence of small functions (one per section)
   returning structured exit codes, assembled by a driver loop.** Rejected:
   bigger diff, higher regression risk on a script this PRD's own sibling
   PRD (00015) is about to touch again for unrelated bugs, and the PRD's
   Structural Decomposition explicitly scopes this to "rework blanket
   guards into explicit capture", not a restructuring. The smallest-diff
   option (1) and the chosen option (2) both keep the existing imperative,
   section-by-section shape; option 2 is the smallest diff that still
   satisfies every Success Metric.

Chosen: option 2. It's one function larger than option 1 but closes every
Success Metric; it's far smaller than option 3 while satisfying the same
metrics.

## Risks & edge cases

- **`set -e` interaction** (PRD's own named risk): a bare
  `output=$(eval "$1")` assignment is NOT errexit-exempt (only a command in
  an `if`/`while` condition or a `&&`/`||` list is), so `run_or_gap` uses
  `output=$(eval "$1") || status=$?` — the explicit `||` makes the failing
  call's status land in an errexit-exempt list instead of aborting the
  script before `status=$?` ever runs. The per-label loop, the `jq` merge,
  and the auth check all needed the SAME treatment as direct assignments
  outside `run_or_gap` (`if ! var=$(...); then ...`) — a caught-in-review
  defect (dispatch 2): a bare assignment followed by a *separate*
  `if [ $? -ne 0 ]` line does not work under `set -e`, because errexit
  inspects the assignment statement itself, not a later line. Every
  fallible assignment in this script now uses one of these two
  errexit-safe forms (`|| status=$?` or `if ! var=$(...); then`); there is
  no bare `var=$(fallible command)` left anywhere in the design.
- **`eval` inside `run_or_gap`, and its injection boundary**: `run_or_gap`'s
  `$1` is always a fixed literal this script writes, never a value derived
  from an env var, label, or other external text — the high-priority
  label loop is deliberately kept OUT of `run_or_gap` for exactly this
  reason (see Interfaces & contracts), calling `gh issue list --label
  "$label"` directly instead of through `eval`. Any future section added
  to this script must route external text (env vars, CLI args, gh JSON
  field values) around `run_or_gap`'s `eval`, the same way.
- **Next likely changes after this PRD**: (1) PRD 00015, already queued in
  the backlog, edits this same file again for cosmetic bugs (detached HEAD
  branch name, workflow-name splitting, phantom `origin` branch, blank
  `reviewDecision`/`conclusion` fallbacks, multi-job log fetching, `GH_REPO`
  scoping) — it explicitly says to keep this PRD's status-capture and
  marker conventions and apply only its own described changes, so this
  design must not make those later edits harder (e.g. the per-job log loop
  00015 adds must still route through `run_or_gap` or an equivalent capture
  pattern). (2) a future PRD may want the gap summary machine-readable
  (JSON) for a script instead of a human prose summary — the `GAPS` array
  as a single accumulation point makes that a small follow-up rather than
  a rewrite.
- **Edge case**: `GIT_FERRY_PRIORITY_LABELS` set to a single label, or to a
  label containing a space (unlikely but not forbidden by GitHub) — the
  `IFS=',' read -ra` split handles both; a space-containing label still
  works because `gh issue list --label "$label"` quotes the whole value.
- **Edge case**: all label queries fail (e.g. `gh` rate-limited mid-loop) —
  `HP_PARTS` stays empty (`"${#HP_PARTS[@]}" -eq 0`), so the full-unavailable
  branch fires, not a false "(none)".
- **Edge case: a malformed `GIT_FERRY_PRIORITY_LABELS` value** (e.g.
  `"bug,,P1"` — a doubled comma, or a value containing a stray newline)
  produces an empty element in `LABELS` via `IFS=',' read -ra`. The
  per-label loop (see the code block above) skips it with `[ -z "$label"
  ] && continue` before ever calling `gh issue list --label "$label"`: an
  empty `--label` value is not guaranteed to behave as "no labels
  requested" across `gh` versions, and this script must not risk silently
  widening the query to all open issues under a label mistake in a
  user-set env var. If every label in the list is empty (a comma-only
  value), `HP_PARTS` stays empty and the existing total-failure branch
  fires — no separate handling needed for that case.
- **Minimum Bash version**: this repo's CI matrix is ubuntu + macOS
  (capsule § Component Boundaries), and macOS ships Bash 3.2 by default.
  Bash 3.2 raises an unbound-variable error expanding `"${LABELS[@]}"`
  under `set -u` when `LABELS` is empty. `LABELS` can only be empty if
  `GIT_FERRY_PRIORITY_LABELS` is explicitly set to an empty string
  (the default value always yields 5 labels) — add one explicit guard
  right after the split: `[ "${#LABELS[@]}" -eq 0 ] && LABELS=("")`
  is wrong (it reintroduces the empty-label problem above); instead treat
  an explicitly-emptied `GIT_FERRY_PRIORITY_LABELS` as "use the built-in
  default" by checking before the split: `if [ -z
  "$GIT_FERRY_PRIORITY_LABELS" ]; then GIT_FERRY_PRIORITY_LABELS="bug,critical,urgent,P0,P1"; fi`.
  This also closes the empty-element edge case above for the common
  "someone set the var to an empty string" mistake, leaving the doubled-
  comma guard for the rarer malformed-but-nonempty case.

## Test strategy outline

Extend `tests/github-state.bats` (11 → ~20 tests) per the PRD's Test
Strategy section, one test per row:

- Happy path: populated fixture → sections render, `=== Gaps ===` is
  `(none)`.
- Empty issue list → `(none)`, gaps still `(none)`.
- **Regression test for the AND-semantics bug must not use a `bug`-only
  fixture** — the old script already queries `bug` alone successfully, so
  that fixture would pass against the unfixed script too and prove
  nothing. Use two fixture issues instead: one labeled only `P1` (the old
  AND-joined `critical,urgent,P0,P1` call required all four, so a
  `P1`-only issue never matched it) and one labeled both `bug` and `P1`
  (must appear exactly once in the merged, deduped output, not twice).
- `gh issue list` stubbed to fail (`GH_STUB_EXIT` or a new issue-list-specific
  knob) → `(unavailable: ...)` marker, issue section empty, gap listed, PR
  and release sections still execute (proves one failure doesn't abort the
  rest).
- `GH_STUB_AUTH_MSG="proxyconnect tcp: connection refused"` → output
  contains that text, exit code 1, output does NOT contain the old fixed
  "gh not authenticated" string (replaces/extends the existing auth test).
- `gh run view --log-failed` stubbed to fail → failure marker in the logs
  section, not silence or an empty section (regression test for the
  pipe-defeated guards at lines 115/138).
- Re-enumerate `tests/README.md`'s branch-coverage table for
  `github-state.sh` after the rework, per the capsule invariant.
- `jq` merge stubbed to produce unparseable output → `(unavailable:
  high-priority issue merge failed)` marker, gap listed, script continues.
  **The fault must make `jq` itself exit non-zero**, not merely print
  garbage with exit 0 (a stub that just echoes bad text and exits 0 would
  never reach the `if !` guard) — feed genuinely invalid JSON into the
  real `jq` binary (e.g. a label fixture response containing unbalanced
  braces) rather than mocking `jq`'s output directly.
- A `gh issue list` call stubbed to exit 0 with blank stdout (not `[]`,
  truly empty) → treated as a failure for that label, not folded into the
  merge as if it were a valid empty result.
- A failing section (any `run_or_gap` call, e.g. the PR list) → its marker
  prints, the gap is recorded, AND every section after it still runs and
  the script still exits 0 (regression test for the `run_or_gap ... || :`
  calling convention — a test asserting only the marker, without also
  asserting that later sections ran and the exit code is 0, would miss
  this class of bug).
- One label query fails, the rest succeed with zero matching issues →
  "(no high-priority issues among the labels that succeeded)" plus
  "(partial: ...)", never a bare "(none)".
- `GIT_FERRY_PRIORITY_LABELS=""` (explicitly emptied) → falls back to the
  built-in default list, not an empty/unbounded query.
- `GIT_FERRY_PRIORITY_LABELS="bug,,P1"` (doubled comma) → the empty element
  is skipped, not passed to `gh issue list --label ""`.
- `github-state.sh` exits 1 at the auth preflight (before any `=== Gaps
  ===` section) → catchup's Phase 5 reports total unavailability, not a
  partial gap list (see the three-outcome Phase 5 instruction above).

shellcheck must stay clean (`set -euo pipefail` adoption needs every
previously-unchecked variable reference reviewed — `${LABELS[@]}`, `$GAPS`
array expansions, etc., are already array-safe).

## Review log

- Non-blocker: the merge mechanism for N per-label `gh issue list` outputs
  was underspecified in the first draft (slurp-per-iteration vs
  accumulate-then-slurp-once). Fixed: now a fixed `HP_PARTS` array
  accumulated across the loop, flattened and deduped in one `jq -s 'add |
  unique_by(.number)'` pass.
- Question (resolved in this doc, no further sign-off needed): whether
  partial high-priority failure (some labels succeed, some fail) should
  render partial results + a note, or discard everything on any failure.
  Decision: render partial results + `(partial: ...)` marker; only total
  failure (zero successful labels) produces the full unavailable marker.
dispatch 1 (claude): cardinal-sin 0, blocker 2, non-blocker 1, question 1
- Blocker: the per-label loop and the auth-check rework used a bare
  `var=$(...)` assignment followed by a separate `if [ $? -ne 0 ]` line —
  under `set -e` the assignment itself aborts the script before that `if`
  line runs, so the label loop stopped at the first failure and the auth
  diagnostic never printed. Fixed: both now use `if ! var=$(...); then`.
- Blocker: `run_or_gap` lacked a stated calling convention, so a caller
  could wrap it in `$(...)` and lose its `GAPS` mutation to a subshell.
  Fixed: added an explicit "never wrap in command substitution" rule, plus
  an explanation of how `pipefail` (not `run_or_gap` alone) makes the
  pipe-defeated log-fetch sites' status trustworthy.
- Blocker: the `jq` merge (`HP_OUT=$(...)`) was also a bare assignment
  that could abort the script on a parse/exec failure. Fixed: guarded with
  `if ! HP_OUT=$(...); then`, reporting a merge-specific gap.
- Blocker: partial label failure with an empty successful subset printed
  the bare "(none)" sentinel next to "(partial: ...)", contradicting the
  "(none) means fully-successful-and-empty" contract. Fixed: partial
  failure now prints "(no high-priority issues among the labels that
  succeeded)" instead of "(none)".
- Non-blocker: the AND-semantics regression test's `bug`-only fixture
  would pass against the old, unfixed script too. Fixed: Test strategy now
  specifies a `P1`-only issue plus a `bug`+`P1` dual-labeled issue.
- Non-blocker: `GIT_FERRY_PRIORITY_LABELS` with a doubled comma or emptied
  entirely was unhandled. Fixed: added explicit edge-case handling (empty
  value falls back to the built-in default; empty elements from a doubled
  comma are skipped).
- Question: minimum Bash version for `set -u` + empty-array expansion was
  unstated. Resolved: documented that macOS ships Bash 3.2, and that
  `LABELS` can only be empty via an explicitly-emptied env var, which the
  new fallback guard now prevents.
- Question: Phase 5's two-outcome gap reporting didn't cover a total
  script failure (exit before any `=== Gaps ===` section, e.g. auth
  preflight). Resolved: Phase 5 now distinguishes three outcomes (clean,
  partial, total failure) and the error-handling table gained a row for
  the total-failure case.
dispatch 2 (codex): cardinal-sin 0, blocker 4, non-blocker 2, question 2
- Blocker: a bare `run_or_gap "cmd" "what"` call still returns 1 on
  failure, and that itself aborts the script under `set -e` — the
  "never wrap in command substitution" rule fixed the GAPS-subshell
  problem but left this one. Fixed: calling convention is now
  `run_or_gap "cmd" "what" || :`.
- Blocker: the empty-label skip (`[ -z "$label" ] && continue`) was
  described in prose but never actually appeared in the shown loop code.
  Fixed: added to the loop body directly.
- Blocker: a `gh issue list` call exiting 0 with blank (not `[]`) stdout
  would be folded into the merge as if it were a valid empty result.
  Fixed: blank stdout on an otherwise-successful call is now treated as a
  failure for that label.
- Non-blocker: the jq-merge-failure test could pass trivially if the stub
  just printed garbage with exit 0 instead of making `jq` itself fail.
  Fixed: Test strategy now specifies feeding invalid JSON into the real
  `jq` binary, not mocking its output.
- Question: Phase 5's three-outcome rule didn't say exit-code-first, so a
  non-zero exit with survey content that coincidentally resembled a gap
  footer was ambiguous. Resolved: Phase 5 now checks the script's exit
  code before pattern-matching any of its stdout.
dispatch 3 (codex): cardinal-sin 0, blocker 3, non-blocker 1, question 1
