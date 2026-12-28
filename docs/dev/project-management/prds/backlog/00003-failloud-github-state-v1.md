---
default_model: opus
model_tier_rationale: about fifteen guarded calls move to explicit status checks under strict mode, and one failed section must not stop the survey
eligibility: ls docs/dev/project-management/prds/done/00057-fence-remaining-catchup-text-v1.md
---
# Fail-Loud GitHub State Reporting

Corrected on 2026-12-28 against the code of master: line numbers, phase names and marker texts, the missing files in the structure tree, and one task that PRD 00015 already did (the log guards). Run it after PRD 00057, which changes the same two files.

## Overview

### Problem Statement
`skills/catchup/scripts/github-state.sh` sets `set -e` but defeats it with guards such as `2>/dev/null || true`, `|| echo "(none)"` and `|| echo "?"`. A failed `gh` call and an empty result both read as "(none)", so catchup reports "no open issues" or "no CI failures" when the query died. A reader cannot tell absent from broken.

Two defects sit in the same calls. First, `skills/catchup/scripts/github-state.sh:62` asks for `--label "critical,urgent,P0,P1"`, and gh joins a comma list with AND (seen with `GH_DEBUG=api`, `docs/dev/project-management/audit-results/agoge-2026-12-11.md`, finding 12). Only an issue with all four labels matches, so the high-priority list stays empty. Second, `skills/catchup/scripts/github-state.sh:14` hides the output of `gh auth status` (same report, finding 15): a network failure prints `ERROR: gh not authenticated (run 'gh auth login')`.

### Target Users
Anyone who trusts the GitHub state of catchup. Acting on "CI is green" when the CI query failed is the damage that this prevents.

### Success Metrics
- Every gh or git call of the script that can fail prints a failure marker when it fails, never "(none)".
- The last line of the output is the number of gaps.
- The catchup report names each section that was unavailable.
- An issue with the label `bug` or `critical` alone is in the high-priority list.
- One failed section does not stop the survey.

## Functional Decomposition

### Capability: Trustworthy GitHub-state reporting
Tell "the query failed" from "nothing is there", without a stop of the survey.

#### Feature: Distinguish failure from emptiness
- **Description**: Each section prints a marker on an error and "(none)" only for a true empty result.
- **Inputs**: Exit status and output of each gh or git call.
- **Outputs**: `(none)` for empty. `(unavailable: SECTION query)` for an error. This is the form that `skills/review-deps-prs/scripts/list-dep-prs.sh` prints.
- **Behavior**: Read the exit status of each call in the current shell, not in a pipe or a subshell, so that the gap count is right. The section names are: issue count, high-priority issues, recent issues, pull requests, PR N, branches, releases, unreleased commits, failed runs on BRANCH, latest runs. The failure logs keep the text "(could not fetch logs)" and count as a gap too. A failed `git fetch` prints the marker for branches and still lists the refs that are there.

#### Feature: Correct high-priority label filter
- **Description**: Replace the two label queries by one query per label.
- **Inputs**: `GIT_FERRY_PRIORITY_LABELS`, a comma-separated list; the default is `bug,critical,urgent,P0,P1`.
- **Outputs**: Open issues that have at least one of the labels, each issue once.
- **Behavior**: One `gh issue list --state open --label LABEL --limit 10` call per label. Leave out an issue whose number an earlier call already printed; the numbers are in the header lines `### #N` of the output. A failed call for one label prints one marker and the other labels go on.

#### Feature: Gap summary
- **Description**: A last line with the number of gaps.
- **Inputs**: The gaps counted during the run.
- **Outputs**: `=== Gap count: N ===`, also for 0. This is the form that `skills/review-deps-prs/scripts/list-dep-prs.sh` prints.
- **Behavior**: Printed last, always, except when the script stops at its start checks.

### Capability: Skill consumption of gaps
Make catchup report the gaps.

#### Feature: Phase 4 surfaces partial state
- **Description**: The skill tells the agent to report partial GitHub state.
- **Inputs**: The output of the script.
- **Outputs**: One line in the report: "GitHub state partial: SECTIONS unavailable".
- **Behavior**: When the gap count is above 0, name each section that has a marker. Never say that something is empty or green when its section has a marker.

## Structural Decomposition

### Repository Structure

```
skills/catchup/scripts/github-state.sh   # Maps to: Trustworthy GitHub-state reporting
skills/catchup/SKILL.md                  # Maps to: Skill consumption of gaps
tests/github-state.bats                  # Maps to: failure and empty cases
tests/helpers/stubs/gh                   # Maps to: stub knobs
tests/README.md                          # Maps to: branch table
CHANGELOG.md                             # Maps to: release notes
```

### Module: skills/catchup/scripts/github-state.sh
- **Maps to capability**: Trustworthy GitHub-state reporting
- **Responsibility**: Survey the GitHub state and say what could not be read.
- **Exports**: the output contract above
- New symbols: `GIT_FERRY_PRIORITY_LABELS`

### Module: skills/catchup/SKILL.md
- **Maps to capability**: Skill consumption of gaps
- **Responsibility**: Report the gaps in Phase 4 and in the error table.
- **Exports**: none

### Module: tests/helpers/stubs/gh
- **Maps to capability**: Trustworthy GitHub-state reporting
- **Responsibility**: Fail one kind of call, and filter issues by label. `GH_STUB_FAIL_ON` holds a command such as "issue list" or "release list"; that command prints a network error on stderr and exits 1. When `gh issue list` has `--label`, the stub returns only the issues that have that label. `GH_STUB_AUTH_MSG`: when it is not empty, `gh auth status` prints that text on stderr and exits 1.
- **Exports**: the two knobs
- New symbols: `GH_STUB_FAIL_ON`, `GH_STUB_AUTH_MSG`

## Dependency Graph

### Foundation Layer (Phase 0)
- **tests/helpers/stubs/gh**: No dependencies. Built first, with the failing tests.

### Core Layer (Phase 1)
- **skills/catchup/scripts/github-state.sh**: Depends on [tests/helpers/stubs/gh].

### Integration Layer (Phase 2)
- **skills/catchup/SKILL.md**: Depends on [skills/catchup/scripts/github-state.sh].

## Implementation Phases

### Phase 0: Foundation
**Goal**: Failing tests.

**Tasks**:
- [ ] Add the two knobs and the label filter to the stub `tests/helpers/stubs/gh` (no deps) - Acceptance: `tests/lib/bats-core/bin/bats tests/github-state.bats` still passes.
- [ ] Add the cases of the Test Strategy to `tests/github-state.bats` (depends on: the stub) - Acceptance: each new case fails on the present script, for the reason that its name gives.

**Exit Criteria**: The new cases exist and fail.

### Phase 1: Core
**Goal**: An honest script.

**Tasks**:
- [ ] Replace the guards by a status check per call, print the markers and count the gaps, and print the gap count last (depends on: Phase 0) - Acceptance: the cases "a failed ... query" and "gap count" pass.
- [ ] Replace the two label queries by one query per label (depends on: Phase 0) - Acceptance: the case "an issue with one priority label" passes.
- [ ] Show gh's own message when the start check fails: capture the output of `gh auth status`; on failure print `ERROR: gh auth status failed:`, then that output, then `(run 'gh auth login' if this is an authentication error)`, and exit 1 as today. Change the existing case "github-state: unauthenticated gh exits 1 with auth error" to the new text (depends on: Phase 0) - Acceptance: with `GH_STUB_AUTH_MSG="proxyconnect tcp: connection refused"` the output holds that text and the exit code is 1.
- [ ] Change `set -e` to `set -euo pipefail` (depends on: the three tasks above) - Acceptance: `tests/lib/bats-core/bin/bats tests/github-state.bats` passes.

**Exit Criteria**: `tests/github-state.bats` passes and `shellcheck -S warning skills/catchup/scripts/github-state.sh` exits 0.

### Phase 2: Integration
**Goal**: catchup reports the gaps.

**Tasks**:
- [ ] Update Phase 4 and the error table of `skills/catchup/SKILL.md` (depends on: Phase 1) - Acceptance: `rg -n "GitHub state partial" skills/catchup/SKILL.md` returns a hit.
- [ ] Update the github-state table of `tests/README.md` and add a catchup bullet under `### Fixed` in `CHANGELOG.md` `[Unreleased]`: a failed GitHub query is reported as unavailable, not as empty, and an issue with one priority label is listed (depends on: Phase 1) - Acceptance: `rg -n "^- \*\*catchup\*\*: .*unavailable, not as empty" CHANGELOG.md` returns one hit.

**Exit Criteria**: `tests/lib/bats-core/bin/bats tests/` passes.

## Test Strategy

### Critical Scenarios
- **Happy path**: "github-state: a full survey ends with gap count 0".
- **Edge case**: "github-state: an empty issue list prints (none) and is no gap".
- **Edge case**: "github-state: an issue with one priority label is listed once under high priority".
- **Error case**: "github-state: a failed issue query prints a marker, is counted, and the later sections still run".
- **Error case**: "github-state: a failed run query never prints (none) for that branch".
- **Error case**: "github-state: a failed release query prints a marker, not No releases found".
- **Error case**: "github-state: a failed auth check shows the message of gh".

## Risks

- **Strict mode**: without the guards, one failed section can stop the script. Read each status explicitly and go on.
- **Noise**: keep each marker to one line; the count is the summary.
- **Labels differ per repo**: the default list covers common labels. A repo with other labels sets `GIT_FERRY_PRIORITY_LABELS`.
- **More calls**: five label calls replace two. A single search with several labels may do the same; it was reported but not verified, and one call per label is easier to read and to stub.
