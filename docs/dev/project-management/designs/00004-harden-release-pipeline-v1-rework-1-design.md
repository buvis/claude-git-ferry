# Design: 00004 rework cycle 1 — CHANGELOG heading matching

Source review: docs/dev/project-management/reviews/00004-harden-release-pipeline-v1-review-1.md (head_sha 88643c4c50b42ff48c6033263b11652fbe54c22a)

## Architecture fit

Prior fix: none - there was no prior rework fix.

This is cycle 1, so no earlier rework introduced the CRITICAL. The defect was
introduced by the PRD's own build phase, and the design doc it followed
(`00004-harden-release-pipeline-v1-design.md`, `## Interfaces & contracts`) is
where it originates: that contract specified exact full-line equality
(`$0 == heading`, `grep -qxF`) as a *fix* for a different problem — dispatch 3's
blocker about `## [0.5.2]-draft` folding a draft body into the real section. The
fix was correct about the draft case and wrong about the whole file: it never
checked what a real heading in this repo's `CHANGELOG.md` looks like. Every
released heading carries a date suffix (`## [0.5.2] - 2026-12-10`,
`CHANGELOG.md:14`), so exact full-line equality matches none of them.

Evidence from the CRITICAL row (R2, `[3/4]`, BLAKE/BOB/CARL), re-verified by the
orchestrator this cycle:

```
$ dev/bin/print-release-notes 0.5.2
Error: no CHANGELOG section for version 0.5.2   (exit 1)
```

`[Unreleased]` is the only heading the current matcher can reach, and it is the
one heading a release never needs. The PRD's two named consumers — the
`claude-plugins` publish step and the attended tag backfill — would both fail on
the real file for every version.

The CRITICAL was **introduced** by the build phase (commit `3f867ea`), not merely
exposed by it: `88842ac` shipped `grep -qF` (substring, which *would* have matched
a dated heading), and `3f867ea` narrowed it to `grep -qxF` plus `$0 == heading`.
The work range this cycle reviewed is `2e5e460..88643c4`; the files it touched
for this PRD are `dev/bin/print-release-notes` (+42), `dev/bin/release-checks`
(+27/-), `tests/print-release-notes.bats` (+292) and `tests/README.md` (+29/-).

The 🟠 rows R6 and R7 are the same defect seen from the test side: no fixture
uses the dated format, which is exactly why 72 green tests did not catch it. They
are designed here together with R2, because fixing the matcher without pinning
the real format would let the defect return on the next "tighten the match" edit.

The rework stays inside the same hook boundary as the PRD: one script
(`dev/bin/print-release-notes`) and its bats suite. `dev/bin/release` and the
shared `release-plugin` are untouched.

## Module placement

- `dev/bin/print-release-notes` — edit in place: replace the two-stage
  `grep -qxF` existence check plus `$0 == heading` awk extraction with one awk
  pass implementing the heading-match predicate below; fix the final `printf`.
- `tests/print-release-notes.bats` — edit in place: correct the header comment,
  add the dated-heading cases, the repeated-heading case and the trailing-newline
  case. Existing cases stay, including the `-draft` rejection, which the new
  predicate must still satisfy.
- `tests/README.md` — re-enumerate the `dev/bin/print-release-notes` branch table
  for the new branch set (the table is this repo's coverage convention; the
  capsule's Component Boundaries invariant requires re-enumeration whenever
  script branches change). Four counters go stale with that re-enumeration and
  must all be updated in the same edit: `Branches (8 total):` (`tests/README.md:189`),
  `**Coverage: 8/8 = 100%**` (`:202`), the Summary row
  `| dev/bin/print-release-notes | 8 | 8 | 100% | yes |` (`:221`), and the prose
  line "All eight scripts/files meet the 80% target. Two branches remain
  uncovered" (`:223`).

No new files. No new dependencies. No CHANGELOG entry (maintainer tooling, per
the PRD's own scope note).

## Interfaces & contracts

### Heading-match predicate (the sole contract for the CRITICAL fix)

Closes: R2 — "`print-release-notes` cannot extract any real CHANGELOG section. It
opens a section only on exact full-line equality with `## [<version>]` ... Every
real heading in CHANGELOG.md carries a date suffix, for example
`## [0.5.2] - 2026-12-10`."

Closes: R6 / R7 — "No test uses the repo's actual dated heading format
`## [X.Y.Z] - YYYY-MM-DD`" / "Test suite only exercises synthetic undated
headings, missing Keep a Changelog dated headings and masking real-repo
extraction failure."

A CHANGELOG line **opens** the section for `$VERSION` when BOTH hold:

1. The line begins with the literal `## [<version>]` (built as
   `HEADING="## [$VERSION]"`) — the closing `]` is part of the literal and is
   load-bearing, so requesting `0.5` does not open `## [0.5.0]`.
2. The **remainder** of the line after that literal prefix is either
   whitespace-only (including empty), **or** exactly the Keep a Changelog date
   suffix: whitespace, `-`, whitespace, an ISO `YYYY-MM-DD` date, optional
   trailing whitespace. Nothing else opens a section.

Condition 2 is a **closed whitelist, not a boundary test.** An earlier draft of
this design accepted "whitespace followed by anything", which still let
`## [0.5.2] - draft` open the section — and if such a line sat above the
canonical `## [0.5.2] - 2026-12-10`, the extractor would return the *draft* body
with exit 0, which no test asserting only non-emptiness would catch. Requiring
the date shape closes that: `## [0.5.2] - 2026-12-10` opens, while both
`## [0.5.2]-draft` and `## [0.5.2] - draft` do not. `## [Unreleased]` still opens
(its remainder is empty).

`$VERSION` is still never interpreted as a pattern: the comparison is `substr()`
string equality against a literal, and only the *remainder* is tested against
patterns the script author wrote.

The section **ends** at the first following line whose first three characters are
`## [` (prefix test via `index()`, unchanged), or at EOF.

Exact implementation to write:

```bash
#!/usr/bin/env bash
# Prints the CHANGELOG.md section body for one version.
# Usage: dev/bin/print-release-notes <version>   (version WITHOUT brackets, e.g. 0.5.2)
#
# A heading opens the section when the line starts with the literal
# "## [<version>]" AND the rest of the line is either whitespace-only or exactly
# the Keep a Changelog date suffix " - YYYY-MM-DD". So "## [0.5.2]",
# "## [Unreleased]" and "## [0.5.2] - 2026-12-10" match, while "## [0.5.2]-draft"
# and "## [0.5.2] - draft" do not. The section ends at the next "## [" line or at
# EOF, so the newest section ends at the next heading and the oldest ends at EOF.
# Leading and trailing blank-or-whitespace-only lines are trimmed; embedded blank
# lines are preserved.
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "Usage: print-release-notes <version>" >&2
  exit 1
fi

VERSION="$1"
REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CHANGELOG="$REPO_ROOT/CHANGELOG.md"

if [ ! -f "$CHANGELOG" ]; then
  echo "Error: $CHANGELOG not found" >&2
  exit 1
fi

# HEADING travels through the environment, not through `awk -v`, because -v
# interprets backslash escapes in the value.
export HEADING="## [$VERSION]"

set +e
NOTES=$(awk '
  BEGIN { heading = ENVIRON["HEADING"]; hlen = length(heading) }
  function opens(line,   rest) {
    if (substr(line, 1, hlen) != heading) return 0
    rest = substr(line, hlen + 1)
    if (rest ~ /^[[:space:]]*$/) return 1
    return (rest ~ /^[[:space:]]+-[[:space:]]+[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9][[:space:]]*$/)
  }
  !found && opens($0) { found = 1; next }
  found && index($0, "## [") == 1 { exit }
  found { print }
  END { if (!found) exit 9 }
' "$CHANGELOG")
awk_status=$?
set -e

if [ "$awk_status" -eq 9 ]; then
  echo "Error: no CHANGELOG section for version $VERSION" >&2
  exit 1
fi
if [ "$awk_status" -ne 0 ]; then
  echo "Error: failed to read $CHANGELOG (awk exit $awk_status)" >&2
  exit 1
fi

# Trim leading/trailing blank-or-whitespace-only lines only; embedded blank lines
# are preserved.
TRIMMED=$(printf '%s' "$NOTES" | sed -e '/[^[:space:]]/,$!d' -e ':a' -e '/^[[:space:]]*\n*$/{$d;N;ba' -e '}')

if [ -z "$TRIMMED" ]; then
  echo "Error: CHANGELOG section for $VERSION is empty" >&2
  exit 1
fi

printf '%s\n' "$TRIMMED"
```

Four contract changes beyond the predicate, each closing a row of the same
review, all inside the same rewritten function:

- `!found &&` guards the opening rule, so a second identical heading falls
  through to the stop rule and ends the section instead of re-opening it. Closes
  Bob's `dev/bin/print-release-notes:29` row ("A repeated version heading
  bypasses the stop check, so the extractor merges two sections into one release
  note"), which `consolidate_findings.py` folded into R2.
- `printf '%s\n'` restores the trailing newline the original design contract
  specified. Closes R1 `[4/4]`.
- `ENVIRON["HEADING"]` replaces `awk -v heading=`, so a backslash in the value is
  not expanded. Closes R3 `[2/4]`.
- The single awk pass replaces the `grep` existence check, so "no such heading"
  (exit 9) and "could not read the file" (any other non-zero) are distinct
  diagnostics instead of a grep diagnostic followed by a misleading
  version-not-found line.

**Error contract:** exit 0 with the body on stdout, or exit 1 with empty stdout
and **exactly one stderr line from this script** for: wrong argument count,
missing `CHANGELOG.md`, no heading for `$VERSION`, or an empty/all-whitespace
section.

The awk read-failure branch is the one exception and must not be written as a
one-stderr-line case: awk emits its own diagnostic first (`awk: fatal: cannot
open file ...`, exit 2) and this script's message follows it, so that path
produces **two** stderr lines. Every existing error test asserts
`[ "${#stderr_lines[@]}" -eq 1 ]`, so a test written against that branch on the
one-line assumption would fail. awk's diagnostic is deliberately not suppressed
(`2>/dev/null` would swallow the only description of what actually went wrong).
Consequence for coverage: the awk-read-failure branch is listed in
`tests/README.md` as **uncovered, with the reason** — it is unreachable in
practice behind the `[ ! -f "$CHANGELOG" ]` guard above it, and forcing it in a
test would mean creating an unreadable file, which is not portable across the
CI runners this suite targets. It is never counted as covered.

### Test contract additions

Each is a new `@test` in `tests/print-release-notes.bats`, using the existing
`make_fixture_repo` helper:

1. `print-release-notes: dated Keep a Changelog heading opens the section` —
   fixture `## [0.5.2] - 2026-12-10` / `Fixed a bug.` / blank / `## [0.5.1] - 2026-10-25` / `Older.`;
   request `0.5.2`; expect exit 0 and `Fixed a bug.`.
2. `print-release-notes: dated oldest section ends at EOF` — two dated headings;
   request the older; expect its body.
3. `print-release-notes: dated heading does not match a shorter version prefix` —
   fixture `## [0.5.0] - 2026-10-10`; request `0.5`; expect exit 1, empty stdout,
   one stderr line.
4. `print-release-notes: draft-suffixed heading still does not open the section` —
   the existing `-draft` fixture, kept, now asserted against the new predicate.
4b. `print-release-notes: a space-separated draft heading does not supply the body` —
   fixture `## [0.5.2] - draft` / `Draft body.` / blank / `## [0.5.2] - 2026-12-10` /
   `Real body.`; request `0.5.2`; expect exit 0 and exactly `Real body.`. This is
   the case the whitespace-boundary predicate got wrong and the date-shape
   whitelist fixes; asserting the exact body (not just non-emptiness) is what
   makes it catch a regression.
4c. `print-release-notes: the real-CHANGELOG inventory parse matches exactly what the extractor opens` —
   run the pinned `sed` parse of case 7 against a fixture containing
   `## [Unreleased]`, `## [0.5.2] - 2026-12-10`, `## [0.5.1]-draft` and a
   **tab-delimited** dated heading (`## [0.4.0]<TAB>-<TAB>2026-08-26`), and assert
   it yields exactly `0.5.2` and `0.4.0`. The parse is itself test-covered rather
   than trusted, because case 7's whole value depends on it, and the tab heading is
   what pins the parse to the predicate's own whitespace rule — an inventory
   narrower than the predicate skips supported headings silently.
5. `print-release-notes: repeated identical heading does not merge two sections` —
   fixture with `## [0.2.0]` / `First body.` / blank / `## [0.2.0]` / `Second body.`;
   request `0.2.0`; expect exit 0 and exactly `First body.`.
6. `print-release-notes: successful output ends with exactly one newline` —
   redirect stdout to a file and assert its last byte is `\n` (bats `$output`
   strips trailing newlines, so this must not use `$output`).
7. `print-release-notes: every released version in the real CHANGELOG.md extracts` —
   run the real `dev/bin/print-release-notes` (not the fixture symlink) for each
   **released** version in the repo's own `CHANGELOG.md`, asserting exit 0 and
   non-empty stdout for each. This is the test whose absence let R2 ship: it binds
   to the real input format rather than to a fixture the implementation also
   authored. Three details are load-bearing:

   - **The parse expression is fixed here, not left to the implementer:**
     `sed -n 's/^## \[\([0-9][^]]*\)\][[:space:]][[:space:]]*-[[:space:]][[:space:]]*[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9][[:space:]]*$/\1/p' "$BATS_TEST_DIRNAME/../CHANGELOG.md"`.
     Three parts are load-bearing. The leading `[0-9]` class **excludes
     `## [Unreleased]`**. The `[[:space:]][[:space:]]*` runs on both sides of the
     dash make the inventory accept **exactly the same whitespace the awk
     predicate accepts** — a single literal space on each side would skip a
     tab-delimited dated heading that the extractor itself opens, so case 7 could
     stay green while silently never testing that heading. The two expressions
     must describe one set of lines; whenever one is widened, so is the other.
     The anchored ` - YYYY-MM-DD$` tail restricts the
     inventory to **canonical released headings**, which is what keeps a
     hand-written draft heading out of it: a looser `\].*` tail would extract
     `0.5.2` from `## [0.5.2]-draft`, and if that were the only heading for a
     pending version the test would call the extractor, correctly get exit 1, and
     turn the release gate red over a heading this design deliberately rejects.
     The parse must recognise exactly the headings the predicate opens.
   - **`Unreleased` is deliberately out of scope.** Its body is legitimately empty
     for the whole window between a release and the next changelog entry — the
     shared `release-plugin` inserts each new dated heading directly below it — so
     asserting exit 0 for `Unreleased` would make the suite red in the repo's
     normal post-release state, and `dev/bin/release-checks` runs the whole suite
     as the release gate, so that red would block the next release.
   - **The test must not pass vacuously.** Before the loop, assert the parsed list
     is non-empty and holds at least the newest released version, e.g.
     `[ "${#versions[@]}" -ge 3 ]` and a membership check for the first parsed
     heading. A parse that silently matches nothing would make this test green
     while covering nothing — the same shape as the defect under repair.

## Data flow

Unchanged in shape: `CHANGELOG.md` → one awk pass (match, extract, signal
not-found via exit 9) → `sed` trim → stdout, or a one-line stderr diagnostic and
exit 1. One process fewer than before (the `grep` pre-check is gone), and the
not-found signal now travels as an exit code rather than as a second scan.

## Reuse inventory

- `claude-plugins/scripts/release-plugin:77` (sibling repo) — the `found`-flag
  awk state machine this extractor is modeled on. Its literal `[Unreleased]`
  pattern matches by regex because that string has no metacharacters; this
  script still cannot reuse that form for a caller-supplied `$VERSION`, so only
  the state-machine shape is reused, not the match rule. Unchanged from the
  original design's finding.
- `nothing found, greps tried:` `rg -n 'awk' dev/bin/ skills/ tests/helpers/` —
  the only other awk uses in this repo are two
  `skills/catchup/scripts/github-state.sh` field extractions (`{print $1}`), not
  section extraction; `rg -n 'substr|match|index|section|heading|extract' tests/helpers/common.bash`
  returned nothing, so there is no existing heading-matching helper to reuse.
  (Control: `rg -n 'awk' dev/bin/` returns the line under repair, proving the
  pattern works.)
- `tests/print-release-notes.bats:20` `make_fixture_repo` — the existing fixture
  helper is reused verbatim by every new case; no new test scaffolding.
- `set -euo pipefail` — already this repo's convention in `dev/bin/*`; the
  `set +e` / `set -e` window around the awk call is the narrowest way to read an
  exit code under it, and is scoped to that one statement.

## Alternatives considered

1. **Smallest diff: revert `3f867ea` back to `grep -qF` plus
   `index($0, heading) == 1`.** Two lines. It makes dated headings work
   immediately. Rejected: it re-opens exactly the blocker dispatch 3 of the
   original design closed — `## [0.5.2]-draft` would again fold a draft body into
   the real section — and it leaves the `grep`/`awk` match-rule mismatch the
   original Review log already recorded as a non-blocker. Trading a CRITICAL for
   a reintroduced blocker is not a fix.
2. **Prefix match plus a whitespace-or-EOL boundary test, in one awk pass
   (CHOSEN).** Satisfies both constraints at once: dated headings open, suffixed
   near-misses do not. The extra size over option 1 buys the `-draft` rejection,
   the repeated-heading guard, and the collapse of two scans into one with
   distinguishable not-found and read-failure exits.
3. **Parse the heading into fields and compare field 2 after stripping
   brackets** (`$2 == "[" VERSION "]"`). Rejected: awk's default field splitting
   collapses runs of spaces and tabs, so a bare `$2` comparison is not fragile
   about spacing — it is too *permissive* in a way that matters here. It accepts
   indentation (`  ## [0.5.2]`) and any trailing content whatever, which the
   column-one `## [` close rule does not recognise as a section end, so an
   indented heading would open a section that the following heading never closes.
   The literal prefix plus the date-shape whitelist keeps the open and close
   rules describing the same set of lines.

Chosen: option 2.

## Risks & edge cases

- **Any heading outside the two whitelisted shapes does not open a section** —
  `## [0.5.2]- 2026-12-10` (no space before the dash), `## [0.5.2] - draft`,
  `## [0.5.2] (2026-12-10)`, or a non-ISO date. Deliberate and fail-closed: exit 1
  with a clear message, never the wrong body. This repo's CHANGELOG is written by
  the shared `release-plugin`, which emits `## [$ver] - $(date +%F)`, so the
  canonical shape is guaranteed for every heading the release path creates. The
  cost is that a hand-written heading in a different format needs the predicate
  widened; that is the intended direction, because the alternative — accepting
  anything after a space — is exactly the hole that let a draft heading supply a
  release's notes.
- **`[Unreleased]` is still reachable** by passing `Unreleased`, unchanged, which
  is what the sibling repo's own bump step reads.
- **The real-CHANGELOG test (case 7) couples the suite to repository content.**
  Adding a *released* version heading with an empty body would turn it red. That
  is the intended pressure — an empty section for a released version is exactly
  what the PRD calls "an error, not empty notes" — so the test asserts only exit 0
  and non-empty stdout, never specific bodies. **`[Unreleased]` is the explicit
  exception and is excluded by the parse:** an empty `[Unreleased]` is the correct
  steady state after every release, not a defect, and asserting on it would make
  the release gate block the next release.
- **Next likely changes:** (1) the `claude-plugins` publish step starts calling
  this script with `--notes-file -`; the restored trailing newline is what makes
  that pipe clean. (2) The attended tag backfill loops it over every existing
  tag; with dated headings now matching, that loop can actually run, and the
  empty-section error is what makes it stop rather than publish blank notes.
  Neither is boxed in by this design: both consume the same stdout/exit contract.
- **`sed` trim idiom is unchanged** and still has no test-visible behavior
  change; the embedded-blank-line case already locks it in.

## Test strategy outline

- The nine new cases above (1-7 plus 4b and 4c), plus every existing case kept
  green.
- `shellcheck -S warning dev/bin/print-release-notes` clean, and
  `shellcheck --shell=bash -S warning tests/print-release-notes.bats` clean (both
  are already in the `dev/bin/release-checks` gate this PRD added).
- `tests/lib/bats-core/bin/bats tests/` green — the whole suite, since
  `release-checks` runs it.
- `dev/bin/print-release-notes 0.5.2` run by hand against the repo's real
  `CHANGELOG.md`, expecting the 0.5.2 body and exit 0. This is the direct
  reproduction of R2 and the one check that proves the blocker closed; it must be
  recorded in the task's completion note with its output.
- `tests/README.md` branch table re-enumerated for the new branch set: argument
  count; missing CHANGELOG; no opening heading (exit 9); heading opens (one
  branch, two boundary arms — end-of-line and whitespace — tested by the undated
  and dated cases respectively); suffixed near-miss does not open; repeated
  heading does not re-open; section ends at next heading; section ends at EOF;
  trimmed section empty; trimmed section non-empty. The "heading opens" branch now
  carries a third arm — the dated-suffix whitelist — tested by cases 1, 2 and 4b,
  with 4 and 4c pinning what it rejects. That is **10 covered
  branches**, plus the awk-read-failure branch listed as uncovered with its
  reason (see the error contract above) — never counted as covered. The
  completion note states the resulting percentage by that enumeration, as every
  other table in the file does.

## Review log

- Blocker: test case 7 looped over every `## [` heading in the real
  `CHANGELOG.md`, which includes `## [Unreleased]`. That body is legitimately
  empty for the whole window between a release and the next changelog entry (the
  shared `release-plugin` inserts each new dated heading directly below it), so
  the case would go red in the repo's normal post-release state — and
  `dev/bin/release-checks` runs the whole suite as the release gate, so that red
  would block the next release. Fixed: the parse expression is now pinned in the
  design and its leading `[0-9]` class excludes `Unreleased`; the Risks section
  records that an empty `[Unreleased]` is the correct steady state, not a defect.
- Blocker: the restated error contract claimed "exactly one stderr line" for every
  error path including the new awk read-failure branch, but awk writes its own
  `awk: fatal: cannot open file` diagnostic first, so that path emits two lines —
  and every existing error test asserts exactly one. The branch was also listed as
  covered in the test strategy while none of the seven test additions exercised it,
  which is the same claim-coverage-you-do-not-have failure R7 exists to close.
  Fixed: the contract now scopes the one-line guarantee to this script's own
  message, states the two-line read-failure path explicitly, keeps awk's
  diagnostic rather than suppressing it, and lists that branch as uncovered with
  its reason instead of counting it.
- Blocker: case 7, the suite's only real-format guard, could pass vacuously — the
  design named no parse expression and no assertion on the parsed list, so a parse
  matching nothing would run the loop zero times and go green. Fixed: the parse is
  pinned and two guard assertions are required (the list is non-empty with a
  minimum count, and it contains the newest released version).
- Non-blocker: the opening rule now tolerates a whitespace-delimited suffix while
  the closing rule still requires the exact bytes `## [` at column 1, so
  `##[0.5.1]`, `## 0.5.1` or a leading-space heading does not close a section and
  two releases would merge into one note. Recorded, not fixed: the fail direction
  is a merged over-long note rather than a wrong-version note, and this repo's
  CHANGELOG is written by the shared `release-plugin`, which always emits the
  canonical form.
- Non-blocker: the `awk_status -ne 0` arm reports any non-zero, non-9 status as a
  CHANGELOG read failure, so a missing awk (127) or a signal kill (128+n) is
  misattributed. Recorded, not fixed: the diagnostic still names the real exit
  code, so the failure is diagnosable, and no path in this repo can reach it with
  awk absent (the bats suite itself would not run).
- Question: two of the enumerated branches ("dated heading opens", "undated
  heading opens") are the two arms of one boundary test, not distinct code
  branches, which would inflate the coverage denominator. Resolved in place: the
  test-strategy enumeration now counts them as one branch with two boundary arms,
  giving 10 covered branches.
- Question: condition 1 of the predicate quoted the shell assignment
  `HEADING="## [$VERSION]"` as if it were the literal to match. Recorded: the
  literal is `## [<version>]`; the surrounding code block in the same section
  shows the assignment unambiguously, so no prose change was made.
dispatch 1 (claude): cardinal-sin 0, blocker 3, non-blocker 3, question 2
- Blocker: the predicate's condition 2 accepted "whitespace followed by anything",
  so `## [0.5.2] - draft` opened the section. With such a line above the canonical
  `## [0.5.2] - 2026-12-10`, awk would open the draft, stop at the dated heading,
  and return the *draft* body with exit 0 — and case 7, which asserts only
  non-emptiness, would accept it. Fixed: condition 2 is now a closed whitelist
  (whitespace-only, or whitespace `-` whitespace `YYYY-MM-DD`), with the awk
  `opens()` body, the script header comment and the Risks section all updated to
  match, plus new case 4b asserting the exact canonical body against a spaced-draft
  fixture.
- Blocker: case 7's pinned `sed` parse used a `\].*` tail, which extracts `0.5.2`
  from `## [0.5.2]-draft`. For a pending version whose only heading is a draft, the
  test would inventory it, call the extractor, correctly get exit 1, and turn the
  release gate red over a heading this design deliberately rejects. Fixed: the
  parse is anchored to ` - YYYY-MM-DD$`, so the inventory recognises exactly the
  headings the predicate opens, and new case 4c tests the parse itself against a
  fixture holding `Unreleased`, a dated release and a draft.
- Non-blocker: exit 9 is not reserved by POSIX, so a future awk could in principle
  use it for its own failure. Recorded, not fixed: the `set +e` capture already
  distinguishes awk's documented fatal code (2), and the suggested alternative —
  an in-band marker line in awk's stdout that the script must then strip — trades
  a theoretical code collision for a real new failure mode (a CHANGELOG line that
  equals the marker).
- Non-blocker: case 6 checks only that the last byte is a newline, so output ending
  in two newlines would pass. Recorded, not fixed: `printf '%s\n'` over a
  `sed`-trimmed value cannot emit two, and the trailing-blank-line trim is already
  pinned by its own case.
- Non-blocker: case 7's "contains the newest released version" guard compares the
  parsed list against its own first element, so a parse that skipped the newest
  release and found three older ones would still pass. Recorded, not fixed: new
  case 4c now tests the parse against a controlled fixture, which is the stronger
  form of the same check.
- Non-blocker: option 3 in Alternatives was rejected on the wrong grounds (awk's
  default field splitting does collapse space runs). Fixed in place rather than
  deferred, since a wrong rationale in a design doc misleads the next reader: the
  rejection now cites the real defect — bare `$2` accepts indentation and arbitrary
  trailing content that the column-one `## [` close rule does not recognise.
dispatch 2 (codex): cardinal-sin 0, blocker 2, non-blocker 4, question 0
- Blocker: the awk predicate and the case-7 inventory `sed` parse disagreed about
  whitespace. The predicate accepts runs of spaces or tabs around the dash
  (`[[:space:]]+`), while the parse required exactly one literal space on each
  side, so a tab-delimited dated heading the extractor opens would be skipped by
  the inventory — case 7 could stay green while silently never testing it. Fixed:
  the parse now uses `[[:space:]][[:space:]]*` on both sides, case 4c gains a
  tab-delimited dated heading and asserts the inventory includes it, and the design
  states the standing rule that the two expressions describe one set of lines.
  Verified by running both against a fixture holding Unreleased, a space-dated
  release, a tab-dated release, a hyphen-draft and a space-draft: the inventory
  yields exactly `0.5.2 0.4.0`, the extractor opens both and rejects both drafts.
- Verification: dispatch 3 confirmed both dispatch-2 blockers closed.
dispatch 3 (codex): cardinal-sin 0, blocker 1, non-blocker 0, question 0
result: ok
