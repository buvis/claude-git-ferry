# Design: Search-Based Dependency-PR Discovery

## Architecture fit

Plugin = skills only (no application code). This PRD lands entirely inside
the existing `skills/review-deps-prs/` skill: a script rewrite plus its
`SKILL.md` prose update. Deterministic work (the gh calls, jq filtering,
dedupe, grouping, markers) stays in the bash script per the capsule's
"Deterministic work lives in bash scripts, not skill prose" architecture
decision; `SKILL.md` only describes the mechanism and consumes the gap
count. The script keeps its existing component boundary (one tested script
under `skills/review-deps-prs/scripts/`) and its existing contract with the
skill's step 2/3 tiering, which reads the script's stdout and must not
change shape.

## Module placement

- **Edit**: `skills/review-deps-prs/scripts/list-dep-prs.sh` — full rewrite
  of the discovery body; owner derivation, header, and exit-1 error paths
  are kept verbatim where the PRD's test strategy pins their exact
  messages.
- **Edit**: `skills/review-deps-prs/SKILL.md` — step 1 prose, the bot-login
  list, step 3's partial-triage flag, and the "Rate limited" error-handling
  row.
- **Edit**: `tests/helpers/stubs/gh` — add a `search prs` case.
- **Edit**: `tests/fixtures/user-repos.json` — add `owner.login` to each
  entry (new field, existing `full_name` field untouched, so the
  already-stubbed `api user/repos` jq query `.[].full_name` keeps working
  unchanged elsewhere if anything else depends on it — nothing else does,
  checked via `rg -n "user-repos.json" tests/`).
- **New**: `tests/fixtures/search-prs-renovate.json`,
  `search-prs-dependabot.json`, `search-prs-title.json`.
- **Edit**: `tests/list-dep-prs.bats` — replace the current cases with the
  new contract's cases (happy path, dedupe, truncation, injected failure,
  enumeration failure, empty-owner-list).
- **Edit**: `tests/README.md` — re-enumerate the coverage table for
  `list-dep-prs.sh`.
- **Edit**: `CHANGELOG.md` — `Fixed` entry under `Unreleased`.

## Interfaces & contracts

### Env var

- `GIT_FERRY_DEP_PR_LIMIT` — optional, default `200`. Passed as `--limit`
  to every `gh search prs` call. Must be a positive integer; the script
  does not validate it beyond what `gh search prs --limit` itself accepts
  (gh errors loudly on a bad value, which is an acceptable "unavailable"
  surface — no extra validation needed).

### Owner derivation (unchanged call, new output shape needed)

`gh api ... --paginate --jq '<expr>'` runs `<expr>` **once per page** and
concatenates the raw outputs — it does NOT slurp all pages into one array
before filtering (codex dispatch-2 finding: a naive `--jq '[.[].owner.login]
| unique'` yields one `[...]` array per page, `unique` only dedupes within a
page, and a page with a repo whose `.owner.login` is absent emits a stray
`null`). One call emits tab-separated `owner.login<TAB>full_name` lines
across all pages; a single downstream `jq` pass derives both the owner set
(for `--owner` flags) and the repo allowlist (for the scope guard below)
from that one stream — no second `gh api` call, so the PRD's "one
repo/owner scoping call" budget is unaffected:

```bash
REPO_LINES=$(gh api user/repos --paginate --jq '.[] | select(.owner.login != null) | .owner.login + "\t" + .full_name') \
    || { echo "gh api user/repos failed; run 'gh auth status'" >&2; exit 1; }

OWNERS_JSON=$(jq -R -s -c '[split("\n")[] | select(length > 0) | split("\t")[0]] | unique' <<<"$REPO_LINES")
ALLOWED_REPOS_JSON=$(jq -R -s -c '[split("\n")[] | select(length > 0) | split("\t")[1]]' <<<"$REPO_LINES")
```

- On failure: exit 1, stderr exactly `gh api user/repos failed; run 'gh auth status'`
  (test-pinned, PRD Test Strategy "Error case").
- `OWNERS_JSON` is a JSON array of unique owner logins, e.g.
  `["buvis","acme"]` (the `select(.owner.login != null)` upstream means it
  can never contain a stray `null`). If it is `[]` (empty repo list):
  print `No repos found or gh not authenticated` and exit 1 (test-pinned,
  same stderr text as today — re-point the existing empty-`REPOS`-string
  check at `OWNERS_JSON == "[]"`).
- `ALLOWED_REPOS_JSON` is a JSON array of every `full_name` this token can
  reach, e.g. `["buvis/claude-git-ferry","acme/org-repo"]` — consumed by
  the scope guard below.
- Build a bash array `OWNERS=($(jq -r '.[]' <<<"$OWNERS_JSON"))` for the
  `--owner` flag list below.

### Repo allowlist (scope guard)

`gh search prs --owner <login>` searches **every public PR under that
owner**, which can include repos outside this token's actual repo set
(codex dispatch-2 finding: "owner scoping widens the repository set" — a
genuine scope change from today's per-repo loop, not just a performance
refactor, since a public repo under a shared owner that this token cannot
access, or one the account's `user/repos` page doesn't list, would
otherwise leak into triage). To preserve today's "only the account's
repos" scope, filter combined search results against
`ALLOWED_REPOS_JSON` before dedupe/group (see Combine step below) — using
`repository.nameWithOwner` (see next section for why, not `full_name`,
which `gh search prs --json repository` does not emit).

### Owner scoping

`gh search prs` has a real, repeatable `--owner <login>` flag (verified
against the official `gh` manual, `gh search prs --help`: "Filter on
repository owner", example `gh search prs --owner github
--archived=false`) — cobra's `StringSlice` flag, so `--owner a --owner b
--owner c ...` is passed as separate argv tokens and gh itself handles the
multi-value OR-of-owners scoping. No query-string qualifier
(`user:<login>`), no hand-rolled character-budget chunking, and no
owner-qualifier-length risk: flag-based scoping is unconditional and does
not interact with query-string boolean precedence. Build the flag list as
one `--owner "$login"` pair per entry in `OWNERS` and pass it to the two
author-scoped queries below unchunked — a single `--author <bot>` value
adds no extra Boolean operator, so N owners there only ever cost N-1
ORs, well under GitHub's documented 5-operator search-query limit for any
realistic owner count. The title-keywords query is a different story —
see the operator-budget chunking in the next section (codex dispatch-3
finding: the title query's own 4 `OR`s plus N-1 owner-ORs can exceed the
5-operator limit at N=3 owners, confirmed "two-owner case uses all five"
by the `gh` CLI's query-builder source). This is exactly the "owner-chunk
repeats only when search-qualifier limits force them" case the PRD's own
Success Metrics line already anticipates.

### The three search queries

Boolean operators (`OR`) must be passed as **separate argv tokens**, per
the `gh search prs` manual's own requirement ("Advanced search syntax
(boolean operators, parentheses) must be passed as separate arguments") —
a single quoted string containing `OR` is treated as a literal keyword
match on the word "OR", not as a boolean operator. Separately, `(`, `)`
and `[` are **Bash metacharacters/unsafe-unquoted characters**: an
unquoted `chore(deps)` is a shell syntax error before `gh` ever sees it
(codex dispatch-2 finding). Every term — including each one that carries
punctuation — must therefore be its own **shell-quoted** argv token; shell
quoting only protects the token from Bash, it has no effect on how `gh`'s
own query grammar treats the punctuation inside it (a second, independent
concern from the `OR`-as-separate-arguments one). `gh search prs` has a
`--match title` flag that scopes a query to the title field as a CLI flag
rather than an inline `in:title` qualifier, keeping the title restriction
outside whatever keyword grouping `gh` builds from the bare search terms.
With `OWNER_FLAGS` = the array `(--owner "$o1" --owner "$o2" ...)` (all
owners, unchunked — see Owner scoping above):

```bash
gh search prs "${OWNER_FLAGS[@]}" --author app/renovate   --state open --archived=false --limit "$LIMIT" --json number,title,author,labels,createdAt,url,repository
gh search prs "${OWNER_FLAGS[@]}" --author app/dependabot --state open --archived=false --limit "$LIMIT" --json number,title,author,labels,createdAt,url,repository
```

### Title-keywords query: operator-budget chunking

GitHub documents a 5-Boolean-operator limit per search query; `gh`'s
advanced-search query builder expands N repeated `--owner` flags into an
OR'd `user:` group costing `N-1` operators (codex dispatch-3 finding,
confirmed against the `gh` CLI query-builder source and GitHub's REST
search-limits docs). The title-keywords query's own term list
(`'chore(deps)' OR 'fix(deps)' OR 'bump' OR 'update' OR '[security]'`)
already costs 4 operators, so combining it with the owner-OR group stays
within budget (`4 + (N-1) <= 5`) only while `N <= 2`. This is a real
boundary, not a theoretical one — this repo's own account already has
2 owners (verified via `gh api user/repos`), i.e., already at the limit.
Chunk owners into groups of at most **2** for the title-keywords query
only (the two author queries above are unaffected — a single `--author`
value costs 0 extra operators, so they tolerate far larger owner sets
unchunked):

```bash
TITLE_CHUNK_SIZE=2
for ((i = 0; i < ${#OWNERS[@]}; i += TITLE_CHUNK_SIZE)); do
    CHUNK_OWNERS=("${OWNERS[@]:i:TITLE_CHUNK_SIZE}")
    CHUNK_FLAGS=()
    for o in "${CHUNK_OWNERS[@]}"; do CHUNK_FLAGS+=(--owner "$o"); done
    gh search prs "${CHUNK_FLAGS[@]}" --match title --state open --archived=false --limit "$LIMIT" --json number,title,author,labels,createdAt,url,repository -- 'chore(deps)' OR 'fix(deps)' OR 'bump' OR 'update' OR '[security]'
done
```

This is exactly the case the PRD's own Success Metrics line already
anticipates: "at most 3 `gh search prs` queries (plus owner-chunk repeats
only when search-qualifier limits force them)". For this account (2
owners) it is still exactly 3 calls total (2 author + 1 title chunk); a
future account with more owners adds one extra title-keywords call per
additional 2 owners, never an extra author-query call. Each chunk's
failure/truncation markers (below) name the axis as
`title-keywords[owners: <o1>,<o2>]` so a chunk failure is distinguishable
from another chunk's success.

The third query's search terms — `'chore(deps)'`, `OR`, `'fix(deps)'`,
`OR`, `'bump'`, `OR`, `'update'`, `OR`, `'[security]'` — are each their
own shell-quoted argv token (the `--` before them stops `gh`'s own flag
parser from misreading `[security]` as a flag-like token; codex
dispatch-3 confirmed this separator is not strictly required since none
of the terms starts with `-`, but keeping it is harmless and
self-documenting), never concatenated into one string, so both Bash and
`gh`'s argument parser see every term and operator intact. `--match
title` is a real flag (verified against the `gh` CLI source) that adds
`in:title` to the query outside the advanced keyword group, rather than
the `in:title` qualifier sitting inside it. Every call's full argv
(including `--archived=false`, `--match title` where applicable, and the
`--owner` flag/value pairs) is what the bats fixture-matching stub and
the owner-scoping assertion inspect — see Risks and Test strategy.

### Per-query status capture (no `|| continue`)

For each query (the 2 author queries, plus one title-keywords query per
owner chunk), capture stdout and exit status explicitly:

```bash
set +e
RESULT=$(gh search prs ... 2>/tmp-err-capture)
STATUS=$?
set -e
if [ "$STATUS" -ne 0 ]; then
    GAPS=$((GAPS + 1))
    echo "(unavailable: <axis> query)"
    continue
fi
ALL_RESULTS+=("$RESULT")
```

(Illustrative shell shape; the real script uses a temp file or array
accumulation consistent with the rest of the codebase's bash style —
`set -euo pipefail` is adopted per PRD Module spec, so every external call
that may legitimately fail needs its own `|| true` / explicit `$?` capture,
not a bare call.)

`<axis>` is one of `renovate-author`, `dependabot-author`, or
`title-keywords[owners: <comma-joined chunk owners>]` (the chunk suffix
only applies to the title-keywords axis, so a chunk failure names which
owners it covered). Marker line format (reusing PRD 00003's marker convention per the capsule's
Key Invariant and this PRD's own soft-sequencing note — 00003 is not yet
merged, so this PRD defines the exact string first and 00003 aligns to it
when it lands):

```
(unavailable: <axis> query)
```

### Truncation marker

After a successful query, if the returned result count equals `--limit`
exactly, print:

```
(truncated: <axis> query, limit <LIMIT>)
```

### Combine, filter, dedupe, group

One composed `jq` pipeline (codex dispatch-3 finding: the scope guard's
`select()` operates on one PR object, so it — and the existing
author/title `select()` — must run inside `map(...)` over the combined
array, not bare after a `-s`/slurp, or jq errors on an array input to a
per-object filter):

```bash
jq -s --argjson ALLOWED "$ALLOWED_REPOS_JSON" '
  (add // []) as $all
  | ($all
      | map(select(.repository.nameWithOwner as $r | ($ALLOWED | index($r)) != null))
      | map(select(
          (.author.login | test("^(app/)?(renovate|dependabot)(\\[bot\\])?$")) or
          (.title | test("^(chore\\(deps\\)|bump |update |\\[security\\])"; "i")) or
          (.title | test("^fix\\(deps\\)"; "i"))
        ))
      | unique_by([.repository.nameWithOwner, .number])
    )
  | group_by(.repository.nameWithOwner)
' <<<"${ALL_RESULTS[@]}"
```

(illustrative — the real script feeds the `jq` process the captured
per-query result arrays, e.g. via a temp file holding one JSON array per
line consumed with `jq -s`, consistent with the rest of the script's
bash style):

1. **Concatenate**: `add // []` on the slurped array of per-query result
   arrays — `//` substitutes `[]` when `add` would be `null` (zero
   successful queries), so every downstream step always operates on an
   array, never `null` (codex dispatch-2 finding).
2. **Scope guard**: `map(select(...))` against `ALLOWED_REPOS_JSON`
   (passed in via `jq --argjson ALLOWED "$ALLOWED_REPOS_JSON"`), dropping
   any result outside the token's actual repo set (the Repo allowlist
   section above). Uses `.repository.nameWithOwner` — **`gh search prs
   --json repository` exports `repository.nameWithOwner`, not
   `repository.full_name`** (codex dispatch-2 finding, verified against
   the `gh` CLI source: the search JSON exporter never sets `full_name` —
   that field name is specific to `gh pr list`/`gh api` REST responses).
   Every reference to `.repository.full_name` in this design is
   corrected to `.repository.nameWithOwner`.
3. **Dependency filter**: `map(select(...))`, the existing regex/author
   logic, unchanged and verbatim from today's script. Author-login test
   must accept both shapes per PRD Risks: `app/renovate`/`app/dependabot`
   (is_bot:true, from `gh pr list`-style results — not expected from `gh
   search prs` but kept for filter robustness) AND
   `renovate[bot]`/`dependabot[bot]` (is_bot:false, the shape `gh search
   prs` actually returns) — the regex
   `^(app/)?(renovate|dependabot)(\[bot\])?$` already covers both; do not
   key on `is_bot`.
4. **Dedupe**: `unique_by([.repository.nameWithOwner, .number])` — a PR
   matching both an author query and the title query collapses to one
   row.
5. **Group**: `group_by(.repository.nameWithOwner)`, sorted (jq's
   `group_by` sorts by the grouping key), and print each group as
   `--- owner/repo ---` followed by that repo's PR JSON array elements
   (same per-element JSON-lines-under-a-header shape the current script
   produces via `gh pr list`'s `--jq '.[] | select(...)'`, so downstream
   SKILL.md step-2 tiering — which reads labels/title/createdAt per PR —
   needs no change; the `repository` field itself is new output but
   additive, nothing downstream reads it).

### Trailing gap summary

Last line of output, always printed (zero is "clean"):

```
=== Gap count: <N> ===
```

`<N>` = count of `(unavailable: ...)` markers emitted (truncation markers
do not count toward gaps — they are a different signal, "result cut off",
not "query failed").

### Exit codes

- `0`: at least one query (across the 2 author queries and every title
  chunk) succeeded — matches today's "exit non-zero only when nothing was
  searchable at all" contract.
- `1`: owner enumeration failed, OR the owner set was empty, OR *every*
  query across every chunk failed (truly nothing searchable).

### SKILL.md changes (prose only, no new symbols)

- Step 1 — Author line becomes: "the renovate or dependabot bot, in any of
  the four forms `gh` reports (`app/renovate`, `renovate[bot]`,
  `app/dependabot`, `dependabot[bot]`)" (adds the missing
  `app/dependabot`).
- Step 1 — mechanism line changes from "Run the discovery script... This
  discovers repos via `gh api user/repos`..." to describe 3 owner-scoped
  `gh search prs` queries instead of a per-repo loop.
- Step 3 — before "Present grouped results", add: if the script's trailing
  `Gap count` is non-zero, prepend `⚠ triage partial: <N> scopes
  unavailable` to the summary.
- Error Handling table — "Rate limited" row: change action to "Report the
  named `(unavailable: ...)` scope and continue; see the trailing gap
  count."

## Data flow

```
gh api user/repos --paginate --jq '<owner><TAB><full_name>'
      │
      ├──► jq: OWNERS_JSON (unique owner.login)
      │          │
      │          ▼
      │     OWNER_FLAGS = (--owner "$o1" --owner "$o2" ...)
      │          │
      │          ├─► gh search prs --author app/renovate   "${OWNER_FLAGS[@]}" ──┐
      │          ├─► gh search prs --author app/dependabot "${OWNER_FLAGS[@]}" ──┼─► per-query
      │          └─► gh search prs --match title <OR-terms> "${OWNER_FLAGS[@]}" ──┘   status capture
      │                                                                          │
      │                                success ──────────────────────────────►│
      │                                failure ──► (unavailable: ...) marker, GAPS++
      │                                                                          │
      │                                                                          ▼
      │                                                  concat all successful results (or [])
      │                                                                          │
      └──► jq: ALLOWED_REPOS_JSON ───────────────────────► jq select() scope guard
                                                                                  │
                                                            jq select() (bot author / title regex)
                                                                                  │
                                                      jq unique_by([repo.nameWithOwner, number]) dedupe
                                                                                  │
                                                      group_by(repo.nameWithOwner), sort, emit
                                                      `--- owner/repo ---` + PR JSON
                                                                                  │
                                                                                  ▼
                                                      trailing `=== Gap count: N ===`
                                                                                  │
                                                                                  ▼
                                      SKILL.md step 2 (unchanged tiering) reads stdout
```

## Reuse inventory

- `skills/watch-ci/scripts/watch-run.sh:96,100` — the only existing
  `(unavailable: ...)` marker implementation in the codebase today (PRD
  00003's convention is not yet merged; it sits in `prds/hold/`). Pattern
  reused verbatim: `<command> || echo "(unavailable: <what failed>)"`,
  generalized here to also increment a gap counter and name the query
  axis, which watch-run.sh's simpler single-shot case does not need.
- `tests/helpers/stubs/gh` (`tests/helpers/stubs/gh:65-225`) — the
  `case "$cmd $sub" in ... esac` dispatch pattern with per-knob env-var
  overrides (`GH_STUB_NO_PRS`, `GH_STUB_DEP_AUTHORS`, etc.) and the
  `emit`/`has_flag` helpers. The new `search prs` case follows this exact
  shape: dispatch on `"$cmd $sub"`, pick a fixture by env knob, apply the
  stub's existing `-q`/`--jq`-aware `emit` for `--json` queries.
- `tests/fixtures/user-repos.json` — existing fixture, extended in place
  with `owner.login` per entry rather than replaced.
- `tests/fixtures/prs-dep-authors.json` / `prs-no-deps.json` — existing
  fixtures show the PR JSON shape (`number,title,author,labels,createdAt,
  url`) the new search fixtures must match, plus the new `repository`
  field `gh search prs --json ...repository` adds.
- nothing found for: dedupe (`unique_by`/`group_by`) or a `gap count`
  trailer anywhere else in the codebase. Greps tried:
  `rg -n "unique_by|group_by" skills/`,
  `rg -n "owner" skills/review-deps-prs/ lib/`,
  `rg -n "gap" skills/watch-ci/scripts/watch-run.sh skills/catchup/scripts/*.sh`
  — all empty; confirmed the positive-control pattern
  `rg -n "unavailable" skills/` does return the watch-run.sh hits above, so
  the empty results are real absences, not a broken search.
- `[[distributed-plugin-supports-main]]` memory: not implicated — this PRD
  never touches branch-resolution code.

## Alternatives considered

1. **Keep the per-repo `gh pr list` loop, just fix `|| continue` to track
   failures.** Smallest-diff option: add a `GAPS` counter and an
   `(unavailable: repo X)` marker inside the existing `for REPO in $REPOS`
   loop, no `gh search prs` at all. Fixes the fail-loud defect alone but
   not the cost defect — still up to 200 serial `gh pr list` calls
   (measured 18.4-18.7s baseline), and still vulnerable to the exact
   rate-limiting the PRD's Problem Statement names as the mechanism that
   causes silent loss. Rejected: the PRD's Success Metrics explicitly
   require a fixed, repo-count-independent call count, which this
   alternative cannot satisfy.
2. **One unscoped `gh search prs` query per axis (3 total, no owner
   qualifiers), then filter results to the user's repos client-side.**
   Simpler than chunking — no owner-chunk loop at all. Rejected per the
   PRD's own Risk ("Unscoped search queries all of GitHub"): the user's
   actual repos are a small fraction of a global search's result space, so
   a global query hits `--limit` (200) on PR volume having nothing to do
   with the user's repos long before it surfaces their matches, in effect
   returning empty/wrong results for anyone outside the very largest repo
   set. Owner scoping is mandatory, as the PRD states.
3. **Chosen: owner-scoped (`--owner` flag) `gh search prs` queries — 2
   author queries plus one title-keywords query per 2-owner chunk (3
   calls total for this account's 2 owners; the PRD's own Success
   Metrics line anticipates "owner-chunk repeats only when
   search-qualifier limits force them") — explicit per-query status
   capture, dedupe, and a trailing gap count.** Satisfies the
   repo-count-independent-call metric (owner-chunk growth is bounded by
   operator budget, not repo count), preserves the existing jq filter as
   the semantic source of truth, and gives the loud-gap behavior Success
   Metrics #2 requires.
   The extra size over alternative 1 buys the ~200x call-count reduction
   and immunity to the per-repo rate-limit pattern that caused the
   original silent data loss (agoge finding G7); the extra size over
   alternative 2 buys correct results for accounts with repos outside the
   global search's effective result window. A free-text `user:<login>`
   query qualifier was considered and rejected in favor of the repeatable
   `--owner` flag: the flag form scopes unconditionally and cannot
   interact with the title query's `OR` boolean precedence the way an
   embedded qualifier risked.

## Risks & edge cases

- **Unscoped search queries all of GitHub** (PRD Risk, inherited): mitigated
  by the mandatory `--owner <login>` flag(s) on every query — flag-based
  scoping is unconditional and does not interact with the title query's
  `OR` precedence (unlike a free-text `user:<login>` qualifier would have,
  see Alternatives); a bats assertion must inspect the stub's received
  argv for the `--owner` flag/value pairs and `--archived=false` on every
  call.
- **Search net narrower than the regexes** (PRD Risk, inherited): the
  title-keywords query's OR-list (`chore(deps) OR fix(deps) OR bump OR
  update OR [security] in:title`) must be a strict superset of the jq
  filter's anchored patterns; the fixture `search-prs-title.json` carries
  one PR per anchored regex branch to prove the jq filter still accepts
  what the search query returns.
- **Bot author shape differs between `gh search prs` and `gh pr list`**
  (PRD Risk, inherited): the author regex already accepts both forms; no
  new code needed, but a fixture PR authored by each form (`renovate[bot]`
  in the search fixtures) is required so the filter is exercised against
  the shape search actually returns, not just the shape the old `pr list`
  path returned.
- **GitHub search tokenization of `chore(deps)` / `[security]` as raw
  terms is asserted, not verified against the live API** (PRD Risk,
  inherited, non-blocking per calibration): the fixture-only bats suite
  cannot prove GitHub's tokenizer treats parentheses/brackets the way the
  design assumes. A real (non-stubbed) smoke check is out of scope for
  this PRD's offline test suite; noted for the implementor, not a planning
  blocker.
- **Operator-budget chunking is sized for correctness, not proven against
  the live backend** (codex dispatch-3 finding, addressed by design, risk
  remains non-blocking): the title-keywords query's 2-owner chunk size is
  derived from GitHub's documented 5-operator limit and the `gh` CLI's
  known OR-expansion behavior for `--owner`, but — like the search-
  tokenization risk above — this PRD's offline stub suite cannot execute
  the real backend to confirm the boundary. If GitHub's actual limit
  differs from the documented one, the chunk size is a one-line constant
  (`TITLE_CHUNK_SIZE`) to adjust.
- **Out-of-scope PRs can consume the title query's result window before
  the scope guard runs** (codex dispatch-3 finding, non-blocking): the
  scope guard filters client-side, after `gh search prs --limit` has
  already capped server-side results. A shared owner with many
  out-of-scope public repos could theoretically fill the window with
  rows the guard then drops, yielding a clean `(truncated: ...)` +
  `=== Gap count: 0 ===` output that under-reports real repo coverage.
  Not fixable without either raising `--limit` speculatively or losing
  the fixed-call-count property; accepted as a known limitation of
  client-side scope filtering, consistent with the PRD's own acceptance
  that `--limit` truncation is a distinct, already-signaled "possible
  undercount" condition (the Truncation marker above) rather than a
  silent gap.
- **Likely next changes after this PRD:**
  1. PRD 00003 lands and this PRD's `(unavailable: ...)` / gap-count
     strings become the canonical convention `github-state.sh` aligns to
     (soft-sequencing note already in the PRD) — this design keeps the
     marker string a single literal format so a future alignment pass can
     `rg` and update both call sites together.
  2. PRD 00009 (gate-dep-merges-on-ci) edits the same `SKILL.md` at step 5
     — this design touches only steps 1 and 3, leaving step 5 untouched,
     per the PRD's own same-file-overlap note.
  3. A future PR-merge/approve step (skill steps 4-5, unchanged by this
     PRD) may want the `repository.nameWithOwner` field this design
     already requests in `--json`, so no further `--json` field additions
     should be needed for that.
  - Nothing in this design boxes in either follow-up: the marker string is
    a literal, not a function signature, and step 5's merge/approve logic
    reads PR numbers/repos already present in today's output shape.

## Test strategy outline

Mirrors the PRD's Test Strategy section exactly; this design adds only the
mechanics needed to make each scenario constructible:

- **Happy path**: stub `search prs` with `GH_STUB_SEARCH_RENOVATE` fixture
  → one PR appears once under `--- buvis/claude-git-ferry ---`; trailing
  `=== Gap count: 0 ===`.
- **Dedupe**: a PR present in both `search-prs-dependabot.json` and
  `search-prs-title.json` (same `repository.nameWithOwner`+`number`)
  appears exactly once.
- **Scope guard**: a fixture PR under an owner from `OWNERS_JSON` but
  whose `repository.nameWithOwner` is absent from `ALLOWED_REPOS_JSON`
  (a repo the token can't reach, or outside the account's repo set) is
  dropped and never appears in the grouped output.
- **Truncation**: `GIT_FERRY_DEP_PR_LIMIT` set to the fixture's row count
  for the renovate-author query → `(truncated: renovate-author query,
  limit <N>)` line present.
- **Injected failure**: an env knob (e.g. `GH_STUB_SEARCH_TITLE_FAIL`)
  makes only the title-keywords `search prs` call exit non-zero →
  `(unavailable: title-keywords[owners: buvis,acme] query)` present, `=== Gap count: 1 ===`,
  and the other two queries' results still print.
- **`--owner` flags + `--archived=false` assertion**: a bats case inspects
  the stub's argv capture (log the received args, one per line, to a temp
  file inside the stub's `search prs` case, as `run list` already does via
  `GH_STUB_CALL_LOG`) and asserts every call carries one `--owner`
  flag/value pair per fixture owner and `--archived=false`.
- **Title-query argv shape assertion**: a bats case asserts the `OR`
  tokens reach the stub as separate argv elements (not concatenated into
  one string containing the literal substring `"OR"` inside a larger
  token), proving the boolean-operator-as-separate-arguments requirement
  from the `gh search prs` manual is honored.
- **Enumeration failure**: `GH_STUB_EXIT` (existing global knob) on the
  `gh api user/repos --paginate` call → exit 1, stderr exactly `gh api
  user/repos failed; run 'gh auth status'`.
- **Empty owner list**: a fixture variant of `user-repos.json` that is `[]`
  → exit 1, stderr "No repos found or gh not authenticated".
- `tests/README.md`'s `list-dep-prs.bats` row is re-enumerated to the new
  case list (branch coverage: owner-enum success/fail, empty-owner-list,
  3-axis success/fail × dedupe × truncation × gap-count trailer).

## Review log

### Dispatch 1 (claude) — non-blocker / question findings (not fixed)

- Non-blocker: GitHub search tokenization of `chore(deps)` / `[security]`
  as raw terms is asserted, not verified against the live API — folded
  into Risks & edge cases above.
- Question: the test strategy's owner-scoping assertion needed to name
  the exact stub dispatch shape once the fix (flag-based `--owner`) was
  adopted — resolved by fixing the design directly (not deferred), since
  the fix and the test-strategy update are the same edit.

dispatch 1 (claude): cardinal-sin 0, blocker 3, non-blocker 2, question 1

### Dispatch 2 (codex) — non-blocker / question findings (not fixed)

- Non-blocker: the gap trailer can report zero gaps even when GitHub
  returns `incomplete_results: true` with fewer rows than `--limit` — the
  CLI's JSON exporter does not surface that metadata, so this design's
  gap count tracks query-command failure, not search-result completeness.
  Documented as a limitation; not fixable at the `gh search prs --json`
  boundary this design operates at.
- Non-blocker: the test outline's enumeration-failure case should assert
  the script's stderr separately from stdout (so a stub leaking real `gh`
  stderr doesn't silently pass an exact-stderr test), and should assert
  exactly 3 search-command invocations plus the exit-0-on-partial-failure
  and exit-1-on-total-failure branches explicitly — left as test-authoring
  detail for `/autopilot:plan-tasks`, not a design-level fix.
- Non-blocker: `--limit 200` across 3 `gh search prs` calls can cost more
  than 3 HTTP requests (gh paginates search results server-side at 100/
  page) — the PRD's "fixed call count" metric is about CLI invocations,
  which this design still satisfies at exactly 3; noted so the metric's
  wording isn't misread as an HTTP-request-count guarantee.
- Question: whether the trailing gap-count line is printed on the two
  owner-enumeration early-exit paths (exit 1 before any search runs).
  Resolved by design: those paths print no trailer at all (today's script
  prints nothing after its error message either) — the "always printed"
  contract applies only once the search phase is reached, which is
  consistent with the PRD's Test Strategy error cases, which assert only
  exit code and stderr, not a trailer line.

dispatch 2 (codex): cardinal-sin 0, blocker 5, non-blocker 3, question 1

### Dispatch 3 (codex, verification)

Fixed: the one blocker (title query's combined owner + title operator
count can exceed GitHub's 5-operator search limit) via the
operator-budget chunking in "Title-keywords query: operator-budget
chunking" above. Also fixed, though reported non-blocker: the
Combine/dedupe jq pipeline needed its per-object `select()` filters
wrapped in `map(...)` over the slurped array rather than applied bare —
rewritten as one composed pipeline in "Combine, filter, dedupe, group".

Remaining non-blocker findings (not fixed):

- Non-blocker: the `--` separator before the title query's terms is not
  strictly required (none of the terms starts with `-`) but is harmless
  and self-documenting — kept as-is, noted in "The three search queries".
- Non-blocker: the owner-derivation jq pipeline's handling of an owner
  repeated across multiple `gh api` pages is correct on paper (command
  substitution + `jq -R -s -c` dedupes via `unique`) but untested by this
  design's own fixture set (2 owners, single page). Left as a
  test-authoring detail for `/autopilot:plan-tasks`: a multi-page fixture
  with a repeated owner is not required by the PRD's Test Strategy.
- Non-blocker: out-of-scope PRs filling the title query's result window
  before the scope guard runs — folded into Risks & edge cases above.

dispatch 3 (codex): cardinal-sin 0, blocker 1, non-blocker 4, question 0

