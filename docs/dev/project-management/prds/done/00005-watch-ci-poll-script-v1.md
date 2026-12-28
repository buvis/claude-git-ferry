# Deterministic Watch-CI Polling Script

Closed 2026-12-28: the code is on master; the work stopped at the review cap. PRD 00051 takes the open review findings.

## Overview

### Problem Statement
`skills/watch-ci/SKILL.md` is prose-only: it instructs the agent to resolve the run id, poll `gh run view` every 30 seconds, time out after 15 minutes, back off to 60 seconds on rate limits, collect failure logs, and fire an optional ntfy notification. Every poll is an LLM round trip, so a 10-minute CI run burns ~20 model turns doing `sleep`-shaped work. This violates the project's ai-app-design rule (retries, backoff, and polling belong in code, not the model) and contradicts the plugin's own architecture, where catchup and review-deps-prs delegate deterministic work to tested scripts. Prose also cannot be tested: the existing bats harness covers every script in the repo, but watch-ci has none.

### Target Users
Anyone running watch-ci after a push: they get the same outcome with one tool call instead of a poll-per-turn loop, at lower token cost and with tested timeout/backoff behavior.

### Success Metrics
- One script invocation covers identify, poll, timeout, failure-log collection, and notification; SKILL.md contains no polling loop instructions.
- The script's branches are covered by bats tests using the existing gh stub (>= 80%, per project rule).
- Poll interval and timeout are env-overridable, so tests run in milliseconds and users can tune waits.
- The script's final `RESULT:` line is machine-readable; the skill branches on it without re-querying gh.

## Functional Decomposition

### Capability: Deterministic CI watching
One blocking script call that returns when CI finishes or limits are hit.

#### Feature: Resolve target run
- **Description**: Find the workflow run for the current commit.
- **Inputs**: `git rev-parse HEAD`, gh.
- **Outputs**: A run id, or a `RESULT: no_runs` outcome.
- **Behavior**: `gh run list --commit "$(git rev-parse HEAD)" --limit 5 --json databaseId,status,conclusion,workflowName,createdAt,headSha`, and take the most recent run. No branch name is used, so a detached HEAD (a checked-out release tag) works. If absent, wait 10s and retry once (a just-pushed run may not be registered yet); still absent -> report no_runs. Amended 2026-12-13 (agoge report `docs/dev/project-management/audit-results/agoge-2026-12-11.md`, finding 11): the shipped step runs `gh run list --branch $(git branch --show-current)`, which on a detached HEAD becomes `--branch --limit` and fails with a gh usage error. `gh run list --help` documents `--commit` (checked 2026-12-13).

#### Feature: Poll until completion
- **Description**: Block until the run completes or the timeout fires.
- **Inputs**: Run id; `WATCH_CI_POLL_SECONDS` (default 30), `WATCH_CI_TIMEOUT_SECONDS` (default 900).
- **Outputs**: Final status/conclusion, or a timeout outcome with the last-seen status.
- **Behavior**: Loop on `gh run view --json status,conclusion`; sleep the interval between polls; on gh stderr indicating rate limiting, double the interval (cap 60s); on timeout, stop and report.

#### Feature: Collect failure details
- **Description**: On failure, gather what the agent needs to debug.
- **Inputs**: The completed run id.
- **Outputs**: Failed-job names and `gh run view --log-failed` output, printed in labeled sections.
- **Behavior**: Only on `conclusion: failure`; a log-fetch error prints an `(unavailable: ...)` marker instead of failing the whole watch.

#### Feature: Notify via ntfy
- **Description**: Optional notification on completion, by the first rule that applies. This is the rule order that 0.5.2 shipped in `skills/watch-ci/SKILL.md` step 4; the script keeps it.
- **Inputs**: The file `$HOME/.claude/hooks/notify.py` (when it exists); `NTFY_URL`, `NTFY_TOPIC` env vars; the conclusion, the repo and the branch (the short commit hash when HEAD is detached).
- **Outputs**: One notification, or nothing when no rule applies.
- **Behavior**: Rule 1: when `$HOME/.claude/hooks/notify.py` exists, run `python3 "$HOME/.claude/hooks/notify.py" --send "CI <conclusion>" "<repo> <branch>"`. Rule 2: when `NTFY_URL` and `NTFY_TOPIC` are both set, run `curl -sS --fail-with-body --netrc-optional -d "CI <conclusion> for <branch>" "${NTFY_URL}/${NTFY_TOPIC}"`. If rule 1 exits non-zero and rule 2 applies, fall through to rule 2 (agoge report, finding 25: another user's `notify.py` may expect a different interface, and today its failure stops the ntfy fallback). Report a notification error only when no rule delivered; a notification failure never changes the exit outcome. The tests run with `HOME` set to a temp directory, so the real hook never runs. Amended 2026-12-13 (agoge report `docs/dev/project-management/audit-results/agoge-2026-12-13.md`, finding 3): the repo and the branch reach both commands as quoted shell variables that the script sets itself, and `skills/watch-ci/SKILL.md` keeps no notification command with a `{repo}` or `{branch}` placeholder. In the shipped step the agent pastes the branch into a double-quoted template, and a branch named `feat/$(touch canary)` then runs its code.

#### Feature: Structured outcome
- **Description**: A machine-readable final line plus matching exit code.
- **Inputs**: The watch outcome.
- **Outputs**: `RESULT: success | failure | cancelled | timeout | no_runs` as the last stdout line; exit 0 for success, non-zero otherwise.
- **Behavior**: Exactly one RESULT line, always emitted; gh missing/unauthenticated exits non-zero with the message before any RESULT line.

### Capability: Skill delegation
Make the SKILL.md a thin consumer of the script.

#### Feature: SKILL.md invokes the script
- **Description**: Replace the manual loop with one script call and result interpretation.
- **Inputs**: The script's stdout and RESULT line.
- **Outputs**: The user-facing summary; on failure, the debugging offer (`superpowers:systematic-debugging` if available).
- **Behavior**: Run `"${CLAUDE_SKILL_DIR}/scripts/watch-run.sh"`; branch on RESULT; keep the existing error-handling table semantics (no remote, unauthenticated, no runs).

## Structural Decomposition

### Repository Structure

```
skills/watch-ci/
├── SKILL.md               # Maps to: SKILL.md invokes the script
└── scripts/
    └── watch-run.sh       # Maps to: Deterministic CI watching
tests/
└── watch-run.bats         # Maps to: watch-run.sh coverage (existing harness + gh stub)
.github/workflows/
└── ci.yml                 # Maps to: Deterministic CI watching (lint step lists the new script, EDIT)
```

### Module: skills/watch-ci/scripts
- **Maps to capability**: Deterministic CI watching
- **Responsibility**: Block until the relevant run completes; report outcome, failure detail, and notification deterministically.
- **Exports**:
  - `watch-run.sh` - the blocking watcher with env-tunable interval/timeout and a final RESULT line
- New symbols: `watch-run.sh`, `WATCH_CI_POLL_SECONDS`, `WATCH_CI_TIMEOUT_SECONDS`

### Module: skills/watch-ci/SKILL.md
- **Maps to capability**: Skill delegation
- **Responsibility**: Invoke the script, interpret RESULT, summarize for the user, offer debugging on failure.
- **Exports**: watch-ci workflow prose

## Dependency Graph

### Foundation Layer (Phase 0)
No dependencies - built first. Tests reuse the existing 00001 harness (temp repos, gh PATH stub); the stub gains `gh run view`/`gh run list` behaviors driven by fixture files.

- **gh-stub run-watching fixtures**: canned run-list/run-view responses, including a sequence that flips from in_progress to completed.

### Core Layer (Phase 1)
- **watch-run.sh**: Depends on [gh-stub run-watching fixtures].

### Integration Layer (Phase 2)
- **SKILL.md rewrite**: Depends on [watch-run.sh].

## Implementation Phases

### Phase 0: Foundation
**Goal**: Failing tests that pin the contract.

**Tasks**:
- [ ] Extend the gh stub/fixtures so `gh run list`/`gh run view` replay a scripted sequence (in_progress -> completed) and can simulate rate-limit stderr (no deps) - Acceptance: stub replays a sequence file deterministically.
- [ ] Write failing `watch-run.bats`: success path, failure path with log collection, no_runs after retry, timeout with tiny `WATCH_CI_TIMEOUT_SECONDS`, ntfy fired only when both env vars set, a detached HEAD resolves the run by commit, a fake `notify.py` in the temp `HOME` is called when it exists, a `notify.py` that exits 1 falls through to ntfy, on a branch named `feat/$(touch canary)` the fake `notify.py` receives that name as written and no file named canary appears (no deps) - Acceptance: tests fail before the script exists.

**Exit Criteria**: Test list covers every RESULT value; all red.

### Phase 1: Core
**Goal**: The watcher itself.

**Tasks**:
- [ ] Implement `watch-run.sh` (resolve, poll, timeout, backoff, failure detail, ntfy, RESULT line) (depends on: Phase 0) - Acceptance: all watch-run tests green; shellcheck clean; coverage table added to `tests/README.md`; `skills/watch-ci/scripts/*.sh` is in the first `shellcheck` command of the "Lint shell scripts" step, so `rg -n 'skills/watch-ci/scripts' .github/workflows/ci.yml` returns a hit (added 2026-12-13: without it CI never lints the new script).

**Exit Criteria**: `bats tests/` green including the new suite, fast (no real 30s sleeps in tests).

### Phase 2: Integration
**Goal**: The skill consumes it.

**Tasks**:
- [ ] Rewrite SKILL.md to call the script and branch on RESULT; keep the debugging offer and error-handling table (depends on: Phase 1) - Acceptance: `rg -n 'sleep|every 30 seconds|poll again' skills/watch-ci/SKILL.md` returns nothing and `rg -n 'scripts/watch-run.sh' skills/watch-ci/SKILL.md` returns one hit; `rg -n -F '{branch}' skills/watch-ci/SKILL.md` returns nothing.
- [ ] CHANGELOG `Changed` entry (watch-ci now polls via a script) and three `Fixed` entries prefixed `**watch-ci**:` (works on a detached HEAD; falls back to ntfy when the notify hook fails; a branch name with shell syntax reaches the notification as text and runs nothing) (depends on: Phase 1) - Acceptance: the four entries are under Unreleased.

**Exit Criteria**: `tests/lib/bats-core/bin/bats tests/watch-run.bats` green.

## Test Strategy

### Critical Scenarios
- **Happy path**: stub replays in_progress -> completed/success -> `RESULT: success`, exit 0.
- **Happy path**: completed/failure -> failed-job section, log-failed section, `RESULT: failure`, non-zero exit.
- **Edge case**: no run for HEAD on first query, present on retry -> watched normally; absent on both -> `RESULT: no_runs`.
- **Edge case**: timeout reached while in_progress -> `RESULT: timeout`, last-seen status reported.
- **Edge case**: detached HEAD -> the run is found by commit; the notification names the short commit hash.
- **Error case**: `notify.py` exists and exits 1, ntfy vars set -> the curl runs; no notification error is reported.
- **Edge case**: the current branch is named `feat/$(touch canary)` -> the notification holds the name as written; no file named canary appears.
- **Error case**: gh unauthenticated -> non-zero exit, documented message, no RESULT line.

## Risks

- **Sleeps make tests slow**: all intervals env-overridable; tests set them near zero. Never hardcode the 30s/900s values inline.
- **Polling semantics drift from gh's JSON shape**: the stub fixtures mirror real `gh run list/view --json` output captured once; a comment in the fixture notes the gh version.
- **Long-blocking Bash call in the harness**: the Bash tool default timeout (120s) is below the 15-minute watch ceiling; SKILL.md must tell the agent to pass an explicit timeout when invoking the script.
- **Default-branch coupling**: the script selects the run by commit and needs no branch name; it never hardcodes `master`/`main`, consistent with the distributed-plugin rule (see PRD 00002). Selecting by commit shows every run for that commit, not only the current branch's; that is intended.
- **Double notification**: a failing hook may have acted before it failed, so the fall-through can send a second notification. Accepted.
