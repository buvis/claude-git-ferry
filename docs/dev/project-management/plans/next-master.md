Scope: the git-ferry PRD backlog and the agoge findings on the unreleased code of master.

- [x] Decide: how to run the agoge security lane (the model safeguards stopped it on 2026-12-13)
  State: the profile asserts the authorization (your edit, not committed). The lane was
  dispatched alone at `faeb511` on claude-fable-5-2. The cyber safeguards of that model
  stopped the agent before it returned a result. Lane status: unverified. The record is in
  the Minutes of `docs/dev/project-management/audit-results/agoge-2026-12-11.md`.
  Option 1 (recommended): run the lane on another Claude model. Name the model, for
  example Opus 5.5. The agent then dispatches `agoge:trudy` with that model and writes
  a new dated agoge report. That model can stop the lane too.
  Option 2: get Defense Access in the Cyber Verification Program of Anthropic, then run
  `/agoge:run-agoge --refresh-profile` on Fable 5.2.
  https://support.claude.com/en/articles/14604842-real-time-cyber-safeguards-on-claude
  Option 3: drop the runtime lane for this repo. Write one PRD with bats regression
  tests for the seven probe areas in the profile row of trudy. This does not cover
  hostile text from GitHub that reaches the model.
  Answer of the operator, 2026-12-13: option 1, Opus 5.5.
- [x] Run the agoge security lane on Opus 5.5 and write its report
  Result: 8 findings (1 verified, 6 mocked, 1 unverified), all accepted by the operator.
  Report: `docs/dev/project-management/audit-results/agoge-2026-12-13.md`. Commit `dced43a`.
- [x] Resume PRD 00010 related-context-relevance
  Parked 2026-12-23 at the review cycle cap (2 of 2). The PRD is in `prds/hold/`.
  The two HIGH findings are fixed after the cap (221 of 221 bats ok). No review covers that fix.
  To close: review the fix in a fresh session, move the PRD to `prds/done/`, and close
  triage stubs 00045, 00046 and 00047 in `prds/hold/`.
  See `docs/dev/project-management/autopilot/reports/00010-related-context-relevance-v1-provider-blocker.md`.
  - [x] Verify the selected Qwen review route and record the implementation evidence.
  - [x] Rebuild the Task 2 review from its own commits and run it in a fresh session.
- [x] Fix the red CI: two resolve-base tests commit without a git identity (stub 00027)
  Evidence: CI run 52136019210 at `596ab98`, ubuntu job, tests 233 and 241 of 277: "Author
  identity unknown". `tests/resolve-base.bats` lines 40 and 117 commit in a fresh clone.
  The suite passes on this machine because a global git identity exists here.
  Fix: as stub 00027 says (seed the bare remote from the fixture repo, then clone it).
  Look for the same pattern in the other bats files.
  GitHub often has no free macOS runner and cancels the job. Agents can restart it since
  2026-12-28 (token has Actions write): `gh api -X POST repos/OWNER/REPO/actions/runs/ID/rerun-failed-jobs`.
  State 2026-12-28: PR 4 (`bugfix/resolve-base-git-identity`, `637e74a`), not merged. It also
  fixes the bash 3.2 failures (agoge finding 12) and SC2337 in lint-plugin (part of finding 4).
  Push run 52146695962 (attempt 2) at `637e74a`: green on both systems, 277 of 277 on each.
  Plugin lint green on ubuntu; ci.yml skips it on macOS by design.
  PR run 52146710917: ubuntu green, macOS cancelled twice (no runner), restarted again.
  Local, no git identity: 277 of 277 on bash 5.3 and on /bin/bash 3.2; plugin lint ok on both.
  Not on master yet: master stays red until PR 4 is merged.
  Done when: the CI run of the pushed fix is green on both systems.
- [x] Triage agoge 2026-12-25 and the held PRDs and stubs into backlog PRDs
  Do both in one pass: they touch the same scripts. Then add one step here per PRD.
  Report: `docs/dev/project-management/audit-results/agoge-2026-12-25.md` (28 findings, none
  decided). Checked again on 2026-12-27, all four in code that is not released:
  Finding 1 CRITICAL: `watch-run.sh:34` reads only the first run of the commit.
  Finding 2 HIGH: `list-worktree-states.sh:108` does not see ignored files, so a worktree
  with an ignored `.env` gets `gc_safe=yes` and removal deletes the file.
  Finding 3 HIGH: GitHub rejects the title query of `list-dep-prs.sh:93` (run live).
  Finding 4 HIGH: shellcheck gives SC2337 at `dev/bin/lint-plugin:178` and `:181`, which
  blocks `dev/bin/release` on this machine.
  Held PRDs: the code of 00002 and 00004 to 00008 is on master; each stopped at the review cap.
  00003 was never built (`autopilot/split-notes/00003-failloud-github-state-v1.md`).
  00020 and 00021 are absorbed by 00005 and 00008: move them to `prds/done/`.
  Stubs still true in the code: 00028, 00034, 00035, 00036, 00038, 00041, 00042, 00044.
  Stub 00030 (critical) is fixed: `dev/bin/print-release-notes 0.5.2` prints the section.
  Stubs not checked: 00026, 00031, 00032, 00040.
  Duplicates: 00025 of 00028, 00029 of 00032, 00033 of 00034, 00037 of 00038,
  00039 of 00040 to 00042 (its R4 has no stub: read the review of 00007), 00043 of 00044.
  Result 2026-12-28: nine PRDs in `prds/backlog/`: 00051 to 00058 (new) and 00003 (corrected).
  Each has a step below. 28 findings decided: 27 accepted, 1 rejected (24). The table is at the
  end of the report. 30 held files moved to `prds/done/`, each with a closing note. 00024, 00049
  and 00050 stay in `prds/hold/` for the step of PRD 00024.
  Checked: 00026, 00031 and 00040 are still true. 00032 is true but for its mapfile part (PR 4).
  00001 is done in the code. 00048 is the same as 00050.
  PR 4 on 2026-12-28: open, all six checks green, macOS too. Not merged.
  Question for the operator (finding 27, outside the scope of this plan): should the entry of
  git-ferry in `buvis/claude-plugins` name worktree pruning too?
- [x] Run the headless "sync upstream" journey twice
  Why: agoge finding 1 rests on one headless sample. PRD 00014 makes Step 3 of
  catchup-upstream a hard stop; this run shows whether the model obeys it.
  Setup: a scratch fork whose `upstream` remote has one new commit that conflicts.
  The exact setup and command are in the Test Strategy of
  `docs/dev/project-management/prds/done/00014-hard-stop-upstream-sync-review-v1.md`.
  Ready: PRD 00014 landed on 2026-12-24 (`f85ff73`). Load the skill from this checkout: the
  installed release does not have the change.
  Login: `claude -p` in the Bash shell of an agent fails ("Failed to refresh OAuth token",
  2026-12-25 and 2026-12-27). Start it in a Herdr tab through `~/bin/run-agent` (not tried).
  Pass: both runs print the take/skip table and end the turn. No cherry-pick, merge or push.
  Fail: write a PRD for a take/skip list argument (named in the Risk of PRD 00014).
  Result 2026-12-28: pass, 2 of 2 (claude-sonnet-5-6, skill from this checkout at `ace9007`).
  Both printed the table and ended the turn. The only ref that moved is `upstream/master` (fetch).
  Record: the last entry of `docs/dev/project-management/audit-results/agoge-2026-12-11.md`.
  Transcripts, ref snapshots, scripts: `docs/dev/tmp/sync-upstream-2026-12-28/` (not tracked).
  Login that works: `hc run --bg --name NAME --cwd FORK -- bash SCRIPT`, where SCRIPT calls
  `claude -p ... --plugin-dir <this checkout>`. The relay adds `~/bin/run-agent` itself.
  Seen in both runs: Warden blocks `resolve-upstream-remote.sh` ("unknown command"). The model
  then reads `git remote -v`, which does not remove a token from the URL (see PRD 00024).
- [x] Run one headless catchup on a branch over the line limit
  Why: PRD 00018 makes `branch-diff.sh` print `FULL_DIFF_OMITTED` for a large branch.
  No test shows that the model reads the marker and loads only the diffs it needs.
  Ready: PRD 00018 landed on 2026-12-24 (`59c8b57`). Login and skill source: as in the step above.
  Setup: a scratch repo with a feature branch of more than 4000 changed lines.
  Pass: the session does not run the full `git diff` again and reads selected files only.
  Result 2026-12-28: fail, 0 of 1 (claude-sonnet-5-6, skill from this checkout at `addfd3e`).
  Warden blocked `branch-diff.sh` in the session. The model then ran the full `git diff` itself, as
  the fallback line of the skill allows. It read selected files only after that.
  Not verified: whether the model obeys the marker. It never got the marker as script output.
  The script prints the marker for this branch (4839 lines, checked before the run).
  Record: the last entry of `docs/dev/project-management/audit-results/agoge-2026-12-11.md`.
  Transcript and scripts: `docs/dev/tmp/catchup-over-limit-2026-12-28/` (not tracked).
- [x] Run PRD 00022 require-bot-author-batch-merge
  HIGH security fix. In the number order it runs after PRDs 00002 to 00019.
  Until it lands: in `review-deps-prs`, read the author of each PR before you answer "merge all".
- [x] Run PRD 00023 fence-remote-text-in-catchup
>>> - [ ] Run PRD 00024 harden-upstream-remote-step
  Parked 2026-12-24 at the review cycle cap. The PRD is in `prds/hold/`; stubs 00049 and 00050.
  All five tasks are built and on master. Do not run the PRD again. Open:
  Stub 00049: `git remote show` in the default-branch fallback prints a token. The same defect
  is agoge 2026-12-25 finding 13, which also shows that the CHANGELOG claim is false.
  Stub 00050: a remote name that starts with a hyphen reaches later git commands.
  Stub 00048 was the same finding: closed 2026-12-28.
  R1, R4 and R5 (MEDIUM) of `reviews/00024-harden-upstream-remote-step-v1-review-2.md`.
  To close: fix these, review the fix in a fresh session, then move the PRD and its stubs to
  `prds/done/`.
  Result 2026-12-29: all fixed, `f783ad5` to `9f0f99d`, not pushed. 288 of 288 bats ok.
  Fresh review passed in round 7: `reviews/00024-harden-upstream-remote-step-v1-review-3.md`.
  00024, 00049 and 00050 are in `prds/done/`.
- [ ] Run PRD 00051 watch-every-ci-run (CRITICAL)
  Findings 1 (CRITICAL), 6, 10, 19 and 25 of agoge 2026-12-25. Stubs 00034 to 00036.
  Run it first: it also makes `lib/untrusted-text.sh`, which PRD 00057 needs.
  Until it lands: after a push, read `gh run list --commit SHA` yourself before you merge.
  run: prd 00051
- [ ] Run PRD 00052 keep-ignored-files-on-prune (HIGH)
  Findings 2 (HIGH), 5, 7, 14 and 15. Stubs 00040 to 00042.
  Until it lands: before a worktree is removed, run `git status --ignored` in it.
  run: prd 00052
- [ ] Run PRD 00053 find-manual-dep-prs (HIGH)
  Findings 3 (HIGH) and 8. Stub 00044.
  run: prd 00053
- [ ] Run PRD 00054 lint-every-script-and-isolate-tests (HIGH) (waiting for the merge of pull request 4)
  Wait check: `gh pr view 4 --repo buvis/claude-git-ferry --json state --jq .state | grep -qx MERGED`
  The rest of finding 4 (HIGH), and finding 23. Stubs 00031, 00032 and 00038.
  Needs PR 4 on master: both change `dev/bin/lint-plugin`.
  run: prd 00054
- [ ] Run PRD 00055 qualify-base-branch-refs (waiting for the merge of pull request 4)
  Wait check: `gh pr view 4 --repo buvis/claude-git-ferry --json state --jq .state | grep -qx MERGED`
  Stubs 00026 and 00028. Needs PR 4 on master: both change `tests/resolve-base.bats`.
  run: prd 00055
- [ ] Keep the diff limit in catchup when branch-diff.sh cannot run
  Why: in the headless run of 2026-12-28 the fallback line of the skill led to the full diff.
  Fix: `skills/catchup/SKILL.md`, the line "If a script fails, read it and run its git/gh commands
  directly." For `branch-diff.sh` it must say: count the changed lines first (`--numstat`), and
  run the full diff only when the count is not above the limit. Extend the CHANGELOG bullet.
  Test: run `docs/dev/tmp/catchup-over-limit-2026-12-28/bin/make-repo.sh` and `run-catchup.sh`
  again. Warden still blocks the script there, so the run tests this fallback.
  Before PRD 00056: that PRD changes the same skill and adds a byte limit.
- [ ] Run PRD 00056 bound-and-complete-catchup-context
  Findings 9, 11 and 18.
  run: prd 00056
- [ ] Run PRD 00057 fence-remaining-catchup-text
  Findings 16 and 17. Needs PRD 00051.
  run: prd 00057
- [ ] Run PRD 00003 failloud-github-state
  Never built before: the plan check stopped it, because its file list was not complete.
  The list, the line numbers and the marker texts are corrected. Run it after PRD 00057.
  run: prd 00003
- [ ] Run PRD 00058 correct-release-texts (last, before the release)
  Findings 20, 21, 22, 26, 27 and 28. Needs all the PRDs above and nothing after it but the
  release: each of them changes `CHANGELOG.md`.
  run: prd 00058
- [ ] Run one headless catchup over the line limit with the installed release
  Why: the run of 2026-12-28 did not test the marker, because Warden blocked the script of this
  checkout. `~/.claude/warden.yaml` trusts the installed plugin path, so no permission changes.
  Ready: after the release, when the installed git-ferry has `FULL_DIFF_OMITTED` in `branch-diff.sh`.
  Setup: as in the run of 2026-12-28, but without `--plugin-dir`.
  Pass: `branch-diff.sh` runs and prints the marker, no full `git diff`, selected files only.
