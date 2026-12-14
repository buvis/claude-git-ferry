---
prd: docs/dev/project-management/prds/wip/00006-plugin-consistency-lint-v1.md
review: 2
date: 2026-12-14
head_sha: 8c46311eebf2d964e6c295844babb4b13cb2b698
codex_thread_id: 01a27265-b9fe-7db2-bab2-102c36c43800
reviewers: alice,blake,bob,carl
agents:
  alice: available
  blake: available
  bob: available
  carl: available
dispatch_rows:
  bob: 03269135
  carl: 2de7828d
---

# Review: 00006-plugin-consistency-lint-v1

Diff range: `9e881796d677d89313d2d457506c430e7e171cc9..8c46311eebf2d964e6c295844babb4b13cb2b698`

codex_rung_guard: not fired

## Review Summary

Cycle id: `00006c2`. Incremental review (cycle 2, rework since cycle 1). Context pack: ok. Consensus engine: legacy. Doubt reviewer: codex (Bob), inlined prompt (218337 bytes; the dispatch row's `prompt_bytes` measured the staged render and understates it), resumed on cycle 1's codex thread. Carl backend: copilot. Eve: not active (doubt reviewer resolved to codex, no codex-implemented tasks).

All four reviewers produced usable output on their first dispatch; no retries, no fallbacks. The settled-decisions ledger (19 entries) was fed to Alice, Bob and Carl, and Blake's four re-raises were auto-dismissed mechanically. Mechanical test checks ran and found nothing: the tautological-shape detector examined 0 test functions (the suite is bats, not python) and the fail-first replay was skipped as non-python.

Cycle 1's blockers are resolved. Alice verified each one against the current code: the design-mandated test sub-cases exist (R1/R7/R8), `check_version` is deduped behind `read_json_version`/`read_changelog_version` and the fail-open paths are now violations (R2), `SCRIPT_REF_RE` resolves nested paths (R3), every function is back under 50 lines (R4/R18), and the reverse scan matches by exact path only (R6). Carl found no issues at all. Blake, blind, passed 18 of 19 blind-rubric rules.

What cycle 2 adds is a tail of fresh Medium/Low polish plus one 🟠 High from Bob alone: the widened reference regex now accepts `..` components, so `scripts/../run.sh` can resolve outside the skill's `scripts/` tree. No reviewer corroborated it, but a High is never single-voiced away, so it stands as unresolved.

Carl ran the full bats suite inside his own sandbox and saw two `resolve-base` failures from `safe.bareRepository is 'explicit'` in his git config; the same suite is 133/133 green in this repo's own gate run, so those are his environment, not a finding. He reported none.

Consolidation note: `consolidate_findings.py` merged Alice's and Bob's stale-branch-count findings (R1). R6 and R3 describe the same missing-SKILL.md test gap from different files, and R9 and R11 the same stale header regex; the decision gate treats each pair as one fix.

R13 is carried forward: the cycle-1 verification queue's bash-compatibility check was never run, so it returns through the normal path per the carry-forward rule.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [2/4] | 🟡 | The branch count header in tests/README.md is stale. It says "Branches (32 total)" but the table now has 35 rows and the coverage line says 34/35. Fix: change the header to 35. | tests/README.md:249 | 8 | ALICE, BOB |
| R2 | [1/4] | 🟠 | The expanded script-reference regex accepts `..` path components. A reference such as `scripts/../run.sh` can pass by resolving to an executable outside the skill's `scripts/` tree. Validate path components before checking the target. | dev/bin/lint-plugin:27 | 7 | BOB |
| R3 | [1/4] | 🟡 | The new missing-SKILL.md path in check_script_ref_one (the reverse scan now runs with an empty referenced set) has no test or fixture. tests/README.md:637 lists it as uncovered. The rework added the behavior but did not test it. Fix: add a fixture with `skills/<s>/scripts/x.sh` and no SKILL.md, plus a bats test for the orphan violation. | dev/bin/lint-plugin:72 | 7 | ALICE |
| R4 | [1/4] | 🟡 | Phase 2 acceptance says `rg -n 'dev/bin/lint-plugin' .github/workflows/ci.yml` returns exactly one hit in the ubuntu-only step. It returns two. The second is the shellcheck file list at line 39, which runs on both OSes. The extra hit is defensible (shellcheck clean is a Phase 1 criterion), but it deviates from the literal criterion. | .github/workflows/ci.yml:39 | Phase 2 | BLAKE |
| R5 | [1/4] | 🟡 | The extracted source scan runs in process substitution, so a failed read is invisible to the caller. A referenced executable that cannot be read can now produce `LINT: ok` where the previous scan failed. Record the read failure in the parent and continue the other checks. | dev/bin/lint-plugin:121 | 7 | BOB |
| R6 | [1/4] | 🟡 | The new reverse-scan behavior for a skill without `SKILL.md` has no regression test. Add a fixture with an orphan script and assert its violation and aggregate count. | tests/README.md:264 | 8 | BOB |
| R7 | [1/4] | 🟡 | The revised malformed-JSON fixture has a clean README. Its test would still pass if lint stopped after reporting the parse error. Add a README violation and assert both findings and the final count. | tests/fixtures/lint-plugin/malformed-json/README.md:4 | 8 | BOB |
| R8 | [1/4] | 🟡 | The reverse scan checks the reference and exemption lists with identical equality loops and the same flag. Scan both lists in one loop while preserving exact path matching. | dev/bin/lint-plugin:123 | 7 | BOB |
| R13 | [1/4] | 🟡 | Carried forward from cycle 1: the queued bash-compatibility check never ran (no `result` recorded in `00006-plugin-consistency-lint-v1-checks-1.json`). It verifies that the `macos-latest` Bats step resolves a Bash with `mapfile` and the required empty-array behavior. Command: `bash --version && bash -c 'type mapfile' && tests/lib/bats-core/bin/bats tests/lint-plugin.bats`. | .github/workflows/ci.yml | general | verify-check |
| R9 | [1/4] | ⚪ | The header comment still pins the old extraction regex `([A-Za-z0-9_.-]+)`. SCRIPT_REF_RE now allows `/` (`[A-Za-z0-9_./-]+`). The design requires the pinned pattern to be documented in the header, so update it to match the code. | dev/bin/lint-plugin:10 | 7 | ALICE |
| R10 | [1/4] | ⚪ | The reference regex `[A-Za-z0-9_./-]+` captures trailing sentence punctuation. A prose mention such as `${CLAUDE_SKILL_DIR}/scripts/run.sh.` would be reported as a missing script. This fails loud, not silent, which matches the PRD risk note. | dev/bin/lint-plugin:27 | Phase 1 | BLAKE |
| R11 | [1/4] | ⚪ | The script header still documents the basename-only regex, while the implementation and new fixture support nested paths. Update the header and the design contract to describe the same pattern. | dev/bin/lint-plugin:10 | 7 | BOB |
| R12 | [1/4] | ⚪ | The dispatch log and its mirror record two successful completions with different elapsed times for each of the same two dispatch IDs. | docs/dev/project-management/autopilot/dispatch-metrics.jsonl:87 | general | BOB |

### Auto-dismissed (ledger)

- [BLAKE] 🟡 The reverse-direction exemption is not limited to `lib/` helpers. Any file under `scripts/` that is sourced through the anchored `source "$(dirname "${BASH_SOURCE[0]}")/..."` idiom is exempt. | File: dev/bin/lint-plugin:79 — single-voice; the exemption form is the design's own pinned idiom
- [BLAKE] 🟡 The frontmatter closing `---` is only searched within lines 2-20 (`NR<=20`). A SKILL.md with a longer valid frontmatter block is falsely reported as missing. A quoted `name: "foo"` is also compared literally. | File: dev/bin/lint-plugin:169 — single-voice
- [BLAKE] ⚪ The script needs bash 4 or later because it uses `mapfile`, and the arrays are expanded under `set -u`. | File: dev/bin/lint-plugin:55 — single-voice; the bash-compatibility check is queued to the cycle-1 verification queue instead
- [BLAKE] ⚪ Extra behavior beyond the spec: exit code 2 with a usage message for a bogus repo root, a directory-as-script violation, an `X.Y.Z` semver-shape validation, and violations for a missing marketplace.json, CHANGELOG.md or README.md. | File: dev/bin/lint-plugin:19 — single-voice; each extra was an accepted design decision

## Alice

Consensus lens, implementation-aware, incremental diff. She ran the bats suite
(29 of 29 in a narrow `tests/lint-plugin.bats` run), `dev/bin/lint-plugin`
against the real repo (`LINT: ok`) and shellcheck (clean).

```
[ALICE] 🟡 The new missing-SKILL.md path in check_script_ref_one (the reverse scan now runs with an empty referenced set) has no test or fixture. tests/README.md:637 lists it as uncovered ("(none) | no"). The rework added the behavior but did not test it. | File: dev/bin/lint-plugin:72 | Task: 7
[ALICE] 🟡 The branch count header in tests/README.md is stale. It says "Branches (32 total)" but the table now has 35 rows and the coverage line says 34/35. | File: tests/README.md:249 | Task: 8
[ALICE] ⚪ The header comment still pins the old extraction regex `([A-Za-z0-9_.-]+)`. SCRIPT_REF_RE now allows `/`. | File: dev/bin/lint-plugin:10 | Task: 7
```

Prior findings verified against the current code:

- R1/R7/R8 (missing tests and fixtures): resolved. Tests exist for missing
  `name:`, missing `description:`, name-directory mismatch, marketplace
  version skew, and the three sourced-lib negatives, plus missing
  marketplace.json, CHANGELOG.md, README.md and a CHANGELOG with no released
  heading. The stale bats header is gone.
- R2 (`check_version` duplication and fail-open): resolved by
  `read_json_version` and `read_changelog_version`; the fail-open paths are
  violations now.
- R3 (nested refs and missing SKILL.md): resolved. The regex allows `/`, and
  the nested-script-ref fixture fails against the old regex. The missing-SKILL.md
  path itself is untested (R3 above).
- R4/R18 (function sizes): resolved. `check_readme_table` ~45 lines,
  `check_version` ~38, `check_script_ref_reverse` ~34.
- R6 (directory reference covering nested files): resolved. Exact path match
  only, with the directory-as-script test asserting the separate orphan
  violation.

The 22 discarded cycle-1 findings were not re-raised.

```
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
R12: pass
R13: pass
```

## Blake

Blind lens, PRD-only: no diff, no file list, no review history, no ledger. He
located the code himself.

```
[BLAKE] 🟡 Phase 2 acceptance says `rg -n 'dev/bin/lint-plugin' .github/workflows/ci.yml` returns exactly one hit in the ubuntu-only step. It returns two (the shellcheck file list at line 39). | File: .github/workflows/ci.yml:39 | Task: Phase 2
[BLAKE] ⚪ The reference regex `[A-Za-z0-9_./-]+` captures trailing sentence punctuation. | File: dev/bin/lint-plugin:27 | Task: Phase 1
```

(Four further findings were auto-dismissed against the ledger; see the section
above.)

Verified: the script exists and takes `[repo-root]`; it runs all four check
groups covering the five spec checks and never stops at the first violation; it
prints `LINT: ok` or `LINT: N violations` and exits 0 only when clean; it printed
`LINT: ok` on the real repo; `tests/lint-plugin.bats` passes 29 of 29 alone;
`shellcheck -S warning` is clean; `tests/README.md` reports ~97% coverage, above
the 80% target; the "Lint plugin packaging" step is gated on
`matrix.os == 'ubuntu-latest'`; the version-skew message names both values.

```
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
B15: pass
B16: fail
B17: pass
B18: pass
B19: pass
```

## Bob

Doubt lens (codex, static sandbox, resumed thread), rubric D1-D5 plus de-slop.

```
[BOB] 🟠 The expanded script-reference regex accepts `..` path components. A reference such as `scripts/../run.sh` can pass by resolving to an executable outside the skill's `scripts/` tree. | File: dev/bin/lint-plugin:27 | Task: 7
[BOB] 🟡 The extracted source scan runs in process substitution, so a failed read is invisible to the caller. | File: dev/bin/lint-plugin:121 | Task: 7
[BOB] 🟡 The new reverse-scan behavior for a skill without `SKILL.md` has no regression test. | File: tests/README.md:264 | Task: 8
[BOB] 🟡 The revised malformed-JSON fixture has a clean README. Its test would still pass if lint stopped after reporting the parse error. | File: tests/fixtures/lint-plugin/malformed-json/README.md:4 | Task: 8
[BOB] 🟡 The reverse scan checks the reference and exemption lists with identical equality loops and the same flag. | File: dev/bin/lint-plugin:123 | Task: 7
[BOB] ⚪ The script header still documents the basename-only regex, while the implementation and new fixture support nested paths. | File: dev/bin/lint-plugin:10 | Task: 7
[BOB] ⚪ The coverage heading says 32 branches, while the table and summary both use 35. | File: tests/README.md:249 | Task: 9
[BOB] ⚪ The dispatch log and its mirror record two successful completions with different elapsed times for each of the same two dispatch IDs. | File: docs/dev/project-management/autopilot/dispatch-metrics.jsonl:87 | Task: general
```

FIX / VERIFY / KNOWN buckets, verbatim:

```
FIX:
- Script references can leave the scripts tree — dev/bin/lint-plugin:27 — reject parent path components and add a traversal regression case.
- Extracted source scan can hide a read failure — dev/bin/lint-plugin:121 — collect exemptions in the parent and record failed reads in the shared violation list.
- Missing `SKILL.md` behavior lacks a regression test — tests/README.md:264 — add a fixture with an orphan script and assert the finding and exact final count.
- Malformed-JSON test does not prove aggregation continues — tests/fixtures/lint-plugin/malformed-json/README.md:4 — add a stale README row and assert the version finding, README finding, and terminal count.
- Reverse scan duplicates its membership loop — dev/bin/lint-plugin:123 — scan both path lists in one equality loop.
- Documented extraction pattern is stale — dev/bin/lint-plugin:10 — align the header and design with the nested-path pattern.
- Coverage heading disagrees with the table — tests/README.md:249 — change the heading to 35.

VERIFY:
- (none)

KNOWN:
- Duplicate terminal dispatch events — docs/dev/project-management/autopilot/dispatch-metrics.jsonl:87 — the dispatch logger is outside the plugin lint PRD, and the historical events do not establish which duration is authoritative.
```

```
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
R12: pass
R13: pass

D1: pass
D2: pass
D3: pass
D4: pass
D5: pass
```

## Carl

Frontend & design specialist on the copilot backend; generalist here, since this
PRD has no UI surface. He read the context and diff, ran the lint on a synthetic
missing-plugin.json tree, measured every function's length, and ran the suite.

```
[CARL] ✅ No issues found
```

```
R1: pass
R2: pass
R3: pass
R4: pass
R6: pass
R7: pass
R8: pass
R9: pass
R10: pass
R11: pass
R12: pass
R13: pass
```

Note on his suite run: inside his own sandbox `tests/lib/bats-core/bin/bats
tests/` failed tests 101 and 109 (`resolve-base`) with `fatal: cannot use bare
repository ... (safe.bareRepository is 'explicit')`. That is his git
configuration, not this repo: the gate run here is 133/133 green. Not a finding.

Verdict: 13 findings
Tests: 133 passed, 0 failed, 0 skipped (suite run this cycle)
