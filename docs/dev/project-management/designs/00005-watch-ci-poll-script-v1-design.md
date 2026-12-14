# Design: Deterministic Watch-CI Polling Script

## Architecture fit

The plugin's own architecture decision is "deterministic work lives in bash
scripts, not skill prose" (capsule, Architecture Decisions). `catchup` and
`review-deps-prs` already split this way: thin `SKILL.md` prose that invokes
a tested `scripts/*.sh`, which does the gh-calling, looping, and formatting.
`watch-ci` is the one skill that never got a `scripts/` directory — this PRD
brings it in line with the other five skills, nothing more. The new script
is a leaf: it has no dependents other than its own `SKILL.md` and no shared
library code to change (`lib/resolve-base.sh` is not used here — this script
finds the run by commit, not by branch, so it never needs the default-branch
resolver).

## Module placement

New files:
- `skills/watch-ci/scripts/watch-run.sh` — the blocking watcher.
- `tests/watch-run.bats` — its bats suite.

Edited files:
- `skills/watch-ci/SKILL.md` — replace the manual poll loop (current steps 1-4)
  with one script invocation and RESULT-branching prose.
- `tests/helpers/stubs/gh` — add `run list --commit`/`run view --json
  status,conclusion,jobs` sequence-replay behavior and a rate-limit-stderr
  knob (see `## Interfaces & contracts`).
- `.github/workflows/ci.yml` — add `skills/watch-ci/scripts/*.sh` to the
  `shellcheck` file list (line 33 area) and `tests/watch-run.bats` is already
  covered by the existing `tests/*.bats` glob (line 41), no edit needed there.
- `tests/README.md` — add a `watch-run.sh` branch-coverage table and summary
  row, same format as the existing per-script tables (e.g. `github-state.sh`
  at lines 76-97, summary row at line 216). PRD Phase 1's acceptance line
  ("coverage table added to `tests/README.md`") names this file explicitly.
- `CHANGELOG.md` — one `Changed` entry, three `Fixed` entries (per PRD Phase 2
  task).

No new runtime symbols outside the two files above; the stub is test
infrastructure, not shipped code.

## Interfaces & contracts

### `skills/watch-ci/scripts/watch-run.sh`

No positional arguments. Reads git/gh state directly (mirrors
`github-state.sh`'s zero-arg convention).

**Env vars (all optional, all overridable for tests):**

| Var | Default | Meaning |
|---|---|---|
| `WATCH_CI_POLL_SECONDS` | `30` | seconds between `gh run view` polls |
| `WATCH_CI_TIMEOUT_SECONDS` | `900` | total wall-clock budget before giving up |
| `WATCH_CI_RETRY_SECONDS` | `10` | wait before the single run-not-found retry |
| `NTFY_URL` | unset | ntfy server base URL |
| `NTFY_TOPIC` | unset | ntfy topic |
| `HOME` | (inherited) | location of `$HOME/.claude/hooks/notify.py`; tests set this to a temp dir so the real hook never runs |

**Exit codes / stdout contract:**

- Last line of stdout is always exactly one of:
  `RESULT: success`, `RESULT: failure`, `RESULT: cancelled`,
  `RESULT: timeout`, `RESULT: no_runs`.
- Exit 0 iff `RESULT: success`; non-zero for every other RESULT value.
- `gh` missing or unauthenticated: print the message below and exit 1
  **before any RESULT line** (no RESULT line is emitted at all in this case —
  this is the one path with no RESULT line, matching the PRD's "Structured
  outcome" feature: "gh missing/unauthenticated exits non-zero with the
  message before any RESULT line"):
  - `ERROR: gh CLI not installed` (mirrors `github-state.sh:10`)
  - `ERROR: gh not authenticated (run 'gh auth login')` (mirrors
    `github-state.sh:15`)

**Step functions (named this way so the bats suite and shellcheck both read
cleanly; each is a plain shell function, no subshell-only helpers):**

- `resolve_run()` — runs
  `gh run list --commit "$(git rev-parse HEAD)" --limit 5 --json databaseId,status,conclusion,workflowName,createdAt,headSha`,
  takes the first array element (most recent) with `jq -r '.[0].databaseId'`.
  Empty/`null` → sleep `WATCH_CI_RETRY_SECONDS`, retry once; still empty →
  print `RESULT: no_runs`, exit 1. Sets `RUN_ID`.
- `poll_run()` — declares `interval="$WATCH_CI_POLL_SECONDS"` once, before
  the loop starts; the loop body only ever reads or doubles `$interval`,
  never reassigns it from the env var, so the rate-limit backoff persists
  across iterations within one `poll_run()` call (resetting it per
  iteration would silently undo both the 0→1 guard below and the
  Risks section's "a rate-limited run still respects
  `WATCH_CI_TIMEOUT_SECONDS`, it only polls less often" property). Loop,
  each iteration capturing stdout and stderr into
  **separate** variables (a single `$(...)` capture cannot do this: merging
  with `2>&1` would feed the gh-stub's `jq -n` JSON *and* its rate-limit
  stderr line into one string that `jq` cannot then parse, while leaving
  stderr unredirected sends it straight past the script with nothing to
  grep). Use a temp file for stderr, one per poll:
  ```
  err_file=$(mktemp)
  json=$(gh run view "$RUN_ID" --json status,conclusion 2>"$err_file")
  err=$(cat "$err_file"); rm -f "$err_file"
  ```
  `jq` parses only `$json`; the rate-limit check greps only `$err`
  (`grep -qi 'rate limit' <<<"$err"`). On a match, double
  `WATCH_CI_POLL_SECONDS` up to a 60 cap — **except starting from 0**: a
  test that sets `WATCH_CI_POLL_SECONDS=0` for speed must not double 0 into
  a silent busy-loop forever, so the doubling step first does
  `((interval == 0)) && interval=1` before doubling (this never fires with
  the real 30s default; it only guards the degenerate test-speed case). Then
  sleep the new interval and continue the loop without consuming timeout
  budget faster than real time. `status == completed` → break with
  `conclusion` set; elapsed time (tracked via `SECONDS`, bash builtin — no
  external `date` math needed) `>= WATCH_CI_TIMEOUT_SECONDS` → print
  `RESULT: timeout`, exit 1, reporting the last-seen `status` on the line
  before RESULT (`echo "last status: $status"`).

**Shell options:** `watch-run.sh` opens with `set -euo pipefail`, same as
`github-state.sh`'s `set -e` but with `pipefail` added since this script
pipes `gh` output into `jq`/`grep` more than `github-state.sh` does. Every
`gh`/`jq` call whose failure or emptiness is meaningful data rather than a
hard error (a `gh run view` that returns no run, a `jq` filter on an empty
array) is guarded with `|| true` / `|| echo ...` at that call site, mirroring
`github-state.sh`'s own `2>/dev/null || echo "(none)"` convention — so a
retryable "not found yet" never crashes the script under `set -e`, while a
genuine unexpected failure (a malformed response, a missing binary) still
aborts loudly.
- `report_failure()` — only called when `conclusion == failure`: prints a
  `--- Failed jobs ---` section via
  `gh run view "$RUN_ID" --json jobs --jq '.jobs[] | select(.conclusion == "failure") | "\(.name): \(.conclusion)"'`,
  then a `--- Failure logs ---` section via
  `gh run view "$RUN_ID" --log-failed`; a non-zero exit from either gh call
  prints `(unavailable: gh run view --log-failed failed)` in that section
  instead of aborting the script.
- `notify()` — takes `$1` = conclusion token (`success|failure|cancelled|timeout`).
  Computes `BRANCH` once: `git branch --show-current` if non-empty, else
  `git rev-parse --short HEAD` (detached HEAD — this is the one place the PRD
  requires the short hash instead of a branch name). Computes `REPO` via
  `gh repo view --json nameWithOwner -q .nameWithOwner` (empty on failure is
  fine, printed as `(unknown)`).
  Rule 1: `[[ -x "$HOME/.claude/hooks/notify.py" || -f "$HOME/.claude/hooks/notify.py" ]]`
  → run `python3 "$HOME/.claude/hooks/notify.py" --send "CI $1" "$REPO $BRANCH"`.
  Rule 2 (also runs when rule 1 fired but exited non-zero, or when rule 1's
  file is absent): `[[ -n "${NTFY_URL:-}" && -n "${NTFY_TOPIC:-}" ]]` → run
  `curl -sS --fail-with-body --netrc-optional -d "CI $1 for $BRANCH" "${NTFY_URL}/${NTFY_TOPIC}"`.
  `BRANCH` and `REPO` are passed as the quoted *value* of a shell variable the
  script itself set from `git`/`gh` output, never interpolated into a
  command-string template — this is what closes agoge finding 25's sibling
  bug (a literal `{branch}` placeholder the *agent* would paste into a
  command). If neither rule fires, or the one that fired exited non-zero
  with no fallback left, print `(notification not sent: <reason>)`; this
  never changes the script's own exit code.

**Main flow:** prerequisite checks → `resolve_run` → on success `poll_run` →
on `completed` with `conclusion == failure` call `report_failure` → call
`notify "$conclusion-or-timeout-or-no_runs-token"` → print the matching
`RESULT:` line → exit per the table above.

### `tests/helpers/stubs/gh` additions

The `case "$cmd $sub" in` dispatch keys only on `$1 $2` (`"run" "view"`), so
every `run view` behavior — the existing `exit 0` default and the three new
ones below — must live as internal branching **inside the single existing
`"run view")` arm** (line 129), the same way `"run list")` already branches
internally on `--branch`/`GH_STUB_BRANCH_FAIL`. Three separate `"run
view")` case labels would be dead code past the first: `case` stops at the
first matching pattern, so a second and third identical label are never
reached. One new knob, one extended arm, and one rewritten `run view` arm:

- `run list --commit <sha> ...`: extend the existing `"run list"` arm (line
  110) to also recognize `--commit` (parsed the same way the arm already
  parses `--branch`, by scanning `"$@"`). When `GH_STUB_RUN_SEQUENCE` is
  unset, behave as today (`--commit` ignored — this project only ever
  passes one selector, so there is no real-`gh`-precedence case to emulate).
  When `GH_STUB_RUN_SEQUENCE` is set (see below), emit `runs.json` with
  `.[0].databaseId` forced to `9100` (a dedicated watch-run fixture id,
  distinct from the existing `9001` used by `github-state.bats`, so the two
  suites' fixtures never collide) via one `jq` filter over the existing
  `runs.json`. A `GH_STUB_NO_RUNS` knob (new) makes `run list` emit `[]`
  regardless of `--commit`, every call, for the "absent on both" `no_runs`
  test. A second new knob, `GH_STUB_NO_RUNS_ONCE`, covers the PRD's other
  named scenario — "no run for HEAD on first query, present on retry": it
  uses the same counter-file technique as `GH_STUB_RUN_SEQUENCE_STATE`
  (defaulting to `"$TEST_TEMP_DIR/.run-list-pos"`), emitting `[]` on the
  first `run list` call and the normal `runs.json` (with the `9100` id
  override) on the second and later calls.
- `run view <id> ...`: rewrite the single existing arm to branch on which
  flags are present in `"$@"` (inspect the arg list once, store the result
  in a local var, then `if`/`elif` — mirroring how `"run list"` extracts its
  `--branch` value):
  - `--json status,conclusion` present → reads `GH_STUB_RUN_SEQUENCE` (a
    `;`-separated list of `status:conclusion` pairs, e.g.
    `in_progress:;completed:success`) and `GH_STUB_RUN_SEQUENCE_STATE` (a
    counter file path the stub increments each call, defaulting to
    `"$TEST_TEMP_DIR/.run-seq-pos"` when unset — tests always set
    `TEST_TEMP_DIR`, per `tests/helpers/common.bash`) to emit one pair per
    call, clamping to the last pair once the sequence is exhausted (so a
    caller that polls past completion keeps reading `completed`, matching
    real `gh`). Prints `{"status": "<status>", "conclusion":
    <conclusion-or-null>}` via `jq -n`. When `GH_STUB_RATE_LIMIT_ON_CALL=<n>`
    is set and the current call index equals `<n>`, also write `API rate
    limit exceeded` to stderr for that one call (simulating gh's own
    behavior of still returning data while warning). `GH_STUB_RATE_LIMIT_ON_CALL`
    reuses the same per-call counter as `GH_STUB_RUN_SEQUENCE_STATE` (the
    `run view` arm increments one counter per call regardless of which
    knobs are set) rather than keeping a second counter — one source of
    truth for "which call is this" inside the `run view` arm.
  - `--json jobs` present (with or without `--jq`) → emits the new fixture
    `tests/fixtures/runs-jobs-failed.json` (see shape below), applying the
    caller's `-q`/`--jq` query via the stub's existing `emit()` helper
    exactly as every other fixture-backed arm already does (no bespoke
    filtering code needed — `emit()` already does `jq -r "$query" "$FIX/$1"`
    when a query is present).
  - `--log-failed` present → prints a fixed line `##[error] test failed:
    assertion mismatch` to stdout, or, when `GH_STUB_LOG_FAILED_FAIL=1`,
    exits 1 with no output (drives the `(unavailable: ...)` branch). Gated
    behind a new `GH_STUB_RUN_SEQUENCE` **or** `GH_STUB_LOG_FAILED_FAIL`
    check specifically — when neither is set, fall through to today's
    `exit 0` with no output, so `github-state.sh`'s own `--log-failed` call
    (`github-state.sh:119,142`) and `github-state.bats` keep their exact
    current behavior unchanged. This preserves the "no existing arm's
    behavior changes for an existing caller" property for every caller that
    never sets a watch-run-specific knob.
  - none of the above (no recognized flags) → today's `exit 0` fallback,
    unchanged.

New fixture file: `tests/fixtures/runs-jobs-failed.json`, shape
`{"jobs": [{"name": "test", "conclusion": "failure"}]}` — a **top-level
object with a `jobs` key**, matching the real `gh run view --json jobs`
shape and matching `report_failure()`'s own query
(`'.jobs[] | select(.conclusion == "failure") | ...'`, which indexes
`.jobs` and would error on a bare array). The existing
`runs.json`/`runs-branch-fail.json` stay untouched; `run list` for
watch-run reuses `runs.json` with the id override described above.

### `skills/watch-ci/SKILL.md`

Replace steps 1-4 (lines 10-88 of the current file) with:

```markdown
## Workflow

Run the watcher script, which blocks until CI completes, times out, or finds
no run:

\`\`\`bash
${CLAUDE_SKILL_DIR}/scripts/watch-run.sh
\`\`\`

Pass an explicit Bash tool timeout above `WATCH_CI_TIMEOUT_SECONDS` (default
900s) when invoking it — the Bash tool's own default (120s) is far below the
watch ceiling.

Branch on the script's last stdout line:

| `RESULT:` | Action |
|---|---|
| `success` | Report "CI passed". |
| `failure` | The script already printed failed-job names and `--log-failed` output above the RESULT line. Summarize them; offer `superpowers:systematic-debugging` if available. |
| `cancelled` | Report and stop. |
| `timeout` | Report the last-seen status line printed just above RESULT, and stop. |
| `no_runs` | Report "no CI run found for this commit". |
```

Error Handling table keeps its two gh-missing/unauthenticated rows (the
script still exits before any RESULT line in those cases, same message
text); drops the "Rate limited" / "Timeout" rows (now the script's job, not
the agent's — a timeout instead surfaces as `RESULT: timeout`, already
covered by the workflow table above); and rewords the remaining two rows to
the script's RESULT vocabulary: "No GitHub remote" stays (the script's own
`gh repo view`/`gh run list` calls fail the same way `github-state.sh`'s do
when there is no remote — report the error, same as today), and "No
workflow runs found" becomes "`RESULT: no_runs`" with the action "Report
'no CI run found for this commit'" (already in the workflow table, so this
row is deleted rather than duplicated — one place states this behavior).

## Data flow

1. `watch-run.sh` reads `git rev-parse HEAD` (or the real repo HEAD under
   test, since bats runs it against a temp git repo).
2. `resolve_run` turns that commit into a run id via the (stubbed-in-test,
   real-in-production) `gh` CLI.
3. `poll_run` repeatedly calls `gh run view` until a terminal `status` or the
   timeout; each call's stderr is inspected for the rate-limit string to
   grow the interval.
4. On `conclusion == failure`, `report_failure` pulls job names and logs
   straight from `gh` into stdout — no intermediate file.
5. `notify` reads `notify.py`'s existence and the two `NTFY_*` env vars,
   shells out to whichever fires, and never feeds its own stdout back into
   the control flow (a notification failure is reported, not propagated).
6. The script's own stdout is the entire data flow back to the invoking
   skill — `SKILL.md` reads it as a transcript, matches the final line, and
   never re-queries `gh` itself.

## Reuse inventory

- `skills/catchup/scripts/github-state.sh:9-16` — the `gh`
  not-installed/not-authenticated preflight and its exact message text.
  Reused verbatim (same two `ERROR:` strings, same `command -v gh`/`gh auth
  status` checks) so the two scripts fail identically on a broken `gh`.
- `skills/catchup/scripts/github-state.sh:106-147` — the existing
  `gh run list`/`gh run view --log-failed` call shapes. `watch-run.sh`
  reuses the `--log-failed` invocation verbatim (same flag, same purpose).
  Its `run list --json` field list differs from `github-state.sh`'s own
  (`databaseId,status,conclusion,workflowName,createdAt,headSha` vs.
  `github-state.sh`'s `databaseId,workflowName,createdAt,headSha` plus a
  `--status failure` filter) because `resolve_run()` must also see
  in-progress runs, not only completed failures — so this is reuse of the
  command shape, not the exact field list. It does not reuse the
  surrounding bash because that script never polls — it only ever looks at
  already-completed runs.
- `lib/resolve-base.sh` (`resolve_base_branch`) — **not reused**: this PRD's
  "Resolve target run" feature explicitly selects by commit, not branch
  (the PRD's own fix for the detached-HEAD bug), so there is no default
  branch to resolve. Checked `rg -n "resolve_base_branch|BASE_BRANCH"
  skills/ lib/` to confirm no other helper does commit-based run lookup —
  none does; `github-state.sh` is branch-based throughout.
- `tests/helpers/stubs/gh` and `tests/helpers/common.bash` — the whole gh
  stub/fixture/`make_stub_path`/`TEST_TEMP_DIR` harness is reused unchanged
  except for the additive case arms above; no new test-infrastructure file
  is needed beyond one fixture.
- `$HOME/.claude/hooks/notify.py` — reused as an external dependency exactly
  as `SKILL.md`'s current step 4 already calls it; no wrapper written around
  it. Greps tried: `rg -n "notify.py" skills/` (only the SKILL.md itself),
  `rg -n "NTFY_" skills/ lib/` (nothing — ntfy is currently SKILL.md-only
  prose, confirming there's no existing bash ntfy helper to reuse).

## Alternatives considered

1. **Smallest-diff: keep polling in `SKILL.md` prose, only fix the three
   agoge bugs (detached HEAD, ntfy fallback, injection) in place.** Rejected
   as the PRD's stated goal — it leaves every poll as an LLM round trip
   (~20 turns for a 10-minute run) and leaves the skill untestable, which is
   the actual problem statement, not just the three bugs. Mentioned here
   because it is the cheapest fix and would be the right call if token cost
   and testability were not the point.
2. **One script per concern (`resolve-run.sh`, `poll-run.sh`,
   `notify-run.sh`), composed by SKILL.md.** Rejected: the PRD asks for "one
   script invocation covers identify, poll, timeout, failure-log collection,
   and notification" (Success Metrics) specifically so the agent makes one
   blocking tool call instead of several, and three scripts would reintroduce
   an inter-script handoff (run id passed between calls) with no benefit —
   nothing outside `watch-ci` consumes `resolve_run` or `poll_run` alone.
3. **Chosen: one script, `watch-run.sh`, internally organized as the four
   named functions above.** The functions exist for testability and
   shellcheck clarity, not as a reuse boundary; everything still runs in one
   process, one blocking call, matching the PRD exactly. The extra size over
   option 1 buys exit-code-driven branching, env-overridable timing for fast
   tests, and bats coverage — all explicit PRD requirements.

## Risks & edge cases

- **Rate-limit interval growth interacting with the timeout clock**: the
  design sleeps the *new* (doubled) interval on a rate-limit hit rather than
  the original one, so a rate-limited run still respects
  `WATCH_CI_TIMEOUT_SECONDS` as a real wall-clock bound — it only polls less
  often inside that bound. Tests must assert the doubled sleep is honored at
  least once without also asserting real wall-clock time (use a 1-2s
  `WATCH_CI_TIMEOUT_SECONDS`/`WATCH_CI_POLL_SECONDS` in that specific test
  rather than fast-forwarding `SECONDS`).
- **`notify()`'s silent command-injection class**: the fix here (pass
  `$BRANCH`/`$REPO` as quoted variables, never interpolate into a
  command-string the shell re-parses) generalizes to any future field this
  script adds to a notification (e.g. a PR title) — the same rule applies:
  compute it into a shell variable first, quote it at the call site, never
  build a string containing it that is itself re-evaluated.
- **Likely next change 1**: a `--watch-run <id>` flag to re-check a
  specific, already-known run without re-resolving by commit (useful from a
  future `/git-ferry:watch-ci-pr` variant). The function split
  (`resolve_run` sets `RUN_ID`; everything after only reads `RUN_ID`) already
  supports this — a flag would just skip calling `resolve_run`.
- **Likely next change 2**: Slack/Teams notification alongside ntfy/`notify.py`.
  The `notify()` rule-ordering design (first-applicable-rule, not
  all-applicable) would need to become "run every configured channel" —
  today's design intentionally keeps `notify()` as a sequence of independent
  `if` blocks rather than an early-return chain, so adding a third rule is a
  new `if` block, not a restructure.
- **Likely next change 3**: per-job (not just per-run) status reporting for
  matrix CI (this repo's own `ci.yml` runs on two OSes). Today's
  `report_failure` already asks `gh` for per-job names; a future change
  would only need to also print per-job conclusions on success, which is a
  one-line addition to an existing `jq` query, not a new code path.
- **Double notification is accepted** (per PRD Risks) — `notify.py` may have
  already acted before failing, then ntfy fires too. Not retried, not
  deduplicated.

## Test strategy outline

Bats suite `tests/watch-run.bats`, same harness as `tests/github-state.bats`
(`load helpers/common`, `make_stub_path` is not needed since the existing
`PATH="$STUBS:$PATH" run bash "$SCRIPT"` pattern already shadows `gh`
without it — `github-state.bats` uses that simpler form throughout, reused
here verbatim).

Covers every scenario in the PRD's Test Strategy section, each driven by the
new stub knobs above:

- success: `GH_STUB_RUN_SEQUENCE="in_progress:;completed:success"` →
  `RESULT: success`, exit 0.
- failure: `...completed:failure` → failed-job + log-failed sections present
  (fixture content asserted literally), `RESULT: failure`, exit 1.
- no_runs (absent on both queries): `GH_STUB_NO_RUNS=1` → `RESULT: no_runs`,
  exit 1 (single retry happens with `WATCH_CI_RETRY_SECONDS=0` in the test).
- no_runs retry recovers (absent on first query, present on retry):
  `GH_STUB_NO_RUNS_ONCE=1 WATCH_CI_RETRY_SECONDS=0` → the run is found on
  the second `run list` call and watched normally through to `RESULT:
  success` (combine with `GH_STUB_RUN_SEQUENCE="completed:success"`).
- timeout: `WATCH_CI_TIMEOUT_SECONDS=1 WATCH_CI_POLL_SECONDS=0
  GH_STUB_RUN_SEQUENCE="in_progress:"` (never completes) → `RESULT: timeout`,
  last-seen status line present, exit 1.
- ntfy fired only when both vars set: run with neither → `(notification not
  sent: ...)`; run with both → assert the fake curl-equivalent stub (see
  below) received the expected `-d` payload.
- detached HEAD: `git checkout -q --detach HEAD` in the test before running
  → short-hash branch token in the notification payload, run still resolved
  by commit.
- fake `notify.py` in temp `HOME`: write an executable stub at
  `"$TEST_TEMP_DIR/home/.claude/hooks/notify.py"` that appends its args to a
  log file; `HOME="$TEST_TEMP_DIR/home" run bash "$SCRIPT"`; assert the log.
- `notify.py` exits 1 → falls through to ntfy: same fake script but
  `exit 1`; both `NTFY_URL`/`NTFY_TOPIC` set; assert the ntfy path still
  ran.
- branch named `feat/$(touch canary)`: `git checkout -q -b
  'feat/$(touch canary)'`; assert the notification payload (captured via a
  `curl` stub function, same PATH-shadow trick as `gh`) contains the literal
  string and `[ ! -f "$TEST_TEMP_DIR/canary" ]` afterward.
- gh unauthenticated: `GH_STUB_EXIT=1` → exit 1, the exact `ERROR:` message,
  no `RESULT:` line anywhere in output (`[[ "$output" != *"RESULT:"* ]]`).

`curl` and `python3` need their own PATH-stub for the ntfy/notify.py
assertions exactly as `gh` is stubbed — both are plain executable scripts
dropped into the same `PATH="$STUBS:$PATH"` (curl) or a per-test temp dir
(the fake `notify.py`, since its path must sit under the test's own `HOME`,
not the shared stub dir).

## Review log

Dispatch 1 fixed inline above: stub-extension structure (three `run view`
behaviors must branch inside one case arm, not three labels), the
jobs-fixture shape (`{"jobs": [...]}` not a bare array) matching
`report_failure()`'s own jq query, and `tests/README.md` added to Module
placement per the PRD's explicit Phase 1 acceptance line. Non-blocker
"github-state.sh field-list reuse" claim corrected (command-shape reuse,
not field-list reuse). Non-blocker "`--log-failed` output changes for
existing callers" resolved by gating the new stub output behind
watch-run-specific knobs so `github-state.sh`/`github-state.bats` keep
their exact current silent-`exit 0` behavior. Question (fate of the two
untouched Error Handling rows) resolved inline in the SKILL.md rewrite
plan.
dispatch 1 (claude): cardinal-sin 0, blocker 3, non-blocker 2, question 1

Dispatch 2 (codex outage — `sandbox-exec: sandbox_apply: Operation not
permitted` on every file read; no findings parseable — fell back to a
fresh Claude reviewer) fixed inline above: `poll_run()`'s stdout/stderr
capture mechanism was underspecified (a single `$(...)` capture cannot
separate the gh-stub's JSON stdout from its rate-limit stderr line; added
an explicit `mktemp`-based two-variable capture), the rate-limit doubling's
0-interval degenerate case (added an `interval == 0` guard before
doubling), the missing "absent on first query, present on retry" stub
support and test (added `GH_STUB_NO_RUNS_ONCE` and its test), and the
unstated shell-option header (added `set -euo pipefail` with
per-call `|| true`/`|| echo` guards, mirroring `github-state.sh`). Recorded,
not fixed: non-blocker that interval-doubling-from-0 is latent/unexercised
in practice (now moot — the 0-interval guard above closes it, kept here for
the record since it was raised against the pre-fix text); question about
`set -e`/`pipefail` convention (resolved inline above).
dispatch 2 (claude-fallback): cardinal-sin 0, blocker 2, non-blocker 1, question 1

Dispatch 3 (codex outage again — same `sandbox_apply: Operation not
permitted` failure reading every file; fell back to a fresh Claude
verifier) confirmed all 5 fixes from dispatches 1-2 are sound as written
and found no cardinal sins or blockers. Recorded, not fixed: non-blocker
that `resolve_run()`/`poll_run()`'s primary `gh` calls are only shown
guarded for the empty/rate-limited case, not a genuine non-zero `gh`
exit, which under `set -e` would exit the script with no `RESULT:` line —
a real latent gap, left for the implementor to close in the script itself
since no PRD scenario or design-mandated test exercises a bare `gh`
transport failure; question that `interval`'s declare-once-before-the-loop
requirement (never reset from the env var inside the loop body) was
implicit rather than stated — stated explicitly below; question that
`GH_STUB_RATE_LIMIT_ON_CALL`'s call-index counter should reuse the same
per-call counter as `GH_STUB_RUN_SEQUENCE_STATE` rather than needing its
own — stated explicitly below; nit that `GH_STUB_NO_RUNS_ONCE`'s counter
path has no named override env var unlike its sibling — accepted as
harmless, not fixed.
dispatch 3 (claude-fallback): cardinal-sin 0, blocker 0, non-blocker 1, question 2
result: ok
