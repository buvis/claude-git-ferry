---
prd: docs/dev/project-management/prds/wip/00008-search-dep-prs-v1.md
review: 1
date: 2026-12-14
head_sha: bbad879d883e5ab435785fb305140e14e01f6258
codex_thread_id: 01a2731e-aad3-7621-9241-ce1a8af07548
reviewers: alice,blake,bob,carl
agents:
  alice: available
  blake: available
  bob: available
  carl: available
dispatch_rows:
  bob: 4ec87544
  carl: b781e10d
---

# Review: 00008-search-dep-prs-v1

Diff range: `68d74dcdbfa4c80faf01d04c30ed55f2c939e6fe..bbad879d883e5ab435785fb305140e14e01f6258`

codex_rung_guard: not fired

## Review Summary

Cycle id: `20261214-c1`. Full review (cycle 1), diff scoped to `--since 68d74dcd` — the PRD's whole work range. Context pack: ok. Consensus engine: legacy. Doubt reviewer: codex (Bob), inlined prompt (190660 bytes; the staged dispatch row measured the staged render and understates it, so the row was re-opened by hand against the inlined file), fresh thread `01a2731e-aad3-7621-9241-ce1a8af07548`. Carl backend: copilot. Eve: not active — the resolved doubt reviewer is `codex` and no task was implemented by codex (every attempt's implementor is `claude`), so the codex doubt-roster guard did not fire. No settled-decisions ledger exists on cycle 1, so the `--ledger` flags were omitted.

All four reviewers produced usable output on their first dispatch; no retries, no fallbacks. Mechanical test checks found nothing actionable: this is a bats suite, so the python tautology detector examined 0 test functions in 0 files, and the fail-first replay was skipped (no per-file pytest invocation applies). No carry-forward: there is no prior cycle. No verification-check queue was written — Bob's single VERIFY entry (R16) names a live-GitHub probe rather than an exact runnable command, so by the queue rule it stays an ordinary finding.

**The test gate passes.** `dev/bin/release-checks` exits 0 at HEAD: 184 of 184 bats tests pass and shellcheck is clean. Counts are read from the bats TAP plan `1..184` because the runner emits no PASS/FAIL/SKIP summary line.

**One High finding has full consensus.** R1 — the final combine `jq` applies `.author.login | test(...)` with no null guard — was raised independently by all four reviewers, and Carl proved the failure mechanically in his own shell (`jq -n '{"author": null} | (.author.login | test("foo"))'` exits 5, "null cannot be matched"). Under `set -euo pipefail` a single PR with a null or deleted author aborts the script after the gap markers print, so the grouped repo sections and the `=== Gap count ===` trailer are both lost — exactly the silent-partial-sweep failure this PRD exists to remove.

**R2 is the second consensus High.** Alice, Blake and Bob each read SKILL.md step 3 as able to present a truncated or partial sweep as a clean one: the step consumes `Gap count` but never the `(truncated: ...)` markers, and the "if no dependency PRs found, say so and stop" rule is not tied to the partial flag.

**R3, R5 and R6 are one defect, not three.** All three say the two author-axis queries pass every owner unchunked while only the title query chunks at two owners. `consolidate_findings.py` kept them apart because the three reviewers cited different lines (`:906`, `:63`, `:63` against different anchors) — the merge is by file plus text, and the texts diverge. Read together they are a three-reviewer (Alice, Blake, Bob) 🟠 High, and the decision gate treats them as a single unresolved High rather than discarding R5 and R6 as single-voice. The build session had already deferred owner chunking of the author axis to this review (`tests/README.md`, `assumptions.md`), so this is the deferral surfacing as predicted.

Carl's own `bats tests/*.bats` run reported `resolve-base.bats` tests 152 and 160 failing on `safe.bareRepository is 'explicit'` in his shell environment — the same environment artifact he hit in the 00007 cycles. That file is outside this diff and the authoritative gate run at HEAD is green (184 ok, 0 not ok), so it is not a finding.

Carl produced exactly one finding (R1, which he verified by execution) after a long tool-driven exploration; his rubric came back all-pass. That is a thin but valid review, not a failure.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [4/4] | 🟠 | The final combine `jq` runs bare under `set -euo pipefail` and has no explicit status capture. `.author.login | test(...)` errors on a null author, so one PR with a null or absent author aborts the run. The script then exits 5 after the markers, with no `=== Gap count ===` trailer. The old per-repo loop hid this behind `|| continue`. Guard it with `(.author.login // "")`, or capture the jq status and report the failure. | skills/review-deps-prs/scripts/list-dep-prs.sh:923 | 3 | ALICE, BLAKE, BOB, CARL |
| R2 | [3/4] | 🟠 | SKILL.md step 3 consumes the `Gap count` but not the `(truncated: ...)` markers. A truncated sweep can still read as complete. Add a one-line mention in step 3. | skills/review-deps-prs/SKILL.md:36 | 4 | ALICE, BLAKE, BOB |
| R3 | [2/4] | 🟡 | The two author queries pass every owner unchunked. GitHub's 5-operator limit means an account with 7 or more owners would make both queries fail on every run. The run would then show 2 gaps, never a silent empty result. The build session deferred this to this review (tests/README.md and assumptions.md), and no test or comment pins it. Either chunk the author queries too, or record the limitation in the script header. | skills/review-deps-prs/scripts/list-dep-prs.sh:906 | 3 | ALICE, BLAKE |
| R4 | [2/4] | 🟡 | The PRD Risks section says the script header should note that search results can be seconds-stale. The header at lines 1-4 does not. | skills/review-deps-prs/scripts/list-dep-prs.sh:1 | 3 | ALICE, BLAKE |
| R5 | [1/4] | 🟠 | Author-axis queries are never chunked. Both `--author` queries pass every owner as `--owner` in one call. Only the title query is chunked, two owners at a time. The PRD says to chunk owners across repeated queries when the qualifier limit is hit. With many owners the author queries can overflow. The failure then shows as an `(unavailable: …)` marker, which is loud, but the author axis loses its coverage. No test covers a many-owner account. | skills/review-deps-prs/scripts/list-dep-prs.sh:63 | 2 | BLAKE |
| R6 | [1/4] | 🟠 | Both author searches pass every owner in one request. Under the design's five-operator limit, seven owners require six ORs, so both bot searches can fail while title search still returns exit 0. Chunk author searches within the query budget, name each failed chunk, and test a seven-owner account. | skills/review-deps-prs/scripts/list-dep-prs.sh:63 | 3 | BOB |
| R7 | [1/4] | 🟡 | Title-query owner chunking beyond one chunk is untested. Every bats case uses 2 owners, so the `TITLE_CHUNK_SIZE` loop runs once. Nothing checks 3+ owners, the second `title-keywords[owners: ...]` marker, or a per-chunk failure. tests/README.md already admits "a 3rd title chunk" is not enumerated. Add a 3-owner fixture asserting 4 calls and distinct chunk markers. | tests/list-dep-prs.bats | 2 | ALICE |
| R8 | [1/4] | 🟡 | Two new tests pass against the pre-change per-repo script, so they cannot fail on the old code. "a title-fixture PR not matching the dependency filter is absent" asserts only that `pull/306` is absent, and the old script never emitted it. "renovate-author query returning an empty array omits its PR" asserts only that `pull/101` is absent, and the old script with that bespoke stub printed nothing. Pair each with a positive assertion that fails on the old code, for example that `pull/301` or `pull/202` is present with exit 0 and `Gap count: 0`. | tests/list-dep-prs.bats:1261 | 2 | ALICE |
| R9 | [1/4] | 🟡 | The call count grows with owner count, at ceil(N/2) title queries. The PRD says owner-chunk repeats happen "only when search-qualifier limits force them". A chunk size of 2 forces repeats from the third owner on. This is defensible, but it is stricter than the PRD wording. | skills/review-deps-prs/scripts/list-dep-prs.sh:68 | 2 | BLAKE |
| R10 | [1/4] | 🟡 | The enumeration failure path leaves GitHub CLI stderr attached, so a real CLI diagnostic appears alongside the exact stderr message the task requires. Test a failing CLI that writes to stderr and enforce the specified output. | skills/review-deps-prs/scripts/list-dep-prs.sh:13 | 3 | BOB |
| R11 | [1/4] | 🟡 | Both bot fixtures also match the title regex, so removing the client-side author predicate leaves the asserted results intact. Restore author-only fixture titles and test all four supported login forms. | tests/list-dep-prs.bats:2 | 2 | BOB |
| R12 | [1/4] | 🟡 | The empty-result test still passes if the renovate query fails, and the total-failure test accepts any exit 1. Assert zero gaps for the empty array and all expected markers plus the final gap count for total failure. | tests/list-dep-prs.bats:2 | 2 | BOB |
| R13 | [1/4] | 🟡 | The shared stub matches flattened argument substrings, so it accepts an author prefix such as `app/renovatex` and a title search with missing terms. Match and log individual arguments in the shared stub, then reuse it for the title argument test. | tests/helpers/stubs/gh:221 | 1 | BOB |
| R14 | [1/4] | 🟡 | Repository parsing converts JSON to TSV and splits the same rows twice to derive owners and repositories. Build both arrays in one jq pass over the page stream and preserve first-seen owner order. | skills/review-deps-prs/scripts/list-dep-prs.sh:15 | 3 | BOB |
| R15 | [1/4] | 🟡 | The README claims 100% branch coverage although every fixture uses at most two owners. Add a case where one title chunk fails and another succeeds, and describe the coverage as tested scenarios. | tests/README.md:169 | 2 | BOB |
| R16 | [1/4] | 🟡 | The fixture gate cannot verify GitHub's title tokenization. Run the exact shipped two-owner title query against known open PRs with one title per anchored pattern and confirm that all five appear below the result limit. | skills/review-deps-prs/scripts/list-dep-prs.sh:75 | 3 | BOB |
| R17 | [1/4] | ⚪ | Deviation from the design contract: `gh api user/repos --paginate` is called without `--jq`, and the output is parsed locally. This is documented in assumptions.md and works with real gh, since concatenated arrays stream through jq. The `=== Dependency Update PRs ===` header and the blank lines between groups were also dropped. A search of the repo found no consumer of the header. | skills/review-deps-prs/scripts/list-dep-prs.sh:9 | 3 | ALICE |
| R18 | [1/4] | ⚪ | The script adds an `ALLOWED_REPOS_JSON` scope guard that the PRD does not specify. It drops PRs from repos outside the user's `user/repos` list. It also exits 1 when every query fails, which goes slightly beyond the PRD's "owner scoping failed" abort contract. Both look defensible and are tested. | skills/review-deps-prs/scripts/list-dep-prs.sh:80 | 2 | BLAKE |
| R19 | [1/4] | ⚪ | `GIT_FERRY_DEP_PR_LIMIT` is not validated. A non-numeric value makes the `[ "$count" -eq "$LIMIT" ]` test emit an error, and gh would likely reject the value, so every query would show as unavailable. | skills/review-deps-prs/scripts/list-dep-prs.sh:58 | 2 | BLAKE |
| R20 | [1/4] | ⚪ | Stale and incomplete comments. The header of tests/list-dep-prs.bats still says the cases are "expected to be RED against the current script". The stub's env-knob header in tests/helpers/stubs/gh omits the three new `GH_STUB_SEARCH_*` knobs and `GH_STUB_SEARCH_CALL_LOG`. | tests/list-dep-prs.bats:1 | 1 | BLAKE |
| R21 | [1/4] | ⚪ | GitHub can return an incomplete result below the row limit with a successful exit. The selected `gh search prs --json` interface omits `incomplete_results`, so detecting that condition requires a different API interface. | docs/dev/project-management/designs/00008-search-dep-prs-v1-design.md:576 | general | BOB |

## Alice

Implementation-aware consensus lens. Seven findings: four Medium (title-chunk coverage gap, two tautological-shaped tests, the unguarded combine `jq`, unchunked author queries) and three Low (missing staleness note in the script header, SKILL.md not consuming the truncation markers, and the documented deviations from the design contract — local parsing of `user/repos` and the dropped `=== Dependency Update PRs ===` banner).

Checks run: `bats tests/list-dep-prs.bats` 14/14 green, `shellcheck` clean on `list-dep-prs.sh`. She did not run the full suite and did not execute the old script against the new tests, so R8 is read from the code.

R1: fail
R2: fail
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

## Blake

Blind lens, PRD-only — no diff, no design doc, no review history. He located the code himself and found eleven issues: two High (unchunked author queries; SKILL.md step 3 allowing a partial sweep to read as clean), five Medium (missing staleness note, the null-author `jq` crash, unvalidated GitHub operator precedence behind the chunk size of 2, the ceil(N/2) call growth against the PRD's "only when limits force them", and garbled SKILL.md step-1 wording), and four Low (undeclared output-contract changes, the extra `ALLOWED_REPOS_JSON` scope guard, unvalidated `GIT_FERRY_DEP_PR_LIMIT`, stale test and stub comments).

He verified independently: 14/14 on `tests/list-dep-prs.bats`, shellcheck clean on the script and stub, a `Fixed` CHANGELOG entry under `[Unreleased]`, a re-enumerated 14-row coverage table in `tests/README.md`, and all four bot-login forms named in SKILL.md.

B1: fail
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

## Bob

Doubt lens (codex, static-only sandbox, fully inlined prompt). FIX: nine findings — two High (unchunked author searches; result-shape validation checking only the outer array, so a null author login aborts grouping and drops healthy queries' results) and seven Medium (truncation not surfaced by SKILL.md step 3, CLI stderr leaking onto the enumeration failure path, bot fixtures that also match the title regex so the author predicate is not pinned, weak empty-result and total-failure assertions, substring-matching in the shared `gh` stub, double-splitting the repo TSV, and the README's 100% branch-coverage claim). VERIFY: one — run the shipped two-owner title query against real GitHub to confirm tokenization and the result limit (not queued: it names a live probe, not an exact runnable command). KNOWN: one — `gh search prs --json` omits `incomplete_results`, so a below-limit incomplete result cannot be detected through this interface.

R1: fail
R2: fail
R3: pass
R4: fail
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

## Carl

Gemini on the copilot backend. One Medium finding, and it is the cycle's highest-consensus one: guard `.author.login` with `// ""` in the combine filter. He confirmed it by execution rather than by reading — `jq -n '{"author": null} | (.author.login | test("foo"))'` exits 5 — which is what gave R1 its full four-reviewer consensus. He also executed the full bats suite and `dev/bin/release-checks`; the two `resolve-base.bats` failures he saw are the `safe.bareRepository is 'explicit'` artifact of his own shell environment, outside this diff, and the authoritative gate run at HEAD is green.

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

Verdict: 21 findings
Tests: 184 passed, 0 failed, 0 skipped (suite run this cycle; `dev/bin/release-checks` exited 0 and shellcheck is clean; counts read from the bats TAP plan `1..184` because the runner emits no PASS/FAIL/SKIP summary line)
