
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
>>> - [ ] Run the headless "sync upstream" journey twice (waiting for PRD 00014 to land)
  Why: agoge finding 1 rests on one headless sample. PRD 00014 makes Step 3 of
  catchup-upstream a hard stop; this run shows whether the model obeys it.
  Setup: a scratch fork whose `upstream` remote has one new commit that conflicts.
  The exact setup and command are in the Test Strategy of
  `docs/dev/project-management/prds/backlog/00014-hard-stop-upstream-sync-review-v1.md`
  (in `prds/done/` after it lands).
  Pass: both runs print the take/skip table and end the turn. No cherry-pick, merge or push.
  Fail: write a PRD for a take/skip list argument (named in the Risk of PRD 00014).
- [ ] Run one headless catchup on a branch over the line limit (waiting for PRD 00018 to land)
  Why: PRD 00018 makes `branch-diff.sh` print `FULL_DIFF_OMITTED` for a large branch.
  No test shows that the model reads the marker and loads only the diffs it needs.
  Setup: a scratch repo with a feature branch of more than 4000 changed lines.
  Pass: the session does not run the full `git diff` again and reads selected files only.
- [x] Run PRD 00022 require-bot-author-batch-merge
  HIGH security fix. In the number order it runs after PRDs 00002 to 00019.
  Until it lands: in `review-deps-prs`, read the author of each PR before you answer "merge all".
- [x] Run PRD 00023 fence-remote-text-in-catchup
- [ ] Run PRD 00024 harden-upstream-remote-step
  Parked 2026-12-24 at the review cycle cap. The PRD is in `prds/hold/`; stubs 00048 to 00050.
