---
prd: docs/dev/project-management/prds/wip/00006-plugin-consistency-lint-v1.md
review: 1
date: 2026-12-14
head_sha: 9e881796d677d89313d2d457506c430e7e171cc9
codex_thread_id: 01a27265-b9fe-7db2-bab2-102c36c43800
reviewers: alice,blake,bob,carl
agents:
  alice: available
  blake: available
  bob: available
  carl: available
dispatch_rows:
  bob: 8ba33234
  carl: 06f6f0ce
---

# Review: 00006-plugin-consistency-lint-v1

Diff range: `07c1b9124228799c4fa04b7d2094d420ae7fad22..9e881796d677d89313d2d457506c430e7e171cc9`

codex_rung_guard: not fired

## Review Summary

Cycle id: `00006c1`. Full review (cycle 1). Context pack: ok. Consensus engine: legacy. Doubt reviewer: codex (Bob), inlined prompt (209349 bytes; the dispatch row's `prompt_bytes` measured the staged render and understates it). Carl backend: copilot. Eve: not active (doubt reviewer resolved to codex, no codex-implemented tasks).

All four reviewers produced usable output on their first dispatch; no retries, no fallbacks. Mechanical test checks ran and found nothing: the tautological-shape detector examined 0 test functions (the suite is bats, not python) and the fail-first replay was skipped as non-python. No settled-decisions ledger exists for this PRD, so cycle 1 ran without `--ledger`.

Agreement is strongest on two points: the design-mandated test sub-cases that were never written (4/4 reviewers), and the `check_version` duplication plus the functions over 50 lines (4/4 and 2/4). Three reviewers independently found the `SCRIPT_REF_RE` nested-path truncation. The fail-open behavior on missing version sources (marketplace.json, CHANGELOG.md, README.md) was raised by Blake, Bob and Carl in different wordings.

The implementation itself works: `dev/bin/lint-plugin` prints `LINT: ok` on the real repo, the 121-test bats suite is green, shellcheck is clean, and the script is wired into both shellcheck lists and the ubuntu-only CI step.

Consolidation note: `consolidate_findings.py` merged several rows on file-path suffix stripping. Row R2 in particular folds Blake's, Bob's and Carl's fail-open findings onto Alice's duplication finding because all cite `dev/bin/lint-plugin`; the decision gate treats the fail-open content as part of that row.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [4/4] | 🟠 | Design-mandated tests are missing. bad-frontmatter has one sub-case (unclosed block) with no fixtures or tests for missing `name:`, missing `description:`, or `name` != directory. sourced-lib-exempt has only the positive case, with none of the three required negative cases: same-skill basename path-exactness, other-skill same-basename scoping, non-anchored `source ./lib/foo.sh`. Those negatives are the blocker-level contract (design dispatch 3), and no test proves them; the tests/README.md coverage table (23/27 = 85%) omits them as branches. version-skew also covers only plugin-vs-CHANGELOG, not plugin-vs-marketplace (tests/README.md:263-265, 270). | tests/lint-plugin.bats:52 | 2 | ALICE, BLAKE, BOB, CARL |
| R2 | [4/4] | 🟠 | `check_version` repeats the plugin.json and marketplace.json blocks almost line for line (dev/bin/lint-plugin:192-216). A `read_json_version` helper that sets a value and an ok flag would remove the duplication and also fix the function-size issue. Merged with the fail-open findings on the same file: a missing marketplace.json, a missing CHANGELOG.md, a CHANGELOG with no released heading, and a missing README.md each silently skip their check and can still print `LINT: ok`. | dev/bin/lint-plugin:192 | 3 | ALICE, BLAKE, BOB, CARL |
| R3 | [3/4] | 🟠 | `SCRIPT_REF_RE` has no `/` in its character class, so a legitimate reference such as `${CLAUDE_SKILL_DIR}/scripts/lib/x.sh` extracts as `lib`. That path then fails with a false "which is a directory, not a script" violation. The `"$d" == "$ref/"*` prefix hack in the reverse scan (dev/bin/lint-plugin:109-114) hides this from the orphan report. This matches the pinned regex but contradicts the design's own "referenced `scripts/<rel-path>`" prose. No nested reference exists in the repo today. Either allow `/` in the regex or document the limit in the header comment. Also merged: a skill whose SKILL.md is missing skips its reverse scan entirely. | dev/bin/lint-plugin:30 | 3 | ALICE, BLAKE, BOB |
| R4 | [2/4] | 🟡 | Three functions exceed 50 lines. `check_readme_table` is about 67, `check_version` about 60, and `check_script_ref_reverse` about 55 (dev/bin/lint-plugin:274-340, 211-270, 105-159 in diff coordinates; disk lines 247-313, 184-243, 78-132). Simplification: extract the README row scan, a `read_json_version <file> <jq-filter> <label>` helper, and the exemption-collection loop. | dev/bin/lint-plugin:184 | 3 | ALICE, BOB |
| R5 | [2/4] | ⚪ | The header comment of tests/lint-plugin.bats:5 still says "dev/bin/lint-plugin does not exist yet, so every test must fail red". That is stale now that the script exists. | tests/lint-plugin.bats | 1 | BLAKE, BOB |
| R6 | [1/4] | 🟠 | The reverse scan treats a referenced directory as covering every file beneath it. The directory fixture pins this exception even though the design requires an exact path match and a separate finding for each orphan file. | dev/bin/lint-plugin:114 | general | BOB |
| R7 | [1/4] | 🟠 | Task 1 fixture trees omit required sub-cases for missing name, missing description, and name-directory mismatch | tests/fixtures/lint-plugin/bad-frontmatter/skills/sample/SKILL.md:1 | 1 | CARL |
| R8 | [1/4] | 🟡 | The coverage figure is optimistic. tests/README.md:305 reports 85% over 27 enumerated branches. It leaves out the exemption-resolution logic (dev/bin/lint-plugin:94-106) and the `jq` failure path for marketplace.json. Row 27 (README missing, check skipped) counts as "covered" only incidentally, via fixtures that have no README. Enumerate the exemption branches and the marketplace.json failure path. | tests/README.md:305 | 3 | ALICE |
| R9 | [1/4] | 🟡 | The readme-table set-compare is two hand-rolled nested loops with `found` flags (dev/bin/lint-plugin:290-312). Behavior-preserving replacement: build one newline-joined string of names and one of dirs, and test membership with `grep -qxF`, or use an associative array. | dev/bin/lint-plugin:290 | 3 | ALICE |
| R10 | [1/4] | 🟡 | `mapfile` is used at dev/bin/lint-plugin:54 and :87. It is a bash 4+ builtin, so the script fails on macOS system bash 3.2. No other script in the repo uses it. CI is unaffected, since the lint step is ubuntu-only and macOS runners ship newer bash. A contributor running `dev/bin/lint-plugin` locally with the system bash would get a hard failure. | dev/bin/lint-plugin | 1 | BLAKE |
| R11 | [1/4] | 🟡 | A blank `name:` passes frontmatter validation because the mismatch check requires a nonempty value. Check key presence separately and compare every present value with the directory name. | dev/bin/lint-plugin:177 | 3 | BOB |
| R12 | [1/4] | 🟡 | The source scan lets a file exempt itself and compares unnormalized paths. A valid anchored `./lib/foo.sh` reference can flag its helper, while an orphan that sources itself can pass. Resolve the target within the same skill and require a distinct sourcing file. | dev/bin/lint-plugin:94 | 3 | BOB |
| R13 | [1/4] | 🟡 | `mapfile` hides producer failures from `grep` and `find`, while unguarded reads can abort before the summary under `set -e`. Capture producer status explicitly and report read failures while continuing the other checks. | dev/bin/lint-plugin:54 | 3 | BOB |
| R14 | [1/4] | 🟡 | `jq -r` plus command substitution strips trailing newlines from version values, so `"1.0.0\n"` can pass. Other multiline values can print several lines for one violation. Validate the original JSON string and escape control characters in diagnostics. | dev/bin/lint-plugin:194 | 3 | BOB |
| R15 | [1/4] | 🟡 | The README loop drops an unterminated final row. A stale final row can pass, and a valid final row can be reported missing. Process the final nonempty buffer after `read` reaches EOF. | dev/bin/lint-plugin:255 | 3 | BOB |
| R16 | [1/4] | 🟡 | The Bats assertions accept the summary anywhere in the output, and the two-violation test accepts reversed check order. Assert the exact final line and the order of the findings. | tests/lint-plugin.bats:118 | 2 | BOB |
| R17 | [1/4] | 🟡 | The deferred ledger adds the same Task 3 finding twice. Keep one record so it is counted once. | docs/dev/project-management/autopilot/deferred/202512131200-deferred.json:132 | 3 | BOB |
| R18 | [1/4] | 🟡 | Multiple functions exceed 50-line limit: check_script_ref_reverse, check_version, and check_readme_table | dev/bin/lint-plugin:78 | 3 | CARL |
| R19 | [1/4] | 🟡 | check_script_ref_one does not deduplicate extracted script references, leading to duplicate violation reports | dev/bin/lint-plugin:57 | 3 | CARL |
| R20 | [1/4] | ⚪ | The same deferred-findings record is appended twice, with identical text. The duplicate entry should be removed. | docs/dev/project-management/autopilot/deferred/202512131200-deferred.json:131 | general | ALICE |
| R21 | [1/4] | ⚪ | The `lib/` exemption is narrower than the spec. The spec says `lib/` helpers sourced by other scripts are exempt. The code exempts only files sourced through the exact `source "$(dirname "${BASH_SOURCE[0]}")/..."` form (dev/bin/lint-plugin:28, 95). A `lib/` helper sourced any other way is reported as unreferenced. | dev/bin/lint-plugin | 1 | BLAKE |
| R22 | [1/4] | ⚪ | Extras beyond the spec: exit code 2 with a usage message for a bogus root (dev/bin/lint-plugin:19-23), X.Y.Z shape validation of all three version sources (dev/bin/lint-plugin:197-232), and a "directory, not a script" violation class (dev/bin/lint-plugin:64). All are small and defensible hardening. They are still unrequested behavior and extra output formats. | dev/bin/lint-plugin | general | BLAKE |
| R23 | [1/4] | ⚪ | I could not run `dev/bin/lint-plugin` against the real repo. The warden hook blocked it, both directly and through `bash`. I verified the real repo by static inspection instead. All 8 scripts under `skills/*/scripts/` are referenced by their own SKILL.md and have mode 100755. Each skill's `name:` matches its directory. plugin.json, marketplace.json and the newest CHANGELOG heading are all 0.5.2. The README table lists exactly the 6 skill directories. Everything points to a clean run. The 17 bats tests in tests/lint-plugin.bats pass in a narrow run (17 ok, 0 not ok). | N/A | 2 | BLAKE |
| R24 | [1/4] | ⚪ | I did not check whether the completion note states why no CHANGELOG entry was added, because the note is not in the repo. CHANGELOG.md has no lint-plugin entry, which matches the spec. | CHANGELOG.md | 4 | BLAKE |
| R25 | [1/4] | ⚪ | Coverage row 21 contains unescaped table pipes and credits the clean fixture with testing a valid script reference, although that fixture has no script. Escape the pipes and cite the sourced-helper fixture for the valid reference. | tests/README.md:245 | 3 | BOB |
| R26 | [1/4] | ⚪ | Cannot statically verify: the macOS matrix resolves a Bash with `mapfile` and the required empty-array behavior. The workflow runs the Bats suite on macOS too. | .github/workflows/ci.yml:45 | 6 | BOB |

## Alice

Consensus lens, implementation-aware, full diff. She ran the bats suite (green),
`dev/bin/lint-plugin` against the real repo (`LINT: ok`) and shellcheck (clean),
and confirmed the script is wired into both shellcheck lists and the ubuntu-only
CI step. Raised R1, R2, R3, R4, R8, R9 and R20.

R1: fail
R2: pass
R3: pass
R4: pass
R6: pass
R7: pass
R8: pass
R9: pass
R10: pass
R11: pass
R12: fail
R13: pass

## Blake

Blind lens, PRD-only: he never saw the diff, the file list or the review
history, and located the code himself. Warden blocked every attempt to execute
`dev/bin/lint-plugin`, so he verified the real repo by static inspection and
ran `tests/lint-plugin.bats` narrowly (17 ok, 0 not ok). Raised R1, R2, R3, R5,
R10, R21, R22, R23 and R24.

B1: pass
B2: pass
B3: pass
B4: pass
B5: pass
B6: pass
B7: pass
B8: pass
B9: pass
B10: pass
B11: pass
B12: pass
B13: pass
B14: pass
B15: fail
B16: pass
B17: pass
B18: pass
B19: pass

## Bob

Doubt lens (codex), rubric D1-D5 plus the de-slop lens, inlined prompt
(209349 bytes). Static-only sandbox: no file reads, no command runs. Raised
R1, R2, R3, R4, R5, R6, R11, R12, R13, R14, R15, R16, R17, R25 and R26.

His VERIFY bucket named one runnable check, queued to
`00006-plugin-consistency-lint-v1-checks-1.json`: confirm bash compatibility
in the existing `macos-latest` bats step. His KNOWN bucket was empty.

R1: fail
R2: pass
R3: pass
R4: pass
R6: pass
R7: fail
R8: pass
R9: fail
R10: fail
R11: pass
R12: fail
R13: pass

D1: pass
D2: pass
D3: pass
D4: pass
D5: pass

## Carl

Frontend and design specialist on a backend-only diff, so he reviewed as a
generalist. Backend: copilot. He read the context, the script, the tests and
the fixtures, then ran the linter, the bats suite, shellcheck and
`dev/bin/release-checks` himself. Raised R1, R2, R4, R7, R18 and R19.

R1: fail
R2: pass
R3: pass
R4: pass
R6: pass
R7: pass
R8: pass
R9: fail
R10: pass
R11: pass
R12: fail
R13: pass

Verdict: 26 findings
Tests: 121 passed, 0 failed, 0 skipped (suite run this cycle)
