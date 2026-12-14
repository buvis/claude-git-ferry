---
prd: docs/dev/project-management/prds/wip/00008-search-dep-prs-v1.md
review: 2
date: 2026-12-14
head_sha: b057f1b4cc388eeb3ea345008b6c64d3d88ac2f7
codex_thread_id: 01a2731e-aad3-7621-9241-ce1a8af07548
reviewers: alice,blake,bob,carl
agents:
  alice: available
  blake: available
  bob: available
  carl: available
dispatch_rows:
  bob: 77762cb5
  carl: 935748e9
---

# Review: 00008-search-dep-prs-v1

Diff range: `bbad879d883e5ab435785fb305140e14e01f6258..b057f1b4cc388eeb3ea345008b6c64d3d88ac2f7`

codex_rung_guard: not fired

## Review Summary

Cycle id: `20261214-c2`. Incremental review (cycle 2), diff scoped to `--since bbad879d` — the cycle-1 rework commits only. Context pack: ok. Consensus engine: legacy. Doubt reviewer: codex (Bob), inlined prompt (166137 bytes; the staged dispatch row measured the staged render and understates it, so the row was re-opened by hand as `77762cb5` against the inlined file), resumed thread `01a2731e-aad3-7621-9241-ce1a8af07548`. Carl backend: copilot. Eve: not active — the resolved doubt reviewer is `codex` and no task was implemented by codex (every attempt's implementor is `claude` or `orchestrator`), so the codex doubt-roster guard did not fire. The cycle-1 settled-decisions ledger (15 entries, all `discarded` / single-voice) was passed as `--settled-ledger` and as `--ledger` with `--ledger-dismiss BLAKE`.

All four reviewers produced usable output on their first dispatch; no retries, no fallbacks. Mechanical test checks found nothing: this is a bats suite, so the python tautology detector examined 0 test functions in 0 files, and the fail-first replay was skipped (no per-file pytest invocation applies). No carry-forward: cycle 1 wrote no verification-check queue (Bob's single cycle-1 VERIFY entry named a live-GitHub probe, not a runnable command, so it was never queued). Bob's cycle-2 VERIFY and KNOWN buckets are both `(none)`, so no queue is written this cycle either.

**The test gate passes.** `dev/bin/release-checks` exits 0 at HEAD: 187 of 187 bats tests pass and shellcheck is clean. The staged `## Test gate` line read `counts unavailable`, so `autopilot verify` was run once in the foreground; it also exited 0 with no parseable summary line, and the counts below are read from the bats TAP plan `1..187` with no `not ok` lines, exactly as cycle 1 did.

**Every cycle-1 blocker is resolved.** Alice verified each of the four 2-or-more-voice cycle-1 findings against the code: the null-author crash is fixed with `(.author.login // "")` (list-dep-prs.sh:100) and pinned by a null-author fixture test that fails on the old filter; the author axes are now chunked at `AUTHOR_CHUNK_SIZE=6`, correct under the 5-operator limit, pinned by a seven-owner test that fails against the old single-call code; SKILL.md step 3 now consumes the truncation markers; and the script header carries the staleness note. Blake, reviewing blind, independently confirmed the same acceptance criteria as met, item by item. Carl found no issues at all. None of the 15 settled cycle-1 discards was re-raised by an implementation-aware reviewer; Blake re-raised two, and both were auto-dismissed by the ledger (listed below).

**One 🟠 High remains, and it is new.** R2 — SKILL.md step 3 still routes a truncation-only sweep through the "⚠ triage partial: `<N>` scopes unavailable" wording, where `N` is the gap count, which is 0 on a truncation-only sweep. Alice and Bob raised it independently. The cycle-1 fix closed the "a truncated sweep reads as clean" hole by making step 3 consume the markers; it left the prose that renders them self-contradictory. It is the same class of defect as cycle-1 R2 and the same file and step, so it is a regression-adjacent gap in that fix rather than a fresh area, but it is not the finding cycle 1 raised and is not a settled deferral.

**Note on one consolidation merge.** `consolidate_findings.py` folded three citations into R1 after suffix stripping: Alice's `tests/list-dep-prs.bats:401` and Bob's `:257` (both the seven-owner test's weak assertions — genuinely one defect) plus Blake's bare `tests/list-dep-prs.bats` (the stale header comment, a different defect). R1 is therefore really a **two-voice** finding, not `[3/4]`. Blake's folded-in item is the cycle-1 R20 discard re-raised verbatim and is ledgered again as `discarded`/single-voice below, so nothing is lost by the merge — but the consensus cell on R1 overstates agreement by one, and the decision gate treated it as two-voice.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [3/4] | 🟡 | The seven-owner chunking test does not pin owner coverage or chunk naming. It asserts only 2 calls per author axis and at most 6 `--owner` flags per call. A slicing bug that dropped `o7`, or that duplicated `o1`..`o6`, would still pass. The `(unavailable: renovate-author[owners: o1,...,o6] query)` marker for a multi-chunk run is also unasserted. Assert that `--owner o7` appears in exactly one renovate call and one dependabot call. Optionally fail one chunk and check that its marker names its own owners. | tests/list-dep-prs.bats:401 | 6 | ALICE, BLAKE, BOB |
| R2 | [2/4] | 🟠 | SKILL.md step 3 says to prepend "⚠ triage partial: <N> scopes unavailable" for a `(truncated: ...)` marker as well. A truncation-only sweep has Gap count 0, so the line would read "0 scopes unavailable", or the agent must invent N. Give the truncated case its own wording, for example "⚠ triage partial: <N> queries truncated at the limit". | skills/review-deps-prs/SKILL.md:36 | 7 | ALICE, BOB |
| R3 | [2/4] | 🟡 | Three near-identical owner-chunk loops: the renovate and dependabot author loops differ only in the bot name and axis label, and the title loop repeats the same build of chunk flags and names. Fold them into one helper such as `run_chunked <axis-prefix> <chunk-size> <extra gh args...>`, or loop over `renovate dependabot` for the author axes. Behavior stays the same and about 20 lines go. | skills/review-deps-prs/scripts/list-dep-prs.sh:62 | 6 | ALICE, BOB |
| R4 | [2/4] | 🟡 | tests/README.md was not re-enumerated for this rework. The coverage table still has 14 rows (the last is row 14 at line 189) and the summary row says `list-dep-prs.sh | 14 | 14 | 100%`. The suite now has 17 tests: seven-owner author chunking, null author, and the header staleness note are missing. The Task 3 and PRD acceptance criterion is a re-enumerated coverage table. | tests/README.md:320 | 6 | ALICE, BLAKE |
| R5 | [1/4] | 🟡 | Step 1 still describes one query per bot with chunking only for titles, while the changelog calls the number of searches constant. Document three searches when the owners fit and additional searches when an axis needs more chunks. | skills/review-deps-prs/SKILL.md:20 | general | BOB |
| R6 | [1/4] | ⚪ | SKILL.md step 1 still says "3 owner-scoped `gh search prs` queries". With chunking, both author axes can now repeat as well as the title axis. The trailing clause "chunked across owners..." is vague about this. Say that each of the three axes is chunked by owner when needed. | skills/review-deps-prs/SKILL.md:20 | 7 | ALICE |
| R7 | [1/4] | ⚪ | The design doc still says the author queries are "unchunked" (lines 111, 140 and 162). That is now false against the code. Add a one-line errata, or update the text. | docs/dev/project-management/designs/00008-search-dep-prs-v1-design.md:111 | general | ALICE |
| R8 | [1/4] | ⚪ | The staleness test is a bare `grep -qi "stale" "$SCRIPT"`. Any line containing the word satisfies it, so it binds only weakly to the intent of a header note. It does fail on the pre-change script, so it is acceptable, but it is low value. | tests/list-dep-prs.bats:470 | 6 | ALICE |
| R9 | [1/4] | ⚪ | The combine `jq` still runs bare under `set -euo pipefail`. `run_query` validates only that each result is an array, not that its elements are objects. A malformed element, such as a null `.title`, would still abort before the `=== Gap count ===` trailer. The reported null-author case is fixed. This is residual robustness only. | skills/review-deps-prs/scripts/list-dep-prs.sh:96 | 6 | ALICE |
| R10 | [1/4] | ⚪ | The script adds a client-side scope guard that the spec does not list. Results are dropped unless `repository.nameWithOwner` is in the `gh api user/repos` list (skills/review-deps-prs/scripts/list-dep-prs.sh:98). It enforces the "never include foreign repos" intent. It also drops PRs without any marker when the user can see an org repo that `user/repos` does not return. This is a small extra behavior. | skills/review-deps-prs/scripts/list-dep-prs.sh | general | BLAKE |
| R11 | [1/4] | ⚪ | The `(truncated: ...)` marker is not counted in the gap count, so Gap count is 0 on a truncated sweep. SKILL.md compensates by treating any truncation marker as partial triage (skills/review-deps-prs/SKILL.md:36). This is consistent but depends on the skill prose. | skills/review-deps-prs/scripts/list-dep-prs.sh | general | BLAKE |
| R12 | [1/4] | ⚪ | The staleness test searches the entire script for `stale`, so the test passes if the required header note moves into the body or is replaced by an unrelated use of the word. Check for the search freshness statement in the header. | tests/list-dep-prs.bats:327 | 6 | BOB |

### Auto-dismissed (ledger)

- [BLAKE] ⚪ `GIT_FERRY_DEP_PR_LIMIT` is not validated (skills/review-deps-prs/scripts/list-dep-prs.sh:8). A non-numeric value goes straight to `gh --limit`, which fails each query. That shows up as `(unavailable: ...)` markers and exit 1, so it fails loud, but with a poor message. The `[ "$count" -eq "$LIMIT" ]` check at line 55 also emits a bash error for a non-numeric value. Values above 1000 are not bounded, and gh's search cap would apply. | File: skills/review-deps-prs/scripts/list-dep-prs.sh — single-voice
- [BLAKE] ⚪ The author axes are chunked at 6 owners and the title axis at 2 owners (skills/review-deps-prs/scripts/list-dep-prs.sh:9-10), based on an assumed 5-boolean-operator limit. The spec allows owner-chunk repeats only "when search-qualifier limits force them", and the bats suite confirms the 2-owner case makes exactly 3 calls. The operator budget cannot be checked offline against the real GitHub search API. The same applies to how real gh renders the `chore(deps)` and `[security]` terms after `--`, which only offline stubs exercised. | File: skills/review-deps-prs/scripts/list-dep-prs.sh — single-voice

## Alice

Implementation-aware consensus lens, incremental. She verified all four cycle-1 rework items as resolved in the code, each pinned by a test that fails against the pre-change script, and confirmed no settled cycle-1 item was re-raised. Eight new findings: four Medium (three duplicated owner-chunk loops, the stale `tests/README.md` coverage table, the seven-owner test's weak assertions, and the step-3 truncation wording) and four Low (step 1's query-count prose, the design doc's now-false "unchunked" claim, the weak `grep -qi stale` test, and the residual bare-`jq` robustness gap for non-author malformed elements).

Checks run: `bats tests/list-dep-prs.bats` 17/17 green. She did not run shellcheck or the full suite.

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

## Blake

Blind lens, PRD-only — no diff, no design doc, no review history, no settled ledger. He located the code himself and enumerated every acceptance criterion as verified: `set -euo pipefail`, owner derivation from `gh api user/repos --paginate`, the per-query flag set, one query per axis with five title terms and four ORs, no `|| continue`, the `(unavailable: ...)` markers with gap-count increments, the truncation marker, the anchored login-keyed jq filter with dedupe and `--- owner/repo ---` grouping, the `=== Gap count: N ===` trailer, all four exit-1 abort paths, the stub's three query shapes and fail-loud default, the four fixtures, SKILL.md's four bot login forms and partial-triage flag, and the CHANGELOG `Fixed` entries.

Six findings, of which one Medium survives consolidation (the stale `tests/README.md` coverage table, which he reached independently of Alice) and two were auto-dismissed against the ledger. His remaining Lows cover the stale bats header comment (the cycle-1 R20 discard, folded into R1 by the consolidator and re-ledgered below), the undeclared client-side scope guard, and the uncounted truncation marker.

He verified independently: 17/17 on `tests/list-dep-prs.bats`, shellcheck clean on the script and the stub. He did not run the full suite, correctly citing the staged `## Test gate` block's `counts unavailable` line.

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

Doubt lens (codex, static-only sandbox, fully inlined prompt, resumed cycle-1 thread). FIX: six findings — one High (step 3's "0 scopes unavailable" wording letting a truncated empty result read as a clean sweep) and five Medium/Low (the changed single-chunk axis marker names, the seven-owner test accepting two calls that repeat the same six owners, the two duplicated author loops, step 1's stale query-count prose, and the whole-file `stale` grep). VERIFY: `(none)`. KNOWN: `(none)` — his cycle-1 KNOWN item about `gh search prs --json` omitting `incomplete_results` was ledgered as a settled discard and he did not re-raise it.

His four `R{n}: fail` verdicts (R1, R2, R4, R9) are the consensus rubric read against his own findings, not against the cycle-1 refs of the same names; the other two implementation-aware reviewers pass all twelve.

R1: fail
R2: fail
R3: pass
R4: fail
R6: pass
R7: pass
R8: pass
R9: fail
R10: pass
R11: pass
R12: pass
R13: pass

D1: pass
D2: pass
D3: pass
D4: pass
D5: pass

## Carl

Gemini on the copilot backend. `[CARL] ✅ No issues found`, rubric all-pass. He read the diff and context in sections, ran `dev/bin/release-checks`, `bats tests/list-dep-prs.bats` (17/17) and shellcheck (clean), checked `git status`, and read the script header and the new tests directly. His `release-checks` run reported `resolve-base.bats` tests 155 and 163 failing on `safe.bareRepository is 'explicit'` — the same artifact of his own shell environment he hit in the 00007 and cycle-1 runs, in a file outside this diff; the authoritative gate run at HEAD is green (187 ok, 0 not ok). A clean review from the UI/design specialist on a shell-and-prose change is thin but valid, not a failure.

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

Verdict: 12 findings
Tests: 187 passed, 0 failed, 0 skipped (suite run this cycle; `dev/bin/release-checks` exited 0 and shellcheck is clean; counts read from the bats TAP plan `1..187` because the runner emits no PASS/FAIL/SKIP summary line)
