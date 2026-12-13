# Backlog review - claude-git-ferry - 2026-12-13

Verdict: GO (0 Blocking open; 8 found and closed in this pass)

Scope: the eight PRDs the agoge run emitted (00014 to 00021), per-PRD lenses A to D, and set lenses E to H for those eight against the whole backlog. The eleven older PRDs were reviewed on 2026-12-10 (`backlog-review-2026-12-10.md`); this pass read 00002, 00003, 00004, 00005, 00008, 00011 and 00013 in full for collisions and did not repeat lenses A to D on them, except where an edit here touched them. Mode: fixes applied under standing authorization, no walkthrough. Measured at HEAD `eed2a95` (master).

Main result: autopilot drains in ascending order, so every agoge PRD runs after the older PRDs that rewrite the same files. Four of the eight were written against the 0.5.2 code and would have met different code at build time.

## Map

| # | PRD | template | lines | subsystems | depends on | verdict |
|---|-----|----------|-------|------------|------------|---------|
| 00014 | hard-stop-upstream-sync-review | minimal | 71 | catchup-upstream SKILL.md | after 00013 (same file, other step) | READY (FIX applied) |
| 00015 | fix-github-state-output | minimal | 108 | `github-state.sh`, gh stub, tests | after 00002, 00003 (same script) | READY (FIX applied) |
| 00016 | fail-on-wrong-gh-queries | minimal | 91 | gh stub, three bats suites, tests/README | after 00015 (shared stub knob), 00008, 00002 | READY (FIX applied) |
| 00017 | fix-project-path-encoding | minimal | 59 | `load-memories.sh`, its test | after 00011, 00013 (same files) | READY (FIX applied) |
| 00018 | cap-branch-diff-size | minimal | 87 | `branch-diff.sh`, catchup SKILL.md | after 00002 (same files) | READY (FIX applied) |
| 00019 | gate-release-on-removed-skill | minimal | 72 | `dev/bin/release-checks`, new bats suite | after 00004 (same file) | READY (FIX applied) |
| 00020 | fix-watch-ci-detached-head | minimal | 61 | watch-ci SKILL.md | 00005 rewrites its targets | HOLD (absorbed by 00005) |
| 00021 | skip-archived-dep-repos | minimal | 61 | `list-dep-prs.sh`, review-deps-prs SKILL.md | 00008 rewrites its targets | HOLD (absorbed by 00008) |

Inventory: `backlog/` holds 17 files, all named `NNNNN-{slug}-v{n}.md`. `done/` holds 00001 and 00012. `hold/` holds 00001 (old), 00020 and 00021. No `wip/`, `discovery/` or `intake/`. Numbers are unique except the known `00001` pair (done and hold).

## Findings

### Blocking

All eight are closed. Each line gives the fix that was applied.

- [00002, 00003, 00015, 00016, 00018] step 1 grounding: `ground_prd.py` reported 11 rows (1 `missing`, 10 `unresolved`). The rows in 00002 and 00003 came from the fold edits made earlier on 2026-12-13 (two commit hashes in backticks, a `New symbols:` line with a trailing remark, a line citation next to a new symbol). In the agoge PRDs: the gh environment variable GH_REPO in backticks (00015), a sample label in backticks (00016), the new shell variable `CHANGED` not declared (00018). -> fails as: wrong-TDD lock-in per the gate. Fix: applied; the gate now reports 0 blocking on all 17 PRDs.
- [00020] E cross-invalidation: PRD 00005 moves step 1 (run selection) and step 4 (notification) of `skills/watch-ci/SKILL.md` into the new `watch-run.sh`. PRD 00020 edits those two steps in the SKILL.md and checks them with `rg -c -- "--commit" skills/watch-ci/SKILL.md` prints 1. After 00005 the text is gone, and 00005's own Feature still reads "`gh run list --branch <branch>`", so the detached-HEAD defect moves into the script. -> fails as: stall (the acceptance cannot pass) and the defect ships again. Fix: both requirements are now part of 00005 (run selected with `gh run list --commit`, three new test cases, two `Fixed` changelog entries); 00020 moved to `hold/`.
- [00005] D stale against 0.5.2: its Feature "Notify via ntfy" knew only the ntfy curl. Release 0.5.2 added rule 1 (`~/.claude/hooks/notify.py`) to step 4, after this PRD was written. As written, the rewrite would have removed that rule. -> fails as: goal reversal. Fix: the Feature now keeps the 0.5.2 rule order and adds the fall-through from finding 25; tests run with a temp `HOME`, so the real hook never runs.
- [00021] E cross-invalidation: PRD 00008 replaces the per-repo loop with owner-scoped search queries. A `select(.archived | not)` filter on the repo list then no longer removes PRs of archived repos, and 00021 told the implementor to "move the archived filter into its design instead". -> fails as: wrong-TDD lock-in (a design decision left to the implementor). Fix: 00008 now passes `--archived=false` on every `gh search prs` call (flag confirmed in `gh search prs --help`) and asserts it with the owner-qualifier check; its SKILL.md task names all four bot login forms; 00021 moved to `hold/`.
- [00016] E cross-invalidation: two of its five tests, the `GH_STUB_PR_LIST_FAIL` knob and one README row target the `gh pr list` loop that 00008 deletes first. -> fails as: stall. Fix: premise A (`rg -n "gh pr list" skills/review-deps-prs/scripts/list-dep-prs.sh` returns a hit); a failed premise skips that part and reports it.
- [00015] E cross-invalidation: fix 3 gave the text `gh run view ... --log-failed 2>/dev/null | grep ...`. PRD 00003 removes exactly that guard pattern from the same lines and puts the script under `set -euo pipefail`, where a `grep` that selects nothing ends the script. -> fails as: rework thrash. Fix: fix 3 now captures the output and status and uses 00003's failure marker; the Solution states the conventions to keep; `catchup: force` added.
- [00014, 00018] B unattended feasibility: a Risk line in each told the implementor to run a headless `claude -p` journey and "record the result in the PR". -> fails as: unattended hang (a nested Claude run inside the loop) or rework thrash (a reviewer reads it as an open requirement). Fix: both lines now say that the run is an attended follow-up for the operator; it is listed in the agoge report's minutes.
- [00019] E/B: two of its three tests asserted exit 0 of `dev/bin/release-checks` in a temp repo. PRD 00004 adds bats and shellcheck gates to that script first, and they decide the exit code there. The Risk also told the implementor to confirm an ordering fact in another repo. -> fails as: rework thrash. Fix: the new check runs directly after the `SKILL.md` loop, before any later gate; the two tests assert that the output lacks `skill removed since`; the ordering fact was read on 2026-12-13 in `scripts/release-plugin` of buvis/claude-plugins (non-empty `[Unreleased]` required, then `release-checks`, then the stamp) and is stated in the PRD.

### Non-blocking

Applied:

- [00015] C path rule: `CHANGELOG.md` is a task target but was in no Module `Location`. Added.
- [00015] E: "every gh call carries `--repo`" did not exclude `gh auth status` and the `gh repo view` call inside `lib/resolve-base.sh` (00002). Excluded in the Solution and the Must-have.
- [00016] E: its `branch-diff` no-remote test may repeat a test that 00002 adds. Premise B skips it then.
- [00017] E: the check `rg -n "tr '/\.' '-'" skills tests` returns nothing also hits the `enc=` helper and the header comment of `tests/load-memories.bats` (lines 4, 6 and 15 today; 00011 rewords the comment). The task now names them.
- [00018] E: 00002 rewrites the Phase 2 command block of `skills/catchup/SKILL.md` first. The Solution now finds the block by its heading.
- [00003] C: the tree lacked `tests/helpers/stubs/gh`, which its new task edits. Added.
- [00015, 00017, 00018, 00019] B: "the CI shellcheck set" named no command. Now "the two `shellcheck` commands of the "Lint shell scripts" step in `.github/workflows/ci.yml`".

Not applied:

- [00014 to 00019] A: the PRDs follow `assets/minimal.md` with additions (a `Source:` line, a `## Test Strategy` section with the evidence block, `New symbols:` and `**Risk**` bullets, phase names other than "Foundation" and "Core"). Every template heading is present and in order. The additions come from the agoge emission contract; left as they are.
- [00015] A/F: six fixes on the minimal template. Each fix has its own numbered item, Must-have, named test and task, so no template upgrade.
- [00014] F: prose-only and small, so the review ceremony costs more than the edit. Kept separate: it is the only finding that ends in a push without approval.
- [00015, 00017, 00018, 00019] B: acceptance lines of the form "fails before and passes after" cannot be checked after the fact. Kept: the project rule requires the fail-first run for a bug fix.
- Carried from 2026-12-10: PRDs 00002 to 00008, 00010 and 00011 have no `default_model`. The suggestions in that report's "Frontmatter tuning" table still stand.

### Questions

None.

## Reshapes

- HOLD 00020 (absorbed by 00005) and HOLD 00021 (absorbed by 00008), both moved with `git mv`, text unchanged. If 00005 or 00008 is dropped or held, move the matching file back to `backlog/`: each is still correct against the 0.5.2 code.
- No renumbering. Every dependency points at a lower number.

Drain order and shared files (ascending, as autopilot runs it):

| file | PRDs that edit it, in order |
|------|------------------------------|
| `skills/catchup/scripts/github-state.sh` | 00002, 00003, 00015 |
| `skills/catchup/scripts/branch-diff.sh` | 00002, 00018 |
| `skills/catchup/SKILL.md` | 00002, 00003, 00010, 00011, 00018 |
| `tests/helpers/stubs/gh` | 00003, 00005, 00008, 00015, 00016 |
| `skills/watch-ci/SKILL.md` | 00005, 00013 |
| `skills/review-deps-prs/` | 00008, 00009, 00016 (premise A) |
| `skills/catchup/scripts/load-memories.sh` and its test | 00011 (comment), 00013, 00017 |
| `skills/catchup-upstream/SKILL.md` | 00013, 00014 |
| `dev/bin/release-checks` | 00004, 00019 |

## Gaps

- The deferred agoge findings 17, 19, 22, 24 and 26 have no PRD, by decision. They stay in `agoge-2026-12-11.md`.
- Two checks need a person and a headless Claude run: finding 1 after 00014, and the `FULL_DIFF_OMITTED` marker after 00018. They are in the agoge report's minutes, in no PRD.
- `.github/workflows/ci.yml` does not lint `dev/bin/release-checks` (carried from 2026-12-10). PRD 00019 lints it locally in its own acceptance only.
- The security lane of the agoge run has not run yet. Its findings, if any, are not in this backlog.

## End state after this batch

With all 17 PRDs done, the 16 accepted agoge findings and the 5 folded ones are fixed in the code that the older PRDs leave behind: `github-state.sh` prints correct output in the six reported cases on top of the fail-loud rework, the stub records its arguments so a wrong gh flag fails a test, memories load for paths with `_`, large branches no longer flood the context, a release cannot drop a skill silently, watch-ci works on a detached HEAD through the new script, and dependency triage skips archived repos through the search rewrite. Still open after the batch: the five deferred findings, the two attended headless checks, and everything the 2026-12-10 report lists under "Still lacking".

## Frontmatter tuning

| PRD | suggestion | why |
|-----|------------|-----|
| 00015 | `catchup: force` (applied) | 00002 and 00003 rewrite the script first |
| 00016 | `catchup: force` | its tests assert on scripts that 00002, 00003, 00008 and 00015 changed |
| 00018 | `catchup: force` | 00002, 00010 and 00011 edit the same SKILL.md first |

## Checks run and skipped

Run: `check_links.py --root .` before and after (7 findings both times, none under `prds/`). `ground_prd.py` on `backlog/` before (11 blocking rows) and on all 17 files after (0 blocking, 0 unverified). Law read from `~/.agents/skills/create-prd/SKILL.md` and `assets/minimal.md`. Anchor texts of 00014 to 00019 confirmed with `rg` in the current tree. `gh run list --help` and `gh search prs --help` read for `--commit` and `--archived`. `scripts/release-plugin` in the sibling repo read for the order of its steps.

Skipped or unverified:

- `assets/standard.md` and `assets/example_prd_rpg.md` were not read again; the edits to 00002, 00003, 00005 and 00008 added lines inside existing sections and changed no heading.
- The plan-tasks budget and tier rules were not consulted: no PRD in scope is near a size or tier limit (largest in scope 108 lines; 00008 is now 160).
- The lane classifier was not run. Which lane each PRD gets is not known.
- `gh search prs --archived=false` and `gh run list --commit` were confirmed in the help text only. No query was sent.
- `ground_prd.py` with a `prds/wip` argument was not run; `wip/` does not exist.
- Sequence numbers on other git refs were not scanned.
- Lenses A to D were not repeated on 00004, 00006, 00007, 00009, 00010 and 00013.
- No subagent was used; all lenses ran inline.

## Decisions applied

All made by the reviewing agent under standing authorization, in one pass on 2026-12-13. The operator can reverse any of them; each is a text edit or a `git mv`.

- [00005] absorbed findings 11 and 25: Feature "Resolve target run" selects by commit; Feature "Notify via ntfy" keeps the 0.5.2 rule order with the fall-through; three test cases added to the Phase 0 task; two `Fixed` entries added to the changelog task; two Test Strategy scenarios; Risks updated.
- [00008] absorbed findings 13 and 18: `--archived=false` in the query Feature, in the failing-tests task and in Risks; four login forms in the SKILL.md Feature and task; changelog text extended. Earlier the same day: the measured baseline (finding 20) and the `is_bot` risk.
- [00020, 00021] moved to `prds/hold/`.
- [00014, 00018] the headless-run Risk lines reworded as attended follow-ups.
- [00015] `catchup: force`; conventions paragraph; fix 3 rewritten; `--repo` exclusions; GH_REPO without backticks; `CHANGELOG.md` in a Location; shellcheck command named.
- [00016] premises A and B in the Solution, the Must-haves and four task lines; sample label without backticks; the Phase 0 acceptance runs the two affected suites, not the full suite.
- [00017] the task names the `enc=` helper and the header comment; shellcheck command named.
- [00018] `CHANGED` declared; Phase 2 block found by heading; shellcheck command named.
- [00019] check placed before later gates; two tests assert on text, not on the exit code; ordering fact stated; shellcheck command named.
- [00002] commit hashes without backticks. [00003] `New symbols:` line cleaned, line citation removed from the new task, stub added to the tree.
