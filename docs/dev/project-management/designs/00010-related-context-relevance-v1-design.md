## Architecture fit

git-ferry's architecture decision "Plugin = skills only" (capsule, Architecture
Decisions) puts deterministic work in bash scripts invoked from SKILL.md, not
in skill prose — `branch-diff.sh`, `github-state.sh`, `load-memories.sh`,
`list-task-sessions.sh`, `dump-tasks.sh`, `list-dep-prs.sh` are the precedent.
The PRD's "Testable extraction" capability is this same pattern applied to the
one remaining inline recipe in `skills/catchup/SKILL.md`: the Related context
block (lines 50-64). This design moves topic construction, the engram calls,
self-filtering, and the widen decision into
`skills/catchup/scripts/related-context.sh`, read-only apart from stdout and
`engram index`'s side effect on the repo's own index, matching the existing
scripts' `set -e`, no-argument-interpolation, exit-0-on-benign-skip shape.

## Module placement

- **New**: `skills/catchup/scripts/related-context.sh` — topic construction,
  `engram index`/`query` calls, row parsing, self-filtering, the one widen,
  gap-note/no-prior-art lines, and rendering the section body.
- **Edit**: `skills/catchup/SKILL.md` — replace the inline Related context
  recipe (lines 50-64) with a call to the script; keep the never-silently-absent
  rule and the capsule template section (line 111) unchanged in meaning.
- **New**: `tests/related-context.bats`.
- **New**: `tests/helpers/stubs/engram` (fake `engram` on PATH).
- **New**: `tests/fixtures/related-context/{prd-problem.md, prd-no-problem.md,
  prd-injection.md, rows-self.tsv, rows-mixed.tsv}`.
- **Edit**: `CHANGELOG.md` — one `### Fixed` entry, `**catchup**:` prefix.

## Interfaces & contracts

### `skills/catchup/scripts/related-context.sh`

```
related-context.sh [--base <branch>]
```

- Run from the repo root (same convention as `branch-diff.sh`: no explicit
  `cd`, caller is already there). `--base <branch>` is the resolved base
  branch name (bare, no `origin/` prefix) that SKILL.md already computed via
  `resolve-base.sh` in Phase 1 — the script does not re-resolve it. When
  omitted, the script resolves it itself via the same
  `lib/resolve-base.sh` the other scripts source (`resolve_base_branch`),
  exactly as `branch-diff.sh` does, so a direct/manual run (or a test) needs
  no caller-supplied value.
- Stdout: exactly one of:
  - the rendered section body (one or more result lines, see below), or
  - exactly one of the four fixed gap/no-prior-art lines (PRD Feature "Fixed
    output lines").
- Exit: always `0`. The script never fails the caller; `engram` absence or
  failure is itself one of the four output lines, not a non-zero exit.
- No flags beyond `--base`; unrecognized arguments are ignored (forward
  compatibility, matching no stricter precedent script already enforces).

### Topic construction

```
topic_wip_pre()    # the problem-statement-or-title fragment from the single wip PRD
topic_widened()    # the '### Capability:' headings fragment, used only on widen
```

(these are internal shell functions inside the script; named here so the
contract is unambiguous, not because callers invoke them directly)

- **Single wip PRD test**: exactly one `*.md` file directly under
  `docs/dev/project-management/prds/wip/`. Zero or 2+ → no PRD-derived
  fragment.
- **PRD fragment** (`topic_wip_pre`):
  1. If the PRD has a line matching `^### Problem Statement\s*$`: take every
     line after it, skipping leading blank lines, until the next blank line
     or any line starting with `#`. Join the kept lines with single spaces,
     collapse internal whitespace runs to one space, trim, then cut to the
     first 300 characters (byte-safe for this repo's ASCII fixtures;
     `cut -c1-300` on the joined string).
  2. Else take the PRD title: the first line matching `^# ` (any count of
     leading `#`? — no: exactly `^# ` per PRD wording "its first `# ` heading"),
     with the `# ` prefix stripped and trimmed.
  3. If neither exists (malformed PRD, no title) → empty fragment; this PRD
     then contributes nothing and, with no branch fragment either, the topic
     is empty (no-topic line).
- **Branch fragment**: unchanged from today's SKILL.md recipe — current
  branch name with a `feature/`-, `bugfix/`-, `release/`-, `hotfix/`-,
  `support/`-style `<prefix>/` stripped and `/`, `-`, `_` turned into spaces.
  On the default branch (`$BASE == $(git branch --show-current)`, or detached
  HEAD) the branch fragment is empty — matches today's "no topic on master
  with no single wip PRD" rule, which this design keeps unchanged: the PRD
  fragment alone is also a valid topic when present, even on the default
  branch, exactly as the PRD's own Behavior line for "Topic built from
  substance" says ("master with no single wip PRD there is still no topic,
  unchanged" — i.e. the non-topic case is unchanged, not that master always
  lacks a topic; a single wip PRD on master still yields a topic from its
  Problem Statement/title alone).
- **Full topic** = branch fragment and PRD fragment joined with a single
  space when both are non-empty; whichever one is non-empty alone when only
  one is; empty when neither is → **no-topic line**, no engram calls at all.

### Widened topic

- Only computed when the first query (after self-filtering) is empty, AND a
  topic-source PRD exists (the single wip PRD that supplied the PRD
  fragment — a pure-branch topic has no topic-source PRD, so no widen is
  possible for it: print no-prior-art directly in that case).
- Text: every line matching `^### Capability:\s*(.+)$` in the topic-source
  PRD, the `### Capability:` prefix stripped from each, trimmed, joined with
  single spaces, no 300-char cut (PRD doesn't ask for one here).
- Zero `### Capability:` headings → no widen; print no-prior-art directly.

### engram invocation (unchanged interface, now inside the script)

```bash
engram index                                   # repo scope refresh; exit code checked, see below
engram query --scope repo "$topic" -k 5
engram query --scope portfolio "$topic" -k 5
engram status --scope portfolio
```

- `$topic` is held in a shell variable and passed as one quoted argv entry to
  `engram query`, never interpolated into a string — the untrusted-input rule
  (PRD "Testable extraction", v0.3.0 `2131a62`). The engram stub test
  (injection fixture) asserts this by logging argv entries one per line and
  checking the topic arrives as exactly one entry containing the raw `"`,
  backtick and `$(...)` bytes, unexpanded.
- `engram` not on PATH (`command -v engram` fails): print
  `Related context: engram unavailable (not on PATH).` and stop — no further
  engram calls.
- `engram index` non-zero exit, or either `engram query` call non-zero exit:
  print `Related context: engram unavailable (index or query failed).` and
  stop. (`engram status` failing is not in this list — PRD's Fixed-output-lines
  table only names `engram index`/`engram query` failures for this gap note;
  a `status` failure after successful queries is folded into the staleness
  line the same way existing SKILL.md prose already tolerates it. Fixed
  behavior (never either/or): print the results, and print
  `Staleness: unavailable` as the staleness line instead of omitting it —
  still exit 0. This is the one place the design extends PRD prose rather
  than quoting it, because the PRD's Fixed-output-lines list is silent on a
  post-success `status` failure and the never-silently-absent rule still
  applies.)

### Row parsing

Pinned pattern (quoted verbatim from the PRD, as the row *shape* the PRD
specifies — not run as a single line-level regex, for the reason below):

```
^[0-9]+\t[0-9]+\.[0-9]{4}\t(.+):([0-9]+)-([0-9]+)\t(.*)$
```

A single `grep -E` application of this pattern is unsafe: `(.+)` is greedy
and matches across tab boundaries, so a line whose **field 3** (the
`pathrange`, before any range) has no colon-range at all but whose **field 4**
(heading) happens to contain `:NUM-NUM` text still satisfies the pattern,
by letting the path capture swallow the tab and borrow the heading's fake
range. Field-by-field validation closes this instead of trying to patch the
single regex:

- **Split first, validate per-field.** `IFS=$'\t' read -r rank score
  pathrange heading <<<"$line"` — 4 destination variables, so Bash's `read`
  places the literal text up to the 3rd tab into `pathrange`, and dumps
  everything after the 3rd tab (including any further literal tabs) into
  `heading` unsplit. This is the one field split for the whole line; no
  later step re-splits across a boundary a prior step already fixed.
- **A line is a row** (not a body line) **iff all three hold, each tested
  only within its own already-split field:**
  1. `rank` matches `^[0-9]+$` (unused beyond this check).
  2. `score` matches `^[0-9]+\.[0-9]{4}$` (kept verbatim, unparsed further).
  3. `pathrange` matches `^.+:[0-9]+-[0-9]+$` — this is the one place the
     original `(.+):([0-9]+)-([0-9]+)` sub-pattern from the PRD's pinned
     regex is actually applied, and it is now safe because `pathrange` was
     already cut at the 3rd literal tab: there is no tab left inside it for
     `(.+)` to cross, so it cannot borrow range-shaped text from `heading`.
  Any one of the three failing means the line is a body line of the
  preceding row, exactly as an unparseable line always has been.
- **Field extraction on a matching line**: `path` = `${pathrange%:*}`,
  `start-end` = `${pathrange##*:}` (split on the pathrange's last `:`,
  immune to a path that itself contains `:`), then `start`/`end` split on
  the one `-` the already-validated `[0-9]+-[0-9]+` shape guarantees.
  `heading` (may be empty) is used as read, never re-matched against
  anything.
- A test fixture exercises exactly the closed hole: a line whose field 3
  (`pathrange`) has no colon-range (e.g. `1\t0.1234\t/repo/doc\tHeading:12-34\tmore`,
  where the range-shaped text is in the heading, after a literal tab) must
  be rejected as a row — field 3 alone fails bullet 3 above — and treated
  as a body line, never as a row whose path/range came from the heading.
- A non-matching line is a body line belonging to the most recent matching
  row above it: kept or dropped with that row's self/non-self disposition.
- A row is **self** when its extracted path (not the heading) string-equals
  the absolute path of the topic-source PRD (resolved once via
  `git rev-parse --show-toplevel`-anchored absolute path, not a relative
  comparison — the sample evidence in the PRD shows engram emitting absolute
  paths). A relative path in a row (one engram is not documented to emit, per
  the PRD's own evidence block) simply never string-equals the absolute
  topic-source path and is therefore never filtered as self — it renders
  like any other non-self row; this design does not special-case it.
- Parsing and self-filtering apply independently to the repo-scope and the
  portfolio-scope result sets (PRD: "Filter the topic-source PRD path out of
  both scopes' results").

### Rendering (non-empty result path)

One line per surviving row, repo-scope rows before portfolio-scope rows
(matches capsule template order: "Repo hits first, then portfolio"):

```
<path>:<start>-<end> — <score>
```

(the heading field from row parsing plays no part in the self/non-self
decision — only the extracted path does, per Row parsing above; heading is
carried through parsing solely because it is a field on the row, and it is
never rendered in either the empty or non-empty case — the format string
above is the whole contract. The model, per SKILL.md Phase 3, still adds the
half-line "why it
is relevant" prose around these lines when writing the capsule — the
script's job per PRD's "Module: related-context.sh" responsibility stops at
"which hits are self, whether to widen, what the gap note says", not at
authoring relevance prose). Followed by
one line: `Topic queried: "<topic or widened topic>"` and, when `engram
status --scope portfolio` succeeded, `Staleness: <raw status output>`.

### Gap-note / no-prior-art lines (verbatim, PRD Feature "Fixed output lines")

```
Related context: engram unavailable (not on PATH).
Related context: engram unavailable (index or query failed).
Related context: no topic (no feature branch and no single wip PRD).
Related context: no prior art found.
```

## Data flow

1. SKILL.md Phase 1 (unchanged) already resolves `$BASE` via `branch-diff.sh`'s
   `Base branch:` line.
2. SKILL.md's Related context step now runs
   `"${CLAUDE_SKILL_DIR}/scripts/related-context.sh" --base "$BASE"` instead of
   the inline recipe, capturing its stdout.
3. Inside the script: resolve single-wip-PRD → build topic (branch fragment +
   PRD fragment) → if empty, print no-topic line, exit 0.
4. `command -v engram` → if absent, print not-on-PATH line, exit 0.
5. `engram index`; non-zero → print failed line, exit 0.
6. `engram query --scope repo "$topic" -k 5` and `--scope portfolio`; either
   non-zero → print failed line, exit 0.
7. Parse both result sets with the pinned row pattern; filter self rows (and
   their body lines) from each.
8. Both filtered sets empty AND a topic-source PRD exists AND it has
   `### Capability:` headings → re-run step 6 with the widened topic against
   both scopes, parse + filter again (this is the "once" in "widen once" —
   no further widening after this).
9. Still both empty (or no topic-source PRD / no headings to widen with) →
   print no-prior-art line, exit 0.
10. Otherwise render the surviving rows (step "Rendering" above) plus the
    topic-queried line and, best-effort, `engram status --scope portfolio`'s
    output as the staleness line.
11. SKILL.md Phase 3 pastes the captured stdout verbatim into the capsule's
    `## Related context` section, adding only the per-hit relevance half-line
    the model supplies (unchanged from today).

## Reuse inventory

- `lib/resolve-base.sh` (`resolve_base_branch`) — reused for the script's own
  `--base` fallback, same as `branch-diff.sh:8,18` already does. Greps tried:
  `rg -n "resolve_base_branch|resolve-base" skills lib` (confirms the single
  existing definition and its three callers).
- `tests/helpers/stubs/gh` — the PATH-stub pattern for `tests/helpers/stubs/engram`
  to follow (case-dispatch on subcommand, env-var knobs for failure modes,
  fixture files under `tests/fixtures/`). Greps tried: `rg -n "engram" skills tests`
  (only hit is the inline SKILL.md recipe this PRD removes — no existing
  engram stub, wrapper, or parser anywhere in the repo) and
  `rg -n "STUB_BIN|make_stub_path" tests/helpers/common.bash` (confirms the
  PATH-stub helper `related-context.bats` will call).
- `tests/list-task-sessions.bats` / `list-task-sessions.sh` — the
  exit-code-plus-tagged-output testing shape (benign vs loud outcomes as
  distinct fixed strings) this design's four-gap-note contract follows.
  Greps tried: `rg -n "error.*no_project_data|schema_unexpected"
  skills/catchup/scripts/list-task-sessions.sh`.
- Nothing found for topic/query/relevance filtering itself — greps tried:
  `rg -n "query|topic|related.context" skills lib` (no hits outside this
  PRD's own files and the SKILL.md recipe being replaced). This capability is
  genuinely new; only its *shape* (bash script + bats + PATH stub) is reused.

## Alternatives considered

1. **Smallest-diff: patch the inline SKILL.md recipe in place** (change the
   topic-building prose and add a filter-and-widen paragraph, no new script).
   Keeps the diff to one file. Rejected because it leaves the PRD's second
   Success Metric unmet ("exercised by bats tests rather than living only as
   SKILL.md prose a model may or may not follow") and because the model has
   already shown (per the PRD's own Problem Statement) that circular,
   un-pinned prose produces exactly this bug — prose is not testable and not
   provably pinned to the `^[0-9]+\t...` row format.
2. **A small Python/jq filter invoked from SKILL.md, keeping engram calls
   inline in SKILL.md prose.** Splits the logic across two places (SKILL.md
   still owns topic construction and the engram calls; a helper owns only
   filtering), which under-delivers on "testable extraction" since the most
   bug-prone part — topic construction, which caused this PRD — stays
   un-pinned prose.
3. **Chosen: one self-contained bash script owning topic construction,
   engram calls, filtering, and the widen decision**, matching the existing
   `branch-diff.sh`/`github-state.sh` shape exactly. Larger than option 1 (new
   script + stub + fixtures + bats file) but the PRD's Repository Structure
   section already specifies this exact file layout, and it is the only
   option under which every one of the PRD's Critical Scenarios (happy path,
   self-only widen, injection safety, engram-absent gap note) is a bats
   assertion rather than a hope about model behavior.

## Risks & edge cases

- **Topic too broad / noisy hits**: carried as-is from the PRD's own Risks
  section; mitigated by the 300-char cut and by always printing each hit's
  score so a reader can judge noise.
- **Multiple `### Problem Statement` headings** (malformed PRD): the pattern
  matches the first occurrence only (first match wins, matching "the first
  paragraph under the ... heading" wording).
- **A wip PRD whose Problem Statement paragraph is itself only whitespace**
  after the heading (blank line immediately): "no text under it" branch
  applies → falls back to title, per PRD wording.
- **Score formatting drift**: the pinned pattern requires exactly 4 decimal
  digits (`[0-9]{4}`); an engram version that changes score precision breaks
  parsing silently into "body line of nothing" territory. Not a cardinal
  risk for this PRD (pattern is the PRD's own pinned contract, copied
  verbatim) but worth a one-line note in the script header pointing back to
  the PRD's "Parse engram query rows" feature as the source of truth, so a
  future engram upgrade that changes output shape is traceable.
- **Likely next changes after this PRD**: (1) widening the self-filter to
  more than one topic-source path, if a PRD ever has companion files that are
  equally "the question", and (2) teaching the widen step to try more than
  one fallback topic (today: exactly one re-query). This design's
  self-filter-by-exact-path and single-widen-attempt are both narrow on
  purpose (PRD: "filter only the exact topic-source path, never the whole
  `prds/` tree"); neither choice boxes in a later widening — both are simple
  additive changes to the same script (an array of self-paths instead of one;
  a loop instead of one `if`), not a redesign.

## Test strategy outline

Follows the repo's `bats` + PATH-stub + fixture convention
(`tests/list-task-sessions.bats`, `tests/helpers/stubs/gh`):

- `tests/helpers/stubs/engram`: dispatches on `$1` (`index`, `query`,
  `status`). `query`'s fixture comes from `$ENGRAM_STUB_ROWS`: a single
  filename (used for every `query` call regardless of scope) or a
  `;`-separated list consumed **one entry per `query` call across both
  scopes, in call order** (a per-call counter file under `$TEST_TEMP_DIR`
  tracks position, same mechanism as `tests/helpers/stubs/gh`'s
  `GH_STUB_RUN_SEQUENCE` positional state) — since the script always queries
  `--scope repo` then `--scope portfolio` per pass (Data flow step 6), a
  widen scenario needs exactly 4 entries in the list, in the order
  repo-pass-1, portfolio-pass-1, repo-pass-2 (widened), portfolio-pass-2
  (widened); the last entry repeats once the list is exhausted. Each named
  fixture is printed with `@REPO@` substituted for the test repo's working
  directory; an empty entry (two consecutive `;`, or `$ENGRAM_STUB_ROWS`
  unset) prints nothing for that call, so an "empty results" run needs no
  fixture file. Every argv entry, plus the `--scope` value and call number,
  is appended to an `ENGRAM_STUB_LOG` file, one per line, so a test can
  assert the topic and scope that arrived on each call. `ENGRAM_STUB_FAIL`
  (unscoped — fails `index` and every `query`/`status` call) or
  `ENGRAM_STUB_FAIL_SUBCMD` (one of `index`, `query`, `status`, failing only
  that subcommand; `query` can further combine with `ENGRAM_STUB_FAIL_SCOPE`
  to fail only `repo` or `portfolio`) → exit 1 from the selected
  subcommand/scope, covering the "index or query failed" gap note and
  scenario 9's status-only failure independently of query success.
- Fixtures: `prd-problem.md` (title + Problem Statement paragraph + two
  `### Capability:` headings), `prd-no-problem.md` (title only),
  `prd-injection.md` (Problem Statement containing `"`, a backtick,
  `$(...)`), `rows-self.tsv` (all rows pointing at `@REPO@/docs/dev/project-management/prds/wip/<the
  fixture copied into the test repo's wip dir>`), `rows-mixed.tsv` (self rows
  + one body line under a self row + one row for a different file).
- `tests/related-context.bats` scenarios (bats `setup()` copies one fixture
  PRD into `$TEST_TEMP_DIR/docs/dev/project-management/prds/wip/` per the
  repo's existing `tests/helpers/common.bash` `setup`/`make_stub_path`):
  1. master + `prd-problem.md` in wip, `rows-mixed.tsv` stubbed → output
     contains the non-self row, excludes both self rows (and the self row's
     body line).
  2. master + `prd-no-problem.md` in wip → topic built from its title (assert
     via `ENGRAM_STUB_LOG`, not output alone).
  3. master + `prd-problem.md`, `ENGRAM_STUB_ROWS` set to the 4-entry list
     `rows-self.tsv;rows-self.tsv;rows-mixed.tsv;rows-mixed.tsv` (pass-1
     repo, pass-1 portfolio, pass-2/widened repo, pass-2/widened portfolio)
     → both pass-1 scopes come back self-only, filtering empties both → the
     script re-queries both scopes with the widened (`### Capability:`)
     topic (assert all 4 `query` invocations logged, in order, with
     pass-1's two calls carrying the original topic and pass-2's two
     carrying the widened topic, each tagged with its `--scope`) → the
     pass-2 calls' `rows-mixed.tsv` non-self row renders, and no 5th query
     call is logged.
  4. Same as 3 but the list is `rows-self.tsv;rows-self.tsv;rows-self.tsv;rows-self.tsv`
     (every call, pre- and post-widen, self-only) → exact
     `Related context: no prior art found.` line, nothing else.
  5. master, zero or two wip PRDs → exact
     `Related context: no topic (no feature branch and no single wip PRD).`
  6. feature branch, no wip PRD → topic is branch-fragment-only; non-empty
     results render.
  7. `prd-injection.md` in wip → `ENGRAM_STUB_LOG`'s logged topic line equals
     the raw Problem Statement bytes (`"`, backtick, `$(...)` all literal,
     unexpanded) and the stub process exits 0 (nothing executed).
  8. `ENGRAM_STUB_FAIL` set, or no `engram` shim on `PATH` at all (unset
     `PATH` stub dir) → the two respective gap-note lines, exit 0 in both
     cases.
  9. `ENGRAM_STUB_FAIL_SUBCMD=status` (queries succeed with non-empty
     results, only `status` fails) → section still renders the hits, exact
     `Staleness: unavailable` line, exit 0 (never-silently-absent survives a
     `status` failure).
  10. A row whose field 3 (`pathrange`) has no colon-range but whose field 4
      (heading) contains range-shaped text (e.g.
      `1\t0.1234\t/repo/doc\tHeading:12-34\tmore`, added to `rows-mixed.tsv`
      or a dedicated fixture) → rejected as a row (fails the `pathrange`
      field check), treated as a body line of the preceding row, never
      rendered as if its path/range came from the heading.
- Integration (Phase 2, lighter-weight — no new bats file needed): manual
  check that `skills/catchup/SKILL.md`'s rewritten step still satisfies
  `create-skill` validator, and that the never-silently-absent capsule
  section wording survives — covered by existing `tests/lint-plugin.bats` if
  it already lints SKILL.md structure, else a one-line assertion added there
  that the Related context step references the script, not an inline
  `engram` call.

## Review log

- Non-blocker: heading capture group rendering was ambiguous (empty-vs-non-empty
  case implied but not specified) — clarified: never rendered, used only for
  self-filtering disposition.
- Question: test scenario 3's second (widened-query) stub result wasn't tied to
  a named fixture — clarified: `rows-mixed.tsv` via a `;`-separated
  `ENGRAM_STUB_ROWS` sequence, with the stub's per-call sequencing documented.
dispatch 1 (claude): cardinal-sin 0, blocker 2, non-blocker 1, question 1

- Non-blocker: a topic beginning with `-` could be read as a CLI option by
  `engram query` despite safe shell quoting. Not fixed now — `engram`'s own
  CLI argument handling is outside this design's control surface; flagged
  for the implementor to verify against the installed `engram` version.
- Non-blocker: the all-subcommands `ENGRAM_STUB_FAIL` knob couldn't reach a
  status-only failure or a single-scope query failure. Fixed: split into
  `ENGRAM_STUB_FAIL_SUBCMD`/`ENGRAM_STUB_FAIL_SCOPE` (stub spec above).
- Question: unrecognized/preamble output could misread as a genuine empty
  result. Not fixed now — recorded: a future engram output-shape change is
  already called out in Risks & edge cases ("Score formatting drift"); the
  bats suite's fixtures as specified do not include a preamble-bearing
  sample, left for the implementor to add if `engram`'s real output is
  found to emit one.
dispatch 2 (codex): cardinal-sin 0, blocker 2, non-blocker 3, question 1

- Blocker (reopened on verification): the first fix for the row-parser
  blocker still ran the pinned regex as one line-level match test, which a
  heading containing range-shaped text after a literal tab could still pass
  incorrectly. Fixed: split into fields first, then validate `pathrange`'s
  own colon-range shape within that already-cut field — no cross-tab
  backtracking is possible once the split happened first. Added bats
  scenario 10 for the closing case.
result: ok
dispatch 3 (codex): cardinal-sin 0, blocker 1, non-blocker 0, question 0
