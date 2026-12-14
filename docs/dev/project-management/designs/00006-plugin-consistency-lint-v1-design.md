# Design: Plugin Consistency Lint

## Architecture fit

git-ferry is "plugin = skills only" (capsule, Architecture Decisions):
`skills/*/SKILL.md` + optional `scripts/`/`references/`, maintainer tooling
under `dev/bin/`, and a single bats suite under `tests/`. This PRD adds one
more `dev/bin/` maintainer tool (`dev/bin/lint-plugin`), following the exact
shape of the existing `dev/bin/print-release-notes`: a single `set -euo
pipefail` bash script, no sourced `lib/`, locates the repo root from its own
path (`$0`), takes an optional root argument, and reports every violation
before exiting non-zero. It plugs into the existing `test`/CI job
(`.github/workflows/ci.yml`) as one more step, and into `dev/bin/release-checks`'s
shellcheck file list (not CI-gated by this PRD, but keeping it consistent is a
one-line addition in Module placement below since release-checks already
enumerates every linted shell file by hand).

No new skill, no new capability layer — this is packaging-invariant tooling,
not a user-facing skill, so it does not get a `skills/<name>/SKILL.md`.

## Module placement

New files:

- `dev/bin/lint-plugin` — the aggregate checker (new).
- `tests/lint-plugin.bats` — bats tests (new, following `tests/*.bats`
  conventions already in the repo).
- `tests/fixtures/lint-plugin/<case>/` — one fixture **tree** per violation
  class plus one clean tree (new directory; every other fixture under
  `tests/fixtures/` today is a flat JSON file for `gh` stubbing, not a tree,
  because this is the first script that validates repo *structure* rather
  than `gh` JSON output).

Edited files:

- `.github/workflows/ci.yml` — one new step, `ubuntu-latest`-only (`if:
  matrix.os == 'ubuntu-latest'`), inside the existing `test` job (no new job;
  the matrix already exists and this is one more platform-gated step in it,
  matching how "Install shellcheck" is OS-branched already).
- `dev/bin/release-checks` — add `dev/bin/lint-plugin` to the `shellcheck`
  file list (it is a new maintainer script under `dev/bin/`, same bucket as
  `print-release-notes`). `release-checks` already shellchecks every
  `dev/bin/*` script by name, and skipping the new one would be the same
  kind of silent drift this PRD exists to catch. Scoped as a one-line list
  addition, not a refactor.
- `.github/workflows/ci.yml`'s existing "Lint shell scripts" step (lines
  29-42) **also** hand-lists `dev/bin/*` scripts for shellcheck and must gain
  `dev/bin/lint-plugin` too — this is a second, distinct list from the new
  "Lint plugin packaging" step below (§ Interfaces & contracts): one step
  *runs* `lint-plugin`, the other step *shellchecks* it. Omitting this edit
  means the new script ships without ever being shellchecked in CI, which
  `/autopilot:plan-tasks` MUST turn into an explicit task regardless of
  whether the PRD's own task list names it (verified: it does not) — this is
  as load-bearing as the Phase 2 ci.yml task the PRD does name, and
  acceptance is checkable the same way: `rg -n 'lint-plugin'
  .github/workflows/ci.yml dev/bin/release-checks` returns a hit in both
  files.

No change to any `skills/*/SKILL.md`, `README.md` structure, or
`.claude-plugin/*.json` beyond what the lint itself reads.

## Interfaces & contracts

### `dev/bin/lint-plugin [repo-root]`

- **Argument**: `repo-root` (optional, positional). Defaults to the repo
  containing the script, resolved the same way `print-release-notes`
  resolves `CHANGELOG.md`'s repo root (non-blocker fix, codex dispatch 2: the
  design's own earlier draft of this line contradicted itself) —
  `REPO_ROOT="${1:-$(cd "$(dirname "$0")/../.." && pwd)"}"`: `dirname "$0"` is
  `dev/bin`, so one level up (`..`) is `dev`, and two levels up (`../..`) is
  the repo root. `print-release-notes` resolves the identical path for the
  identical reason (it also lives at `dev/bin/<script>`); `lint-plugin` uses
  the same `../..` form, not `..`.
- **Exit codes**: `0` = no violations. `1` = one or more violations
  (aggregate; never stops at the first).
- **Stdout contract**: one violation line per finding, each prefixed
  `VIOLATION: <check-name>: <detail>` (parallel to the existing `ERROR:`/`WARN:`/`SKIP:`
  convention in `branch-diff.sh`/`github-state.sh`), followed by a final
  summary line: `LINT: ok` (clean) or `LINT: N violations` (`N` = the count,
  printed as the *last* line so `tail -1` style assertions in bats are
  trivial, matching how other scripts put their terminal status last).
- **`<check-name>` values** (one per Functional Decomposition feature):
  `script-ref`, `frontmatter`, `version`, `readme-table`.

### Check: `script-ref` (Script reference check)

- Extract every `${CLAUDE_SKILL_DIR}/scripts/<name>` occurrence from
  `skills/*/SKILL.md` via a pinned regex:
  `\$\{CLAUDE_SKILL_DIR\}/scripts/([A-Za-z0-9_.-]+)` (grep -oE, one match per
  line, multiple matches per line handled by `grep -oE` emitting one per
  occurrence). This is the one pattern used across the whole repo today
  (`rg -n 'CLAUDE_SKILL_DIR' skills/*/SKILL.md` — 7 occurrences, all this
  exact shape); no other reference style exists to extract.
- For each `skills/<skill>/SKILL.md` referencing `scripts/<name>`: violation
  `script-ref: <skill>/SKILL.md references missing scripts/<name>` if
  `skills/<skill>/scripts/<name>` does not exist; otherwise the "is it a
  valid, executable script" check is `[ -f "$path" ] && [ -x "$path" ]`
  together (not `-x` alone — see the dedicated subsection below, which is
  this check's full, authoritative contract; non-blocker fix, codex
  dispatch 3: stop stating the superseded `-x`-only form here at all).
- Reverse direction: the scan is **recursive** —
  `find skills -type f -path '*/scripts/*'` (not a one-level
  `skills/*/scripts/*` glob), so a helper nested under
  `skills/<skill>/scripts/lib/foo.sh` is discovered the same as a top-level
  `skills/<skill>/scripts/foo.sh`. Matching against the forward-direction
  references is done by **exact skill-relative path, never by bare
  basename** (blocker fix, codex dispatch 3: a basename-only comparison
  would let a reference to `scripts/foo.sh` wrongly cover an unrelated
  `scripts/lib/foo.sh` with the same basename in the same skill). The
  forward-direction extraction (above) already yields the referenced
  `scripts/<rel-path>` string verbatim out of the
  `${CLAUDE_SKILL_DIR}/scripts/<rel-path>` match, so the comparison set for
  a skill is simply "every `find`-discovered relative path under that
  skill's `scripts/`" minus "every referenced relative path for that skill",
  compared as full relative-path strings. Every file in the remainder is a
  violation `script-ref: skills/<skill>/scripts/<rel-path> is not referenced
  by <skill>/SKILL.md` — **unless** the file is sourced (not invoked) as a
  helper.
  - This repo's only sourced-not-invoked helper is `lib/resolve-base.sh` at
    the repo-root `lib/`, outside any `skills/*/scripts/` tree, so today's
    sweep never needs the exemption in practice; the PRD requires the
    exemption rule to exist for a future same-skill helper.
  - **Recognized source form, narrowly (blocker fix, codex dispatch 3):**
    the exemption applies ONLY to a `source` line whose argument is
    anchored to the sourcing script's own directory via
    `"$(dirname "${BASH_SOURCE[0]}")/<rel>"` (the exact idiom
    `branch-diff.sh:8` already uses in this repo for `lib/resolve-base.sh`,
    confirming it is the one real pattern to recognize) — **not** a bare
    `source ./lib/foo.sh` or `source lib/foo.sh`, whose target depends on
    the caller's working directory at run time and therefore cannot be
    resolved statically as "this skill's own helper" (dispatch 3's new
    finding: a bare relative path resolved against the *lint's* cwd, not
    the sourcing script's directory, can produce a false exemption for a
    file the sourcing script never actually loads at its own runtime). A
    `source` line in any other form is simply not recognized as
    exempting — the file it might reference still gets evaluated as
    unreferenced if nothing else exempts it, which fails toward "flagged",
    the PRD's stated safe direction.
  - The resolution is same-skill only: the `<rel>` argument is resolved
    relative to `skills/<skill>/scripts/` (the sourcing script's own
    directory, since every script lives directly in or under that tree),
    and the exemption applies only to the file at that resolved
    skill-relative path — a same-named helper in a *different* skill's
    `scripts/` tree is never exempted by another skill's `source` line
    (the design's Test Strategy's `sourced-lib-exempt/` fixture includes a
    second, unreferenced, unsourced file of the same basename in another
    skill to prove this scoping, plus a same-skill fixture with a
    referenced top-level script and an unrelated, unsourced nested script
    of the same basename, to prove path-exactness over basename matching
    per dispatch 3).

### Check: `frontmatter` (Frontmatter check)

- For each `skills/<skill>/SKILL.md`: read the first lines. Violation
  `frontmatter: <skill>/SKILL.md missing --- frontmatter block` if line 1 is
  not exactly `---` or no closing `---` is found in the first 20 lines.
  Violation `frontmatter: <skill>/SKILL.md missing name:` / `missing
  description:` if the respective key is absent from the block. Violation
  `frontmatter: <skill>/SKILL.md name '<value>' != directory 'skill'` if
  `name:`'s value (trimmed) does not equal `<skill>` (the directory name).
- Extraction: `awk`/`sed` between the first `---` and the second `---`,
  `grep -E '^name:|^description:'` within that span — the block shape already
  used by every `skills/*/SKILL.md` in this repo (`name: <value>` /
  `description: <value>`, one per line, no YAML nesting).

### Check: `version` (Version agreement check)

- Three sources: `jq -r '.version' .claude-plugin/plugin.json`, `jq -r
  '.plugins[0].version' .claude-plugin/marketplace.json`, and the
  **newest** `## [...]` heading in `CHANGELOG.md`, excluding `## [Unreleased]`.
- **Heading selection is two steps, not one pinned grep (blocker fix, codex
  dispatch 2's first attempt, strengthened after dispatch 3 found it
  incomplete):** a single `grep -m1 -E '^## \[[0-9]+\.[0-9]+\.[0-9]+\]'`
  would silently SKIP PAST a malformed newest heading (e.g. `## [1]` placed
  above a genuinely-stamped `## [1.2.3]`) and select the older, merely
  valid-looking one — exactly backwards, since the newest heading is the one
  that must be compared, valid or not. Instead:
  1. Select the **newest** `## [...]` heading by position (first `## [`
     line after skipping any `## [Unreleased]` at the very top — CHANGELOG
     headings are newest-first in this repo, confirmed by
     `rg -n '^## \[' CHANGELOG.md`), **regardless of its shape**:
     `grep -m1 -E '^## \[' CHANGELOG.md | grep -v '\[Unreleased\]'` (or
     equivalent single-pass awk skipping an `Unreleased` match and taking
     the next `## [` line).
  2. Extract that heading's bracketed label as the raw CHANGELOG value,
     THEN validate it against the semver shape below — same as the other
     two sources. An invalid newest heading (`## [1]`) is now itself the
     thing reported as a violation, not silently bypassed in favor of an
     older valid-looking one.
- Each of the three raw values (the two `jq` reads, and the newest-heading
  label from step 2 above) is **validated against the same semver shape**
  before any comparison runs: a value that is `null`/empty (bad `jq` path,
  `jq -r` exiting `0` with literal output `null` is explicitly checked for,
  per the Aggregate report's error-handling rule above) or does not match
  `^[0-9]+\.[0-9]+\.[0-9]+$` is itself a violation — `version: <source> is
  not a valid X.Y.Z version (got '<value>')` — and that source is excluded
  from the pairwise comparisons below.
- Violation `version: plugin.json (<a>) != marketplace.json (<b>)` /
  `version: plugin.json (<a>) != CHANGELOG.md (<c>)` — name each mismatching
  pair individually (so two of three disagreeing produces two violation lines
  naming the two pairs that actually differ, not every pairwise combination
  when only one value is the outlier). Compare pairwise: plugin vs
  marketplace, plugin vs changelog; a marketplace-vs-changelog-only mismatch
  (plugin agrees with neither — can't happen with only 3 values and pairwise
  transitivity, so these two comparisons are exhaustive for 3 values) — only
  among sources that passed the shape validation above.
- The central `buvis-plugins` marketplace (sibling repo) is explicitly out of
  scope — only in-repo files are read.

### Check: `readme-table` (README table check)

- **Scoped to the skill table specifically** (blocker fix, codex dispatch 2;
  strengthened after dispatch 3 found two more gaps). Verified against the
  real `README.md`: the skill table's own header row is the literal line
  `| Skill | Triggers on |` (`README.md:10`), immediately followed by the
  `|---|---|` separator (`README.md:11`) and then the skill rows (lines
  12-17). Extraction anchors on that **exact header row text**, not the
  surrounding `## What's inside` heading alone (dispatch 3's finding: a
  heading-only anchor says nothing about where the table *ends*, and an
  unrelated table placed *above* `## What's inside` — not just below it —
  would be outside a heading-anchored scan's reach either way, so the
  anchor must be the table's own header row, which uniquely identifies it
  regardless of what sits above or below):
  1. Find the line matching exactly `^\| Skill \| Triggers on \|$`.
  2. Skip the next line (the `|---|---|` separator) unconditionally.
  3. From there, scan forward row by row. **Every** line that starts with
     `|` is a row of THIS table (this fixes dispatch 3's "malformed row
     stops the scan early" finding: the bound is "still inside the
     table's own `|`-prefixed run", not "still matches the
     well-formed-row pattern") — classify each such row as **well-formed**
     when it matches `^\| \`([a-z0-9-]+)\` \|` (extract the name) or
     **malformed** otherwise (not matching the expected single-backticked-name
     shape) and violation `readme-table: malformed row in skill table: <row
     text>`, but **keep scanning past it** rather than stopping — a
     malformed row must not hide a genuinely stale or missing row further
     down the same table.
  4. The table ends at the first line that does NOT start with `|` (a
     blank line or the next `##` heading) — this is the only scan-stop
     condition; a malformed row is never treated as a stop condition.
  This keeps the check correct even if the README later grows an unrelated
  table using the same `| \`backticked\` |` row shape anywhere else in the
  file (above or below), since the scan is anchored to this table's own
  header row, not to any row-shape pattern matched file-wide.
- Set-compare against `skills/*/` directory names (`ls -d skills/*/`, basenames).
- Violation `readme-table: skills/<skill>/ missing from README table` for a
  directory with no matching row; violation `readme-table: README table row
  '<name>' names a nonexistent skill` for a row whose name has no matching
  directory.

### Aggregate report

- Run all four checks unconditionally (no short-circuit). Collect every
  violation line into an array/count. Print every violation line, then the
  terminal `LINT: ok` / `LINT: N violations` line. Exit `1` if `N > 0`, else
  `0`.
- **Error handling under `set -euo pipefail` (blocker fix, codex dispatch 2;
  strengthened after dispatch 3 found the first fix incomplete):** violations
  are accumulated into one shared array/file (e.g. append to a temp file,
  one line per violation) that every check function writes to directly —
  **no check function communicates its result via its own shell exit
  status or a returned count.** This sidesteps dispatch 3's finding that a
  per-check "return the count" design can itself abort under `-e` (a
  `return 1`/`return 256`-style mistake) and that `jq -r` exits `0` even
  when a field is `null`/missing, so a `grep`/`jq`-specific exit-code rule
  alone does not cover every input-read failure:
  - Every external read (`jq`, `grep`, `find`, `awk`, `sed`, `cat`) that can
    legitimately return "nothing found" runs inside an explicit `if cmd;
    then ... else status=$?; fi` (or `cmd || status=$?`) — never bare under
    `-e` — so its exit status is captured, never propagated.
  - `jq -r`'s own "field absent" signal is **not** its exit status (which
    stays `0`) but its **output value**: a result of literal `null` (or
    empty string) after `jq -r` is read explicitly as "absent", and is
    itself checked against each field's required shape (e.g. `version`'s
    semver pattern) rather than silently treated as a valid value.
  - A non-zero exit status from `jq`/`grep`/`find`/`awk`/`sed` is classified
    per command: status `1` from `grep` (no lines matched) is empty output,
    not a failure; status `1`+ from `jq` (parse error / invalid filter
    input) IS a failure — append `VIOLATION: <check>: failed to read <path>
    (jq exit <n>)` to the shared violation list and skip that source for
    the rest of that check's logic, letting the rest of the script run.
  - The final exit code and the `LINT: ok`/`LINT: N violations` line are
    derived purely from the shared violation list's final line count, never
    from any check function's own return/exit status.

### Script-reference target must be a regular, executable file

- **Blocker fix (codex dispatch 2):** `script-ref`'s "referenced but not
  executable" / "exists" tests must check `[ -f "$path" ] && [ -x "$path" ]`
  together, not `-x` alone — `-x` is true for an executable (searchable)
  directory too, so a stray `scripts/<name>/` directory at the referenced
  path must not pass as a valid script. Violation wording when the path
  exists but is a directory: `script-ref: <skill>/SKILL.md references
  scripts/<name>, which is a directory, not a script`.

### CI step (`.github/workflows/ci.yml`)

New step in the existing `test` job, after "Run bats suite" (or before —
placement doesn't affect correctness; after keeps the fast/deterministic bats
run first), gated to one OS:

```yaml
      - name: Lint plugin packaging
        if: matrix.os == 'ubuntu-latest'
        shell: bash
        run: dev/bin/lint-plugin
```

## Data flow

1. `lint-plugin` resolves `REPO_ROOT` (arg or own path).
2. Each check function reads its own inputs directly from
   `$REPO_ROOT/{skills,.claude-plugin,CHANGELOG.md,README.md}` via
   `find`/`grep`/`jq`/`awk` — no shared parsed intermediate structure between
   checks (each is independent, matching the PRD's "one script that verifies
   every cross-file invariant" framing, not a shared-AST design).
3. Violations accumulate into a running count + printed lines, in the fixed
   check order: `script-ref` → `frontmatter` → `version` → `readme-table`
   (same order as the Functional Decomposition list, so bats assertions on
   multi-violation fixtures have a stable expected order).
4. Final line printed; exit code set from the count.
5. CI step invokes it with no argument (defaults to the real repo root);
   bats tests invoke it with an explicit fixture-tree path.

## Reuse inventory

- `dev/bin/print-release-notes` — reused as the structural template: shebang,
  `set -euo pipefail`, own-path repo-root resolution, `Usage:`-on-stderr
  convention, terminal status-line-last convention. No shared code (it is a
  CHANGELOG single-version extractor, not a generic parser), but its pattern
  is followed directly rather than invented fresh.
- `grep -n 'CLAUDE_SKILL_DIR' skills/*/SKILL.md` — confirms the one-and-only
  reference pattern in use (`${CLAUDE_SKILL_DIR}/scripts/<name>`), greps
  tried: `CLAUDE_SKILL_DIR`, `scripts/` bare mentions (none found outside
  the `${CLAUDE_SKILL_DIR}/scripts/...` form), `source.*scripts/` (none —
  confirms no skill sources another skill's scripts today).
- `lib/resolve-base.sh` sourcing — confirmed as the one existing
  sourced-not-invoked helper, and confirmed it lives outside any
  `skills/*/scripts/` tree, informing the reverse-reference exemption's scope
  (§ Interfaces & contracts, `script-ref`).
- `README.md`'s skill table (`| \`name\` | ... |`) and
  `tests/README.md`'s coverage-table convention — reused as the exact row
  shape to grep for `readme-table`.
- `.claude-plugin/plugin.json` / `.claude-plugin/marketplace.json` — read via
  `jq`, the tool already used for both files by `dev/bin/release` (greps
  tried: `jq` usage in `dev/bin/release` confirms the exact keys:
  `.version` and `.plugins[0].version`).
- Nothing found for "existing packaging-invariant checker" (greps tried:
  `lint`, `consistency`, `invariant`, `packaging` across `dev/bin/` and
  `skills/`) — this capability is genuinely new, matching the PRD's problem
  statement that nothing currently checks these invariants.

## Alternatives considered

1. **Single monolithic script running all four checks unconditionally in one
   pass (chosen).** Smallest diff that satisfies "Aggregate report: run every
   check, print all violations, fail once." One file, one entry point,
   mirrors `print-release-notes`'s single-script shape exactly.
2. **Four separate scripts (one per check) invoked by a thin aggregator.**
   Would let each check be bats-tested and shellchecked in isolation, and
   would make "which check found this" trivially the filename. Rejected:
   the PRD's Repository Structure section names exactly one file
   (`dev/bin/lint-plugin`), and four scripts for four checks this small is
   more ceremony than the invariants warrant — this is exactly the kind of
   split the Risks section's "Check creep" warning cautions against pre-empting.
3. **A Python script instead of bash.** Would make JSON parsing
   (`plugin.json`, `marketplace.json`) and frontmatter parsing less
   regex-fragile. Rejected: this repo has zero Python anywhere (`dev/bin/*`,
   `skills/**/scripts/*` are 100% bash + `jq`/`gh`), and `CLAUDE.md`'s
   "Claude Code hooks: Python only" rule is about hooks specifically, not
   maintainer CLI tooling in an otherwise all-bash plugin repo — introducing
   a second language for one script would be the larger, not the smaller,
   diff.

Chosen option (1) is both the smallest diff and the one the PRD's structure
section specifies; no "extra size" tradeoff to justify.

## Risks & edge cases

- **Reference extraction is pattern-based** (PRD's own named risk): the
  regex `\$\{CLAUDE_SKILL_DIR\}/scripts/([A-Za-z0-9_.-]+)` is pinned in a
  header comment in `dev/bin/lint-plugin` itself (mirroring
  `print-release-notes`'s header-comment convention for its own matching
  rule) and exercised by the `missing-script`/`unreferenced-script` fixture
  trees. A SKILL.md mentioning a script path in prose without the
  `${CLAUDE_SKILL_DIR}/scripts/...` form is invisible to extraction and fails
  toward "unreferenced script" (loud), matching the PRD's stated fail-direction.
- **Likely next changes after this PRD**: (1) a new skill adds its own
  `scripts/lib/` sourced-only helper — the exemption rule in `script-ref` is
  written generically (detect `source` lines) rather than hardcoded to
  `lib/resolve-base.sh`, so it does not box that in; (2) the central
  `buvis-plugins` marketplace version-sync check (explicitly out of scope
  here, owned by `dev/bin/release`) — this design's `version` check is scoped
  to the two in-repo files plus CHANGELOG only, leaving room for that
  follow-on without conflicting; (3) extending `readme-table` to also check
  skill *descriptions* match between README and SKILL.md frontmatter — not
  requested by this PRD (table presence only), and the check function is
  structured as one clearly-bounded function so adding a second assertion
  inside it later is a contained change, not a redesign.
- **Check creep** (PRD's own named risk): this design adds no check beyond
  the four named in Functional Decomposition. The `release-checks`
  shellcheck-list addition (Module placement) is explicitly scoped as
  file-list bookkeeping, not a new check.
- **First real-repo run may surface drift**: based on the reuse-sweep
  reconnaissance above (frontmatter already consistent across all 6 skills,
  all `${CLAUDE_SKILL_DIR}/scripts/` references already resolve, versions
  already agree at `0.5.2`, README table already lists all 6 skills), no
  drift is expected, but Phase 1's task to run it against the real repo and
  fix anything found stays in the plan as written — this design does not
  pre-judge that the repo is clean, only that initial reconnaissance found no
  obvious issue.

## Test strategy outline

- Fixture trees under `tests/fixtures/lint-plugin/<case>/`, each a minimal
  copy of the repo shape (a `skills/` subtree, `.claude-plugin/` subtree,
  `CHANGELOG.md`, `README.md`) isolating exactly one violation class per the
  PRD's Phase 0 task, run via `dev/bin/lint-plugin "$FIXTURE_ROOT"`:
  - `clean/` — zero violations, `LINT: ok`, exit 0.
  - `missing-script/` — SKILL.md references a script that doesn't exist.
  - `nonexecutable-script/` — referenced script exists but `chmod -x`.
  - `unreferenced-script/` — a script file with no SKILL.md reference to it.
  - `bad-frontmatter/` — at least one sub-case each for missing block,
    missing `name:`, missing `description:`, and `name:` != directory.
  - `version-skew/` — plugin.json/marketplace.json/CHANGELOG disagree.
  - `readme-drift/` — both directions: a skill dir missing from the table,
    and a table row naming a nonexistent skill.
  - `two-violations/` — two independent violation classes combined, to
    assert the aggregate `LINT: 2 violations` count and that both lines are
    printed (PRD's named edge case).
  - `sourced-lib-exempt/` — a `scripts/lib/foo.sh` sourced via the
    `"$(dirname "${BASH_SOURCE[0]}")/lib/foo.sh"` form by another script in
    the same skill but never mentioned in
    `${CLAUDE_SKILL_DIR}/scripts/...` form, asserting it is NOT flagged
    (PRD's named edge case); includes:
    - a second, unrelated skill with its own unreferenced, unsourced
      `scripts/lib/foo.sh` (same basename, different skill) asserting that
      one IS flagged — proves the exemption is same-skill-scoped, not a
      bare basename match (codex dispatch 2/3).
    - within the SAME skill, a referenced top-level `scripts/foo.sh` (so
      the forward check passes it) plus an unrelated, unsourced
      `scripts/lib/foo.sh` (same basename, different relative path)
      asserting the nested one is still flagged — proves path-exactness,
      not basename matching, in the reverse scan (codex dispatch 3).
    - a sibling case using the non-anchored `source ./lib/foo.sh` (or
      `source lib/foo.sh`) form instead, asserting that helper IS still
      flagged as unreferenced — proves only the `${BASH_SOURCE[0]}`-anchored
      form is recognized as a valid exemption (codex dispatch 3's "bare
      source paths can grant a false exemption" finding).
  - `directory-as-script/` — a directory exists at the referenced
    `scripts/<name>` path instead of a regular file; asserts it is flagged,
    not silently treated as an executable script (codex dispatch 2).
  - `invalid-version-shape/` — plugin.json/marketplace.json/CHANGELOG all
    agree on a non-semver value (e.g. `"1"`); asserts a shape-validation
    violation is still reported, not treated as clean agreement (codex
    dispatch 2).
  - `invalid-newest-heading/` — CHANGELOG has a malformed newest heading
    (`## [1]`) positioned ABOVE an older, validly-shaped heading (e.g. `##
    [1.2.3]`), with both manifests at `1.2.3`; asserts the malformed
    *newest* heading is the one selected and reported invalid, not silently
    skipped in favor of the older valid-looking one (codex dispatch 3).
  - `readme-unrelated-table/` — README has an unrelated table using the
    same `| \`backticked\` |` row shape (e.g. a "Commands" table), tested
    BOTH above and below the real skill table; asserts the unrelated
    table's rows are never read as skill rows in either position (codex
    dispatch 2/3).
  - `readme-malformed-row-hides-stale/` — the skill table has a malformed
    row (not matching the single-backticked-name shape) followed by a
    stale row naming a nonexistent skill; asserts BOTH the malformed-row
    violation and the stale-row violation are reported — the malformed row
    must not stop the scan before the stale row is reached (codex
    dispatch 3).
  - `malformed-json/` — `plugin.json` or `marketplace.json` is not valid
    JSON; asserts a read-failure violation for that source, printed
    alongside an unrelated violation from another check, with the correct
    aggregate count and exit code — never a silent script abort under
    `set -euo pipefail` (codex dispatch 2).
- `tests/lint-plugin.bats`: one or more `@test` blocks per fixture case,
  asserting both the specific violation line (`assert_output --partial`
  style, matching existing bats test conventions in this repo) and the
  terminal `LINT:` line / exit code.
- `tests/README.md` gets a new `## dev/bin/lint-plugin` section added to the
  per-script coverage table, enumerating this script's branches (one row per
  check × per violation/clean path) once the implementation is final — exact
  branch count determined at implementation time, target ≥ 80% per the PRD's
  Success Metrics.
- Both shellcheck lists gain `dev/bin/lint-plugin` (§ Module placement):
  `dev/bin/release-checks`'s file list, and `.github/workflows/ci.yml`'s
  "Lint shell scripts" step file list (lines 29-42) — two distinct lists,
  both needed or the new script is never shellchecked in CI.

## Review log

- non-blocker: PRD Phase 1 task says "all five checks" but Functional
  Decomposition defines only four checks (`script-ref`, `frontmatter`,
  `version`, `readme-table`) plus a separate aggregate-report feature. The
  design doc correctly uses "four" throughout; this is a PRD wording issue,
  not a design defect. Not fixed here (design-solution never edits the PRD).
- question: `tests/README.md` coverage-table branch count is deferred to
  implementation time (reasonable), but a reader could misread that as
  license to skip the table update entirely if coverage happens to pass
  without it. Recorded, not fixed.

dispatch 1 (claude): cardinal-sin 0, blocker 1, non-blocker 1, question 1

- question (codex dispatch 2): the `frontmatter` check's key-presence regex
  (`^name:|^description:`) passes a bare `description:` with no value, and
  treats a closing `---` found after line 20 as equivalent to a missing
  block. Neither is specified by the PRD (which only asks for "missing
  `name:`/`description:`"), and every real SKILL.md in this repo has a
  non-empty one-line description well inside 20 lines, so this has no
  practical effect on the current repo. Recorded, not fixed — an empty-value
  check would be a scope addition beyond "Frontmatter check" as specified.

dispatch 2 (codex): cardinal-sin 0, blocker 5, non-blocker 1, question 1

Dispatch 3 (codex verification) re-examined all 5 dispatch-2 fixes and found
2 incomplete (error handling did not cover `jq`'s zero-exit-on-null and
non-grep/jq commands; the reverse-scan exemption used basename matching and
an unanchored `source` path) plus 2 new blockers introduced by the fixes
themselves (version-heading selection could skip past a malformed *newest*
heading to an older valid one; the README scan's malformed-row handling
stopped early rather than skipping-and-continuing). All 5 are now fixed in
place above (error handling rewritten to a shared-violation-list model with
per-command status classification; script-ref reverse scan now does
exact-path comparison with a narrowly-anchored source-recognition rule;
version heading selection now picks the newest heading by position first,
validates second; README table scan now anchors on the header row and
treats "starts with `|`" as the only continuation/stop condition, never a
malformed-row shape mismatch). The 2 dispatch-3 non-blockers (the stale
`-x`-only wording; `## What's inside` as a heading-only anchor) are
subsumed by the same edits.

dispatch 3 (codex): cardinal-sin 0, blocker 5, non-blocker 2, question 0
