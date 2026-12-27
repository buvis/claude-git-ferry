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
>>> - [ ] Fix the red CI: two resolve-base tests commit without a git identity (stub 00027)
  Evidence: CI run 52136019210 at `596ab98`, ubuntu job, tests 233 and 241 of 277: "Author
  identity unknown". `tests/resolve-base.bats` lines 40 and 117 commit in a fresh clone.
  The suite passes on this machine because a global git identity exists here.
  Fix: as stub 00027 says (seed the bare remote from the fixture repo, then clone it).
  Look for the same pattern in the other bats files.
  macOS has no result yet: GitHub had no free runner on 2026-12-27 and cancelled the job of
  runs 52136019210 and 52136378673. Agents cannot restart a run (token without that access);
  the push of the fix starts a new one. Agoge finding 12 expects failures there (bash 3.2).
  "Lint plugin packaging" did not run in CI: the bats failure skipped it.
  State 2026-12-27: PR 4 (`bugfix/resolve-base-git-identity`, `637e74a`), not merged. It also
  fixes the bash 3.2 failures (agoge finding 12) and SC2337 in lint-plugin (part of finding 4).
  Runs 52146695962 and 52146710917: ubuntu green, plugin lint included. macOS: both jobs
  cancelled before a runner started them, so there is still no macOS result.
  Local, no git identity: 277 of 277 on bash 5.3 and on /bin/bash 3.2; plugin lint ok on both.
  To close: get a macOS result for PR 4 (re-run the cancelled jobs when runners are free).
  Done when: the CI run of the pushed fix is green on both systems.
- [ ] Triage agoge 2026-12-25 and the held PRDs and stubs into backlog PRDs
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
- [ ] Run the headless "sync upstream" journey twice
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
- [ ] Run one headless catchup on a branch over the line limit
  Why: PRD 00018 makes `branch-diff.sh` print `FULL_DIFF_OMITTED` for a large branch.
  No test shows that the model reads the marker and loads only the diffs it needs.
  Ready: PRD 00018 landed on 2026-12-24 (`59c8b57`). Login and skill source: as in the step above.
  Setup: a scratch repo with a feature branch of more than 4000 changed lines.
  Pass: the session does not run the full `git diff` again and reads selected files only.
- [x] Run PRD 00022 require-bot-author-batch-merge
  HIGH security fix. In the number order it runs after PRDs 00002 to 00019.
  Until it lands: in `review-deps-prs`, read the author of each PR before you answer "merge all".
- [x] Run PRD 00023 fence-remote-text-in-catchup
- [ ] Run PRD 00024 harden-upstream-remote-step
  Parked 2026-12-24 at the review cycle cap. The PRD is in `prds/hold/`; stubs 00048 to 00050.
  All five tasks are built and on master. Do not run the PRD again. Open:
  Stub 00049: `git remote show` in the default-branch fallback prints a token. The same defect
  is agoge 2026-12-25 finding 13, which also shows that the CHANGELOG claim is false.
  Stub 00050: a remote name that starts with a hyphen reaches later git commands.
  Stub 00048 is the same finding.
  R1, R4 and R5 (MEDIUM) of `reviews/00024-harden-upstream-remote-step-v1-review-2.md`.
  To close: fix these, review the fix in a fresh session, then move the PRD and its stubs to
  `prds/done/`.
