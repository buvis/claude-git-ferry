# Design: Release Preflight Gates and Release-Notes Extraction

## Architecture fit

`dev/bin/` holds maintainer-only tooling (capsule § Architecture Decisions:
"Releases via `dev/bin/release`" — a thin shim execing the shared
`claude-plugins/scripts/release-plugin`, with repo-specific hooks at
`dev/bin/release-checks` pre-bump and `dev/bin/release-build` post-bump).
This PRD stays entirely inside that hook boundary: `dev/bin/release` and
the shared `release-plugin` script in the sibling `claude-plugins` repo are
untouched. It adds one new hook script (`dev/bin/print-release-notes`) and
reworks the existing `dev/bin/release-checks` hook in place. Per the PRD's
own scope note, the branch guard, `gh release create`, and the historical
tag backfill are a separate, already-filed intake item in `claude-plugins`
— out of scope here.

## Module placement

- `dev/bin/print-release-notes` — new file, executable bash script.
- `dev/bin/release-checks` — edit in place: replace the `test_*.py` glob
  step (lines 10-15) with bats + shellcheck steps.
- `tests/print-release-notes.bats` — new file.
- `tests/README.md` — add a coverage-table entry for the new script (PRD
  Phase 1 exit criteria).

No CHANGELOG entry (PRD's own scope note: maintainer tooling only).

## Interfaces & contracts

### `dev/bin/print-release-notes <version>`

```bash
#!/usr/bin/env bash
# Prints the CHANGELOG.md section body for one version.
# Usage: dev/bin/print-release-notes <version>   (version WITHOUT brackets, e.g. 0.5.2)
set -euo pipefail

VERSION="${1:?Usage: print-release-notes <version>}"
REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CHANGELOG="$REPO_ROOT/CHANGELOG.md"

if [ ! -f "$CHANGELOG" ]; then
  echo "Error: $CHANGELOG not found" >&2
  exit 1
fi

HEADING="## [$VERSION]"
if ! grep -qF "$HEADING" "$CHANGELOG"; then
  echo "Error: no CHANGELOG section for version $VERSION" >&2
  exit 1
fi

NOTES=$(awk -v heading="$HEADING" '
  $0 == heading { found=1; next }
  found && index($0, "## [") == 1 { exit }
  found { print }
' "$CHANGELOG")

# Trim leading/trailing blank-OR-WHITESPACE-ONLY lines (embedded blank
# lines inside the section are preserved) so an all-blank or
# all-whitespace section reads as empty.
TRIMMED=$(printf '%s' "$NOTES" | sed -e '/[^[:space:]]/,$!d' -e ':a' -e '/^[[:space:]]*\n*$/{$d;N;ba' -e '}')

if [ -z "$TRIMMED" ]; then
  echo "Error: CHANGELOG section for $VERSION is empty" >&2
  exit 1
fi

printf '%s\n' "$TRIMMED"
```

- **Exit 0**: section found and non-empty, printed to stdout.
- **Exit 1**: missing `CHANGELOG.md`, no heading for `$VERSION`, or the
  section is empty/all-blank. Every error path prints a one-line message
  to stderr (never silent, never empty stdout with exit 0 — PRD's own Test
  Strategy "Error case").
- `$VERSION` is passed WITHOUT the surrounding `[` `]` brackets (matches
  how `claude-plugins/scripts/release-plugin` already passes `$VERSION`
  as a bare string at its own call sites, e.g. its `## [$ver]` heading
  construction at `scripts/release-plugin:103`). The CALLING CONVENTION is
  bare semver only (`0.5.2`, never `v0.5.2`) — this matches every existing
  `## [X.Y.Z]` heading in this repo's `CHANGELOG.md` (verified: all ten
  existing headings are bare, no `v` prefix anywhere) and the sibling
  repo's own heading-construction call site. This script does NOT
  normalize a `v`-prefixed argument; a caller passing `v0.5.2` gets the
  "no CHANGELOG section" error, which is correct per this convention.
- **Exact string match, never a regex pattern.** `$VERSION` is user/caller
  input and MUST NOT be interpolated as live regex content: a version
  string containing `.` (always true for semver) is a regex wildcard in
  both `grep` and `awk`'s ERE dialect, and semver build metadata can
  contain `+` (a quantifier in ERE) — either would make a naive
  interpolated pattern match the wrong section or fail to match the right
  one. The full heading string `"## [$VERSION]"` is therefore compared
  with `grep -F` (fixed string, no regex interpretation at all) and, in
  the `awk` extraction, with `$0 == heading` (exact full-line equality,
  not `~` pattern matching and not a substring/prefix test) — never
  `$0 ~ "...ver..."` string-built into a live pattern. Exact-line
  equality, not `index($0, heading) == 1`, is required for the opening
  match: a prefix/substring test would also match a near-miss heading
  line such as `## [0.5.2]-draft` (which starts with the literal
  `## [0.5.2]` substring) as if it were the real `## [0.5.2]` heading,
  silently appending the draft heading's own body to the real section.
  The literal `"## ["` string the awk program itself uses to detect the
  NEXT heading (to know where the section ends) stays a prefix test via
  `index()` on purpose — any following `## [...]` line, draft-suffixed or
  not, correctly ends the current section — it is a fixed string the
  script authors wrote, not derived from `$VERSION`, so it carries no
  equivalent risk.

### `dev/bin/release-checks` (reworked Phase 2 steps)

Replace lines 10-15 (the `test_*.py` glob step) with:

```bash
if [ ! -d tests ]; then
  echo "Error: tests/ directory not found - this repo's bats suite is required" >&2
  exit 1
fi
if [ ! -x tests/lib/bats-core/bin/bats ]; then
  echo "Error: tests/lib/bats-core/bin/bats not found - run 'git submodule update --init' first" >&2
  exit 1
fi
tests/lib/bats-core/bin/bats tests/

if ! command -v shellcheck >/dev/null 2>&1; then
  echo "Error: shellcheck not installed - install it (e.g. 'brew install shellcheck' or via mise) first" >&2
  exit 1
fi
shellcheck -S warning \
  skills/catchup/scripts/*.sh \
  skills/review-deps-prs/scripts/*.sh \
  dev/bin/release \
  dev/bin/release-checks \
  dev/bin/print-release-notes \
  tests/helpers/common.bash \
  tests/helpers/stubs/gh
shellcheck --shell=bash -S warning tests/*.bats
```

- The existing SKILL.md-presence loop (lines 6-8) is UNCHANGED — this PRD
  does not touch it.
- **The `tests/` existence check is NOT nested inside a conditional that
  can skip the whole bats step.** The original draft's `if [ -d tests ];
  then ... fi` wrapper meant a missing `tests/` directory (however that
  could happen) bypassed the runner check AND the bats run entirely,
  exiting 0 — exactly the silent skip PRD requirement 4 forbids. Fixed:
  a missing `tests/` is now its own loud, unconditional failure, checked
  first; `tests/` is a tracked, required directory in this repo, so there
  is no legitimate case where its absence should be a silent pass.
- **File enumeration reuses CI's own explicit flat list verbatim, not a
  `find`/`mapfile` discovery step.** `.github/workflows/ci.yml` already
  shellchecks this repo with one fixed, non-recursive file list
  (`skills/catchup/scripts/*.sh`, `skills/review-deps-prs/scripts/*.sh`,
  `dev/bin/release`, `tests/helpers/common.bash`,
  `tests/helpers/stubs/gh`, plus `tests/*.bats` via `--shell=bash`) — no
  `**` glob, no recursive discovery of any kind. An earlier draft of this
  design used `find skills dev/bin lib -type f ... | mapfile`, which
  introduced two new problems CI's own list never has: (1) `mapfile`
  requires Bash 4+, an undeclared new dependency for a release hook with
  no stated Bash-version floor (macOS ships Bash 3.2 by default); and (2)
  `find ... < <(process substitution)` can report success even when
  `find` itself fails or emits a partial list, since the exit status of
  the command inside `<(...)` is not propagated to `mapfile`'s caller —
  letting ShellCheck silently lint fewer files than intended, the same
  silent-skip failure mode this PRD exists to close. Reusing CI's exact
  list avoids both: it is plain argument expansion (no process
  substitution, no Bash-4 builtin), and it is simply extended with
  `dev/bin/release-checks` and `dev/bin/print-release-notes` — the two
  files this PRD adds/edits. If CI's list changes in the future, this
  hook's list is a second place to update; that duplication is accepted
  as the price of avoiding `find`/`mapfile`'s two new failure modes.
- **Self-test avoidance** (the PRD's own named Risk): `dev/bin/release-checks`
  itself is covered by NO bats test that invokes it — the PRD's Risk
  section says so explicitly ("a bats test that calls it would recurse
  into itself"). This design keeps that: `release-checks`' own logic
  stays two trivial gate-invocation blocks (shown above), with no
  conditional logic worth unit-testing beyond what manual verification
  (running it twice: once green, once with a bats test flipped to fail)
  already covers. The PRD's completion note must state this explicitly
  per its Risk section ("State in the completion note which paths were
  verified by test vs by inspection").

## Data flow

`print-release-notes` reads `CHANGELOG.md` and writes extracted text to
stdout — a pure, stateless filter. `release-checks` is a sequential gate:
SKILL.md presence check → bats suite (including the new
`print-release-notes.bats`) → shellcheck, each step aborting the whole
script non-zero on first failure (`set -euo pipefail`, already in place).
No new persistent state; no change to what `dev/bin/release` or the
shared `release-plugin` script do with `release-checks`'s exit code
(already treated as a hard gate before the version bump).

## Reuse inventory

- `claude-plugins/scripts/release-plugin:77` (sibling repo) — the state-
  machine SHAPE this design's extractor is modeled on (`found` flag set
  on the opening heading, cleared/exited on the next heading, printed in
  between): `awk '/^## \[Unreleased\]/{found=1; next} /^## \[/{exit}
  found{print}'`. This design's version differs in TWO ways, not one:
  it matches a parameterized `## [$VERSION]` heading instead of the
  literal `[Unreleased]`, AND it uses `index($0, heading) == 1` substring
  matching throughout instead of the sibling script's `~` pattern
  matching — the sibling script's literal `[Unreleased]` string has no
  regex metacharacters to worry about, but an arbitrary caller-supplied
  `$VERSION` does (see the Contract's "exact string match, never a regex
  pattern" note above), so this design cannot reuse the sibling's `~`
  form verbatim for the parameterized half of the match. Greps tried:
  `rg -n "awk" dev/bin/ lib/ skills/` (nothing existing in
  this repo) — confirms no local extractor already exists to reuse; the
  pattern comes from the sibling repo the PRD names explicitly.
- `set -euo pipefail` — already the convention in both `dev/bin/release`
  and `dev/bin/release-checks`; `print-release-notes` follows the same
  convention rather than introducing a different error-handling style.
- No existing `tests/*.bats` file exercises `dev/bin/*` scripts yet
  (`tests/README.md`'s existing tables cover `skills/catchup/scripts/*`
  and `skills/review-deps-prs/scripts/*` only) — `tests/print-release-notes.bats`
  is the first for `dev/bin/`, following the same bats conventions
  (fixtures, `tests/helpers/`) as the existing suite.

## Alternatives considered

1. **Smallest-diff: inline the awk one-liner directly into
   `dev/bin/release-checks` or into the shared `claude-plugins` publish
   step, with no standalone `print-release-notes` script.** Rejected: the
   PRD explicitly requires a standalone, independently bats-tested tool
   (`tests/print-release-notes.bats`) because the claude-plugins publish
   step and the attended backfill BOTH need to call it (PRD Target Users:
   "Plugin users, once the claude-plugins publish step uses the
   extractor") — inlining it into `release-checks` would leave those
   other two callers with nothing to call.
2. **A standalone `dev/bin/print-release-notes` script, bats-tested in
   isolation (CHOSEN).** Matches the PRD's Structural Decomposition
   exactly (`dev/bin/print-release-notes` is named as its own module with
   its own responsibility), gives claude-plugins's publish step and the
   backfill a single tested entry point, and keeps `release-checks`'s own
   diff mechanical (call the new script's test suite, don't duplicate its
   logic).
3. **Use `sed` or a multi-stage `grep -A` instead of `awk` for the
   extraction.** Rejected: `awk`'s single-pass state-machine form
   (`found` flag) is what the sibling repo's own extractor already uses
   for the structurally identical `[Unreleased]` case, and matching it
   exactly (parameterizing only the version) keeps the two extractors
   trivially comparable for anyone maintaining both repos. A `sed`/`grep`
   rewrite would introduce a second extraction idiom for no stated
   benefit.

Chosen: option 2, using the awk form from option 3's rejected alternative
confirmed as the right tool.

## Risks & edge cases

- **Self-test avoidance** (PRD's own named risk, expanded above under
  `release-checks` contract): keep its own logic trivial and verify by
  running it twice (once clean, once with an induced bats failure) rather
  than writing a bats test that invokes `release-checks` itself.
- **Edge case: version string reuse across adjacent CHANGELOG headings**
  (e.g. `## [0.5.0]` vs `## [0.5.0-rc1]`) — `HEADING="## [$VERSION]"`
  always includes the closing `]`, so `index($0, heading) == 1` for
  `VERSION=0.5.0` requires the literal substring `## [0.5.0]` (bracket
  included) at the start of the line; `## [0.5.0-rc1]`'s corresponding
  prefix is `## [0.5.0-` (a dash, not a bracket, right after `0.5.0`), so
  it does not match. The bracket is load-bearing in the heading string
  itself, not in a regex escape — consistent with the exact-string-match
  design (no regex involved at all now).
- **Edge case: the newest version's section** (PRD's own named edge case)
  — ends at EOF rather than at a following `## [` heading. The awk
  `found && index($0, "## [") == 1 { exit }` clause only exits early when
  another heading line actually appears; reaching EOF while `found` is
  still true simply ends the awk program normally, with every line since
  the match already printed — no special-casing needed.
- **Edge case: an all-whitespace-but-not-literally-empty section** (e.g.
  a single blank line between two headings) — the PRD requires this to
  read as "empty" (not as a non-empty result containing nothing useful).
  The trim step in the Contract above (`sed` blank-line stripping) is
  what turns that case into a true empty string so the `-z "$TRIMMED"`
  check catches it; a naive `-z "$NOTES"` check alone would NOT catch a
  section that is exactly one blank line (that string is non-empty as
  far as `-z` is concerned).
- **Edge case: embedded (non-trailing) blank lines must be preserved.**
  The `sed -e '/./,$!d' -e ':a' -e '/^\n*$/{$d;N;ba' -e '}'` idiom trims
  ONLY leading and trailing blank RUNS; a blank line between two
  non-blank lines inside the same section survives (traced manually:
  `/./,$!d` drops leading blank lines up to the first non-blank line; the
  `:a` loop then only deletes a run of blank lines that extends all the
  way to EOF, which an embedded blank line followed by more content never
  does). This is a well-known but easy-to-misremember idiom with no
  inline comment in the code block above by itself — the implementation
  task must add a one-line comment above the `sed` call stating exactly
  this (leading/trailing only, embedded blanks preserved), and the bats
  suite must include one case with an embedded blank line inside a real
  section, specifically to lock this behavior in against a future
  "simplify this sed" edit that silently changes it.
- **Next likely changes after this PRD**: (1) the out-of-scope `gh release
  create` publish step in `claude-plugins` will call this exact script
  once it lands there — this design's exit-code and stdout contract
  (clean text, no decoration, exit 1 on any failure) is written to be
  directly pipeable into a `gh release create --notes-file -`-style
  invocation without further adaptation. (2) the historical-tag backfill
  (also out of scope, also in `claude-plugins`) will call this script in
  a loop over every existing tag — the "empty section is an error, not
  empty notes" behavior (PRD's own Functional Decomposition line) matters
  there specifically, since a backfill loop must stop or flag a tag with
  no CHANGELOG section rather than silently skip it.

## Test strategy outline

`tests/print-release-notes.bats` (new file), per the PRD's own Phase 0
task list and Critical Scenarios:

- Happy path: `print-release-notes 0.5.2` against a fixture CHANGELOG →
  prints the 0.5.2 section body, exit 0.
- Missing version: an unknown version string → non-zero exit, clear
  stderr message, empty stdout.
- Empty section: a fixture with a heading immediately followed by another
  heading (or by a single blank line) → non-zero exit, not empty stdout
  with exit 0.
- A section with an EMBEDDED blank line (not leading/trailing, surrounded
  by real content on both sides) → the blank line is preserved in the
  printed output, proving the trim step does not over-trim.
- Newest version (section ends at the next heading) and oldest version
  (section ends at EOF) → both extract correctly, per the PRD's own Edge
  case wording.
- A version string that is a prefix of another heading's version (e.g.
  requesting `0.5` when only `0.5.0` and `0.5.2` headings exist) → exits
  non-zero as "not found", never matching the longer heading by prefix or
  substring.
- A version string containing a regex metacharacter irrelevant to this
  repo's actual versions but worth proving the fixed-string match holds
  (e.g. a fixture heading and argument both containing a literal `+` or
  extra `.`) → matches exactly, proving `grep -F` / `index()` are doing
  literal comparison, not live pattern matching.
- A caller passing a `v`-prefixed version (e.g. `v0.5.2`) → exits
  non-zero as "not found" (this repo's convention is bare semver; no
  normalization is performed, per the Contract's calling-convention note).
- No `CHANGELOG.md` at all (fixture dir without one) → non-zero exit with
  a clear message naming the missing file.
- Invoked from a CWD different from the repo root (e.g. `cd /tmp &&
  /path/to/dev/bin/print-release-notes 0.5.2`) → still finds the real
  repo's `CHANGELOG.md`, proving `REPO_ROOT` resolves two directories
  above the script (`dev/bin/<script>` → repo root), not one.
- A section whose only content is spaces/tabs (no visible characters,
  but not a zero-length line) → non-zero exit, same as a truly empty
  section — proving the trim step treats whitespace-only as empty, not
  just zero-length.
- A fixture with a near-match heading immediately before the target
  (e.g. `## [0.5.2]-draft` followed by its own body, then the real
  `## [0.5.2]` heading and body) → requesting `0.5.2` returns ONLY the
  real section's body, proving the opening match is exact-line equality
  and does not fold the draft heading's body into the result.
- `shellcheck -S warning dev/bin/print-release-notes` clean (Phase 1 exit
  criteria).
- `release-checks` manual verification (not a bats test, per the
  self-test-avoidance risk above): run it once green on this repo; flip
  one bats test to fail and confirm non-zero exit; temporarily shadow
  `shellcheck` off PATH and confirm non-zero exit with the install hint;
  temporarily rename `tests/` and confirm non-zero exit naming the
  missing directory (regression check for the fixed silent-skip
  blocker); confirm the shellcheck file list matches
  `.github/workflows/ci.yml`'s own list plus the two new files this PRD
  adds. Record in the task completion note that these paths were
  verified by direct invocation, not by an automated test, and why
  (mirrors the PRD's own Risk section instruction).

Coverage target: >= 80% branch coverage on `print-release-notes` per
project rule (PRD Success Metrics). **No automated coverage tool is
introduced** (this repo has none for bash today — `tests/README.md`'s
existing tables document coverage by hand-enumerated branch lists, not a
tool like `kcov`/`bashcov`, per the capsule's Component Boundaries
invariant: "Coverage by hand-enumerated branch tables in `tests/README.md`
... those tables must be re-enumerated whenever script branches change").
This design follows that same existing convention rather than introducing
new tooling: `tests/README.md`'s new entry for `print-release-notes` must
enumerate every branch (success; missing CHANGELOG.md; missing version
heading; empty section via adjacent headings; empty section via a single
blank line; newest-version-at-EOF; oldest-version-at-next-heading) against
the bats test that covers it, and the task's completion note states the
resulting percentage by that enumeration, the same way every other script
in this table already does.

## Review log

- Blocker: `$VERSION` was interpolated unescaped into both a `grep` BRE
  and an `awk` ERE pattern — a version containing `.` (always, in semver)
  or `+` (build metadata) would be misinterpreted as regex metacharacters,
  causing false matches or false negatives. Fixed: switched to `grep -F`
  and awk `index()` substring matching throughout — exact string
  comparison, never live pattern matching, for both the existence check
  and the extraction.
- Blocker: `shellcheck skills/**/scripts/*.sh` relies on `shopt -s
  globstar`, which is off by default in bash — `**` behaves like a plain
  `*` (no recursion) without it, silently excluding any skill nested more
  than one level under `skills/`, and a glob matching nothing (with
  `nullglob` also off by default) passes shellcheck a literal unexpanded
  path string, failing with a confusing unrelated error. Fixed: switched
  to `find skills dev/bin lib -type f ...` piped into `shellcheck`, which
  needs no shell option and can't silently fail to recurse.
- Blocker: the missing-bats-runner check was nested inside `if [ -d tests
  ]; then ... fi`, so a missing `tests/` directory itself bypassed the
  entire bats step (runner check included) with exit 0 — a silent skip
  PRD requirement 4 explicitly forbids. Fixed: `tests/` absence is now
  its own unconditional, loud failure, checked first.
- Non-blocker: no coverage tool was named for the PRD's ">=80% branch
  coverage" requirement. Fixed: documented that this repo has no bash
  coverage tool today and follows its existing hand-enumerated-table
  convention (tests/README.md) instead of introducing new tooling.
- Non-blocker: the blank-line-trimming `sed` idiom was correct but
  undocumented and easy to regress silently. Fixed: added a traced
  explanation (leading/trailing trimmed, embedded preserved) plus a
  mandatory inline comment and a dedicated bats test case locking in the
  embedded-blank-line behavior.
- Question: the version-argument calling convention (bare semver vs
  `v`-prefixed) was unstated. Resolved: bare semver only, matching every
  existing CHANGELOG.md heading in this repo and the sibling repo's own
  heading construction; no `v`-prefix normalization, with a test case
  proving a `v`-prefixed argument is correctly rejected as "not found".
dispatch 1 (claude): cardinal-sin 0, blocker 3, non-blocker 2, question 1
- Blocker: `REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"` resolved only
  one directory above the script (`dev/bin/print-release-notes` →
  `dev/bin/..` = `dev`), not the repo root, so the script would look for
  `dev/CHANGELOG.md` instead of the real `CHANGELOG.md`. Fixed:
  `$(dirname "$0")/../..` (two levels up from `dev/bin/`); added a test
  case invoking the script from a different CWD to lock this in.
- Blocker: the `find ... | mapfile` file-enumeration step (replacing the
  earlier `**`-glob draft) introduced a new undeclared Bash 4 dependency
  (`mapfile`) and could silently under-report files on a `find` failure,
  since a process-substitution's exit status isn't propagated to the
  reader. Fixed: dropped `find`/`mapfile` entirely and reused CI's own
  explicit, non-recursive shellcheck file list verbatim (plain argument
  expansion, Bash-3.2-safe), extended with the two files this PRD adds.
- Blocker: the blank-line trim step used `/./,$!d` (any-character) rather
  than whitespace-aware matching, so a section containing only spaces or
  tabs (not a zero-length line) would survive the trim and pass `-z
  "$TRIMMED"` as non-empty — contradicting the PRD's "empty section is an
  error" requirement. Fixed: `sed` patterns now use `[^[:space:]]` /
  `[[:space:]]*` so an all-whitespace line is trimmed and treated as
  empty, same as a truly blank line; added a dedicated whitespace-only
  test case.
- Non-blocker: `grep -qF "$HEADING"` (substring search anywhere in the
  file) and the awk `index($0, heading) == 1` extraction (line-start
  match) are two different match rules — a heading mentioned mid-prose
  could pass the `grep` existence check while the awk pass never finds an
  actual heading line, reporting "empty section" instead of the more
  accurate "not found". Recorded, not fixed: this repo's real
  `CHANGELOG.md` never embeds a `## [x.y.z]` string outside a genuine
  heading line, so the mismatch is theoretical for current content; worth
  tightening if `CHANGELOG.md` content conventions ever change.
- Non-blocker: the manual-verification list for `release-checks` doesn't
  include a pass with `tests/` present but the bats runner missing
  (distinct from the `tests/`-absent case), nor a pass where shellcheck
  is on PATH but actually reports a real finding in an in-scope file.
  Recorded, not fixed: the design's existing four manual-verification
  cases already cover the fixed silent-skip blocker; these two additional
  cases are a worthwhile but non-blocking strengthening for whoever
  implements the task.
- Non-blocker: the coverage-table "branch" list in Test strategy outline
  conflates distinct scenarios that hit the same code branch (adjacent-
  heading-empty and single-blank-line-empty both hit the same `-z
  "$TRIMMED"` branch) and omits the missing-argument path from the
  denominator. Recorded, not fixed: the task's `tests/README.md` entry
  should enumerate actual code branches (not bats scenarios 1:1) when
  written; this is a documentation-precision note for that task, not a
  design defect.
dispatch 2 (codex): cardinal-sin 0, blocker 4, non-blocker 3, question 0
- Blocker: the awk opening match used `index($0, heading) == 1`
  (prefix/substring test), which also matched a near-miss heading line
  like `## [0.5.2]-draft` as if it were the real `## [0.5.2]` heading —
  the draft section's own body would be silently folded into the
  requested version's output, violating the exact-match contract. Fixed:
  changed the opening match to `$0 == heading` (exact full-line
  equality); the next-heading detection correctly stays a prefix test
  via `index($0, "## [") == 1`, since any following `## [...]` heading
  line (draft-suffixed or not) is the correct place to stop. Added a
  dedicated near-match-heading test case.
- Non-blocker: a non-empty `CDPATH` (e.g. `CDPATH=.`) can make `cd`'s
  output print the resolved directory on an extra line, which `pwd`'s
  own output would then be appended to inside `REPO_ROOT`'s command
  substitution, corrupting the path. Recorded, not fixed: this is a
  caller-environment misconfiguration outside this script's control,
  shared by every other `cd ... && pwd` idiom already in this repo
  (`dev/bin/release`, `dev/bin/release-checks`); fixing it here alone
  (e.g. `unset CDPATH` inside the script) would be inconsistent with
  those existing scripts and is better addressed repo-wide if it ever
  surfaces in practice.
- Question: dispatch 3 noted dispatch 2's logged tally said "blocker 4"
  while only 3 blockers were quoted back to it verbatim in its prompt
  package (the prompt summarized 3 for brevity instead of repeating the
  full log). Resolved: no missing finding — dispatch 2's actual review
  log above correctly lists and fixed 3 distinct blockers (REPO_ROOT,
  find/mapfile, whitespace-only trim); the dispatch-2 summary line's
  count of 4 was a miscount in that line only, corrected here to 3.
dispatch 3 (codex): cardinal-sin 0, blocker 1, non-blocker 1, question 1
