---
prd: docs/dev/project-management/prds/wip/00010-related-context-relevance-v1.md
review: 1
date: 2026-12-22
head_sha: 1c8e53d5692163ee97802d61675d103ff61c53a5
reviewers: alice,blake,bob
agents:
  alice: available
  blake: available
  bob: available
  carl: unavailable
dispatch_rows:
  bob: 2a8d552c
  carl: e35cd398
---

# Review: 00010-related-context-relevance-v1

Diff range: `80ad63d60b83a809c04b6b5f492562f2ad7d60b5..1c8e53d5692163ee97802d61675d103ff61c53a5`

codex_rung_guard: not fired

## Review Summary

Reviewed: 6 completed tasks
PRDs checked: 00010-related-context-relevance-v1.md

### Agent Status

- Alice: ✅ Available (Claude subagent, consensus lens, engine `legacy`)
- Blake: ✅ Available (Claude subagent, blind lens, PRD-only)
- Bob: ✅ Available (codex, doubt lens + de-slop, D1-D5 emitted)
- Carl: ⚠️ Unavailable: gemini-run exit 1 after one retry — `backend=copilot model=gemini-3.8-flash`, stderr `Model "gemini-3.8-flash" is not available`; no native `gemini` CLI resolves. Not exit 4, so no batch-level latch was written.

Context pack: ok. Mechanical facts block present; tautological-test detector checked 0 test functions (it parses Python, this PRD's tests are bats); fail-first replay skipped (no `--replay-cmd` for a bats project).

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [3/3] | 🟠 | The "always exits 0 and always prints a line" contract fails outside a git repository. Under `set -e`, `CURRENT=$(git branch --show-current)` exits 128 with empty stdout, and `git rev-parse --show-toplevel` at line 79 would do the same. The section then goes silently missing, although SKILL.md:58 promises a line and lists "Not a git repo" as a supported case. Guard both git calls and add a test. | skills/catchup/scripts/related-context.sh:23 | 3 | ALICE, BLAKE, BOB |
| R2 | [2/3] | 🟠 | The staleness stamp is thrown away whenever the index is stale. `engram status` exits 1 for stale files, dead rows or missing sources and still prints the stamp on stdout, but the script replaces that output with `Staleness: unavailable`. Alice ran `engram status --scope portfolio`: exit 1 with a full stamp, so the capsule would show "unavailable". This is a regression against the removed SKILL.md text ("report the stamp, don't hide it"). Keep stdout on nonzero exit and print "unavailable" only when stdout is empty. tests/related-context.bats:423-436 currently locks in the discard. | skills/catchup/scripts/related-context.sh:121 | 3 | ALICE, BLAKE |
| R3 | [2/3] | 🟠 | The full-suite gate at HEAD exited 1 with no counts, so the Phase 1 and 2 exit criterion "`bats tests/` green" is not shown to be met. | N/A | general | BLAKE, BOB |
| R4 | [2/3] | ⚪ | `rows-mixed.tsv` and `rows-self.tsv` are dead fixtures: no test references them, since the tests use self-only.tsv, self-and-lookalikes.tsv and the hit-*.tsv files. The PRD tree lists both, so either use them in a test or delete them and record the substitution. | tests/fixtures/related-context/rows-mixed.tsv:1 | 1 | ALICE, BLAKE |
| R5 | [1/3] | 🟠 | Body lines of surviving rows are always discarded and headings are never rendered. The PRD says a body line "is kept or dropped with that row". The awk prints only `path:range — score`, so findings-corpus bodies are lost, and the model has nothing on the page to support the "why it is relevant" half-line. The test at tests/related-context.bats:297 expects the surviving row's body to be omitted, so it pins the deviation. | skills/catchup/scripts/related-context.sh:93 | general | BLAKE |
| R6 | [1/3] | 🟠 | F2. The documented invocation uses the shell-invalid placeholder `<base branch>` instead of the quoted `$BASE` argument required by the design. | skills/catchup/SKILL.md:55 | 5 | BOB |
| R7 | [1/3] | 🟡 | Self-filtering misses the source PRD in a git worktree, so the circular result returns. SELF is built from the worktree's `git rev-parse --show-toplevel`; engram maps a worktree to the registered main checkout and indexes that checkout's paths, so the main checkout's copy of the same wip PRD is rendered as prior art. Also treat the same relative path under the main checkout as self, and add a worktree test. | skills/catchup/scripts/related-context.sh:79 | 3 | ALICE |
| R8 | [1/3] | 🟡 | Repo and portfolio results are concatenated without de-duplication. Portfolio scope includes the current repo, so the same `path:range` can be listed twice, against the capsule's "one line per hit". | skills/catchup/scripts/related-context.sh:89 | general | BLAKE |
| R9 | [1/3] | 🟡 | F3. Self-filtering and widening select any single wip PRD, even when it supplied no topic fragment. A branch-only query can therefore exclude legitimate hits and widen using unrelated headings. | skills/catchup/scripts/related-context.sh:78 | 3 | BOB |
| R10 | [1/3] | 🟡 | F4. The row parser accepts three-field lines without the required tab before the heading. Such body lines can produce false hits and suppress widening. | skills/catchup/scripts/related-context.sh:90 | 3 | BOB |
| R11 | [1/3] | 🟡 | F5. The Problem Statement matcher accepts `###Problem Statement` and consumes repeated matching headings instead of terminating the first paragraph at the next heading. | skills/catchup/scripts/related-context.sh:39 | 2 | BOB |
| R12 | [1/3] | 🟡 | F6. Title fallback inherits the paragraph's whitespace collapse and 300-character limit. The design specifies trimming only for titles. | skills/catchup/scripts/related-context.sh:49 | 2 | BOB |
| R13 | [1/3] | 🟡 | F7. The wip glob counts directories ending in `.md`. A readable directory can reach `awk`, and a directory beside a valid PRD suppresses that PRD's topic. | skills/catchup/scripts/related-context.sh:35 | 2 | BOB |
| R14 | [1/3] | 🟡 | F8. The heading-confusion fixture lacks the tab immediately after the apparent range that makes the original greedy regex accept a malformed row. The regression test would miss that parser regression. | tests/fixtures/related-context/self-only.tsv:3 | 3 | BOB |
| R15 | [1/3] | 🟡 | F9. The stub loses a final empty fixture entry because Bash `read -a` discards the trailing delimiter. `hit-repo.tsv;` consequently repeats the hit instead of returning an empty portfolio result. | tests/helpers/stubs/engram:82 | 1 | BOB |
| R16 | [1/3] | 🟡 | F10. The stub interpolates `$PWD` directly into a sed replacement. Repository paths containing `&`, backslashes or `\|` corrupt fixture paths or break substitution. | tests/helpers/stubs/engram:90 | 1 | BOB |
| R17 | [1/3] | 🟡 | F11. The title fallback launches a separate grep and sed pipeline after scanning the same PRD with awk. The pipeline also masks grep read errors. | skills/catchup/scripts/related-context.sh:47 | 2 | BOB |
| R18 | [1/3] | ⚪ | SKILL.md says to pass the value from branch-diff.sh's `Base branch:` line, which carries an `origin/` prefix when a remote exists. The script's `--base` contract is a bare branch name. Say to strip `origin/`, or strip it in the script. | skills/catchup/SKILL.md:58 | 5 | ALICE |
| R19 | [1/3] | ⚪ | `engram index`, `query` and `status` have no time bound, so a hung embedding server or store blocks catchup, against "catchup can never be blocked by it". | skills/catchup/scripts/related-context.sh:98 | general | BLAKE |
| R20 | [1/3] | ⚪ | The row match is looser than the pinned pattern. It does not require the tab after `:start-end` (no `NF >= 4` check), so a three-field line is rendered as a hit instead of being treated as a body line. No test covers this case. | skills/catchup/scripts/related-context.sh:90 | general | BLAKE |
| R21 | [1/3] | ⚪ | tests/README.md enumerates branch coverage per script and summarises "all ten scripts/files", but has no entry for related-context.sh. | tests/README.md:310 | general | BLAKE |
| R22 | [1/3] | ⚪ | V1. Leading-dash topics retain the CLI option-parsing uncertainty explicitly identified in the design review. | skills/catchup/scripts/related-context.sh:87 | 3 | BOB |
| R23 | [1/3] | ⚪ | V2. The supplied evidence does not establish that the required create-skill validator passed. | skills/catchup/SKILL.md:55 | 5 | BOB |

Consolidation note: the script merged Alice's, Blake's and Bob's git-guard findings into R1 after citation-suffix stripping (`related-context.sh:23 ~ related-context.sh:19`); all three describe the same `set -e` contract break.

### Verification-check queue

No entries written for this cycle. Bob's two VERIFY items are both unqueueable:

- V1 — `engram query --scope repo '--help' -k 5` — not queued: command shape (not a test, lint, build, type-check or project-defined check). It stays an ordinary finding, R22.
- V2 — "run the create-skill validator" names no exact command. It stays an ordinary finding, R23.

## Alice

Five findings (1 high, 2 medium, 2 low); see R1, R2, R4, R7, R18. She independently ran `engram status --scope portfolio` and observed exit 1 with a full stamp, which is the evidence behind R2.

```
R1: pass
R2: pass
R3: pass
R4: pass
R6: pass
R7: pass
R8: pass
R9: fail
R10: fail
R11: pass
R12: pass
R13: pass
```

## Blake

Nine findings from the PRD alone (3 high, 2 medium, 4 low); see R1, R2, R3, R4, R5, R8, R19, R20, R21. He located the implementation himself and did not receive the diff, the ledger or any review history. No ledger existed this cycle, so no `--ledger-dismiss` filter ran.

```
B1: fail
B2: fail
B3: fail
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
B16: pass
B17: pass
B18: pass
B19: pass
```

## Bob

Fourteen findings (2 high, 9 medium, 3 low) plus the doubt buckets. Bob ran on the inlined prompt (context plus the full 844 KB diff reproduced verbatim); no thread id was emitted, so this cycle stamps no `codex_thread_id` and cycle 2 runs him fresh.

FIX (11): R1, R6, R9, R10, R11, R12, R13, R14, R15, R16, R17.
VERIFY (2): R22, R23 — see the queue note above.
KNOWN (1): the SC2337 warnings in `dev/bin/lint-plugin`, an unchanged file outside this PRD.

```
R1: fail
R2: fail
R3: pass
R4: fail
R6: pass
R7: fail
R8: pass
R9: fail
R10: fail
R11: fail
R12: pass
R13: pass
```

```
D1: pass
D2: pass
D3: pass
D4: pass
D5: pass
```

## Carl

Did not run. See Agent Status.

## Test gate

`tests/lib/bats-core/bin/bats tests/` at HEAD `1c8e53d`: 216 ok, 0 not ok, 0 skipped, exit 0. The superset gate `dev/bin/release-checks` exits 1 only on shellcheck SC2337 warnings in `dev/bin/lint-plugin`, a file outside this PRD's diff (unchanged in `80ad63d..HEAD`). That is the whole content of R3.

Verdict: 23 findings
Tests: 216 passed, 0 failed, 0 skipped (suite run this cycle)
