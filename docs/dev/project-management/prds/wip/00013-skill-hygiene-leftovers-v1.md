---
default_model: sonnet
model_tier_rationale: transcription only - exact commands and text given; one additive bats case; prose edits checked by rg
---

# Skill hygiene leftovers: upstream lookup, memory path, PR checks, platform note

Source: the parts of `docs/dev/project-management/prds/hold/00001-harden-git-ferry-skills-v1.md`
that no other PRD owns (its R4, R5, R6, and two R1 leftovers), carved out in the 2026-12-10
backlog review decision walk. Its other requirements belong to PRD 00002 (default branch),
PRD 00005 (watch-ci polling) and PRD 00008 (dependency-PR failures).

## Overview

### Problem Statement
Five small defects remain in shipped skills:

- `skills/catchup-upstream/SKILL.md:31` tells the agent to run `git remote show <remote> | grep 'HEAD branch'`. A hook profile that blocks `grep` or pipes (aegis does) stops the step before it reads the upstream default branch.
- `skills/catchup/scripts/load-memories.sh:7` builds the memory directory from `$(pwd)` only, so a caller cannot load the memories of another project path.
- The failure path of `skills/watch-ci/SKILL.md` offers `superpowers:systematic-debugging`, a skill this plugin does not ship. PRD 00005 rewrites that file and keeps the offer. watch-ci also watches one Actions run only; a PR carries checks from other providers too, and no step shows them (`gh pr checks`).
- The skills' helper scripts are bash and CI tests them on macOS and Linux only (`.github/workflows/ci.yml`), but the README says nothing about platforms, so a Windows user finds out at runtime.
- `skills/sync-plan-issue/SKILL.md` keeps the issue body in the fixed path `/tmp/plan-issue-body.md`. Every session on the machine shares that path, so two sessions can overwrite each other's body and one of them posts the wrong text to an issue. Added 2026-12-13 from the security lane's report (`docs/dev/project-management/audit-results/agoge-2026-12-13.md`, finding 8, status unverified: found by reading, not by a run).

### Target Users
Plugin users who run catchup-upstream or watch-ci under a strict hook profile, callers of `load-memories.sh`, and Windows users deciding whether to install.

### Success Metrics
- `rg -n '\| *grep' skills` returns nothing.
- `rg -n 'superpowers' skills` returns nothing.
- `tests/lib/bats-core/bin/bats tests/load-memories.bats` green, including the new argument case.
- `rg -n 'Windows is not supported' README.md` returns one hit.
- `rg -n 'gh pr checks' skills/watch-ci/SKILL.md` returns at least one hit.
- `rg -n '/tmp/plan-issue-body' skills/sync-plan-issue/SKILL.md` returns nothing.

## Functional Decomposition

### Capability: Hook-safe skill instructions
Skill steps that run under a per-call shell with pipes and `grep` blocked.

#### Feature: Pipe-free upstream default branch
- **Description**: catchup-upstream reads the upstream default branch without a pipe.
- **Inputs**: The upstream `<owner>/<repo>` and `<remote>` from Step 1.
- **Outputs**: The branch name that Steps 2 to 6 use.
- **Behavior**: The "Determine the default branch" block becomes `gh repo view <owner>/<repo> --json defaultBranchRef -q .defaultBranchRef.name`. When that exits non-zero or prints nothing (gh missing or unauthenticated, upstream not on GitHub), the agent runs `git remote show <remote>` with no pipe and reads the branch from its `HEAD branch:` line. The sentence "Use whatever branch upstream considers default" stays.

#### Feature: Generic debugging offer
- **Description**: watch-ci's failure path offers debugging without naming a skill the plugin does not ship.
- **Inputs**: The failure summary.
- **Outputs**: The offer line `Offer to debug the failure from the collected logs.`
- **Behavior**: Replace the line or clause that names `superpowers:systematic-debugging` with that exact sentence.

#### Feature: Private temp file for the issue body
- **Description**: sync-plan-issue keeps the issue body in a temp file that only this run uses.
- **Inputs**: none.
- **Outputs**: Step 6 of `skills/sync-plan-issue/SKILL.md` with no fixed path under `/tmp`.
- **Behavior**: Step 6 starts with a new instruction: run `mktemp` (no arguments) and use the path it prints, written out in full, in every later command of the step. The four places that name `/tmp/plan-issue-body.md` (the `gh issue view ... >` redirect, the edit instruction, `gh issue edit --body-file`, `gh issue create --body-file`) name `<body-file>` instead, and the step says once that `<body-file>` is the path that `mktemp` printed. The sentence about shell variables not surviving between tool calls stays.

### Capability: PR-level check report
Show the checks of the branch's open PR, from every provider, once.

#### Feature: PR checks summary
- **Description**: After the run result, watch-ci lists the open PR's failing and pending checks.
- **Inputs**: The current branch; gh.
- **Outputs**: One line per check whose bucket is fail, cancel or pending (name, bucket, link); `PR checks: none failing or pending` when there are none; nothing when the branch has no open PR.
- **Behavior**: A new step after the result step. Run `gh pr view --json number,state -q 'select(.state == "OPEN") | .number'`; a non-zero exit or empty output means no open PR, so skip the step. Otherwise run `gh pr checks <number> --json name,bucket,link` once (no polling; polling is the watcher's job). Exit 0 or exit 8 (checks pending, per `gh pr checks --help`) is a result; any other non-zero exit prints `(unavailable: gh pr checks failed)`.

### Capability: Script and platform contract

#### Feature: load-memories.sh project-path argument
- **Description**: `load-memories.sh` reads the memories of the project path given as its first argument.
- **Inputs**: Optional first argument, a project path; default the working directory.
- **Outputs**: Unchanged output format.
- **Behavior**: `MEMORY_DIR` is built from `${1:-$(pwd)}` with the same `tr '/.' '-'` encoding. With no argument the output is byte-identical to today.

#### Feature: Windows non-support statement
- **Description**: The README states the supported platforms.
- **Inputs**: none.
- **Outputs**: A `## Platforms` section in `README.md`, directly before `## Why "git-ferry"`.
- **Behavior**: The section body is exactly: `macOS and Linux only. Windows is not supported: the skills' helper scripts are bash, and CI tests them on macOS and Linux.` No Windows support is added.

## Structural Decomposition

### Repository Structure

```
skills/
├── catchup-upstream/
│   └── SKILL.md              # Maps to: Pipe-free upstream default branch (EDIT)
├── watch-ci/
│   └── SKILL.md              # Maps to: Generic debugging offer, PR checks summary (EDIT)
├── sync-plan-issue/
│   └── SKILL.md              # Maps to: Private temp file for the issue body (EDIT)
└── catchup/
    └── scripts/
        └── load-memories.sh  # Maps to: load-memories.sh project-path argument (EDIT)
tests/
├── load-memories.bats        # Maps to: load-memories.sh project-path argument (EDIT: one new case)
└── README.md                 # Maps to: load-memories.sh project-path argument (EDIT: load-memories.sh table)
README.md                     # Maps to: Windows non-support statement (EDIT)
CHANGELOG.md                  # Fixed and Added entries (EDIT)
```

### Module: skills/catchup-upstream/SKILL.md
- **Maps to capability**: Hook-safe skill instructions
- **Responsibility**: Read the upstream default branch without a pipe.
- **Exports**: catchup-upstream workflow prose (Step 1)

### Module: skills/watch-ci/SKILL.md
- **Maps to capability**: Hook-safe skill instructions; PR-level check report
- **Responsibility**: The generic debugging offer and the one-shot PR checks step.
- **Exports**: watch-ci workflow prose

### Module: skills/sync-plan-issue/SKILL.md
- **Maps to capability**: Hook-safe skill instructions
- **Responsibility**: Keep the issue body in a temp file of its own.
- **Exports**: sync-plan-issue workflow prose (Step 6)

### Module: skills/catchup/scripts/load-memories.sh
- **Maps to capability**: Script and platform contract
- **Responsibility**: Print the memory files of one project path.
- **Exports**: `load-memories.sh [project-path]` - prints each memory file under a `--- name ---` header; no output when none exist

### Module: README.md
- **Maps to capability**: Script and platform contract
- **Responsibility**: State the supported platforms.
- **Exports**: the `## Platforms` section

## Dependency Graph

### Foundation Layer (Phase 0)
No dependencies - built first.

- **skills/catchup/scripts/load-memories.sh**: the argument and its bats case.
- **README.md**: the platform statement.

### Core Layer (Phase 1)
- **skills/catchup-upstream/SKILL.md**: no code dependency; prose only.
- **skills/sync-plan-issue/SKILL.md**: no code dependency; prose only.

### Integration Layer (Phase 2)
- **skills/watch-ci/SKILL.md**: Depends on PRD 00005, which rewrites the same file first (lower number, runs first). The premise checks below make each task skip when its target text is gone.

## Implementation Phases

### Phase 0: Foundation
**Goal**: The script and README changes, with their checks.

**Tasks**:
- [ ] Build `MEMORY_DIR` in `skills/catchup/scripts/load-memories.sh` from `${1:-$(pwd)}`; add the bats case `load-memories: reads the memory dir of the path given as the first argument` to `tests/load-memories.bats`; add the argument row to the load-memories.sh table in `tests/README.md` (no deps) - Acceptance: `tests/lib/bats-core/bin/bats tests/load-memories.bats` green; `shellcheck -S warning skills/catchup/scripts/load-memories.sh` exits 0.
- [ ] Add the `## Platforms` section with the exact text from the Feature to `README.md` (no deps) - Acceptance: `rg -n 'Windows is not supported' README.md` returns one hit; `rg -n '^## Platforms' README.md` returns one hit.

**Exit Criteria**: `tests/lib/bats-core/bin/bats tests/load-memories.bats` green.

### Phase 1: Core
**Goal**: catchup-upstream runs under a pipe-blocking hook profile.

**Tasks**:
- [ ] Premise: `rg -n '\| *grep' skills/catchup-upstream/SKILL.md` returns the `git remote show` line; if not, skip and report. Replace that block with the `gh repo view` command and the bare `git remote show` fallback from the Feature (no deps) - Acceptance: `rg -n '\| *grep' skills` returns nothing; `rg -n 'defaultBranchRef' skills/catchup-upstream/SKILL.md` returns one hit.
- [ ] Premise: `rg -n '/tmp/plan-issue-body' skills/sync-plan-issue/SKILL.md` returns hits; if not, skip and report. Rewrite Step 6 of `skills/sync-plan-issue/SKILL.md` as the Feature "Private temp file for the issue body" says (no deps) - Acceptance: `rg -n '/tmp/plan-issue-body' skills/sync-plan-issue/SKILL.md` returns nothing; `rg -n 'mktemp' skills/sync-plan-issue/SKILL.md` returns a hit; `rg -n -F -- '--body-file <body-file>' skills/sync-plan-issue/SKILL.md` returns two hits.

**Exit Criteria**: `rg -n '\| *grep' skills` returns nothing.

### Phase 2: Integration
**Goal**: watch-ci names no foreign skill and reports PR checks.

**Tasks**:
- [ ] Premise: `rg -n 'superpowers' skills/watch-ci/SKILL.md` returns a hit; if not, skip and report. Replace the debugging offer with `Offer to debug the failure from the collected logs.` (depends on: PRD 00005) - Acceptance: `rg -n 'superpowers' skills` returns nothing; `rg -n 'Offer to debug the failure from the collected logs' skills/watch-ci/SKILL.md` returns one hit.
- [ ] Add the PR checks summary step after the result step of `skills/watch-ci/SKILL.md`, with the two commands, the exit-code rule and the three outputs from the Feature (depends on: PRD 00005) - Acceptance: `rg -n 'gh pr view --json number,state' skills/watch-ci/SKILL.md` and `rg -n 'gh pr checks' skills/watch-ci/SKILL.md` each return a hit; `rg -n 'unavailable: gh pr checks failed' skills/watch-ci/SKILL.md` returns one hit.
- [ ] Add CHANGELOG entries under `## [Unreleased]`: `### Fixed` with a `**catchup-upstream**:` line (default branch read without a pipe), a `**watch-ci**:` line (generic debugging offer) and a `**sync-plan-issue**:` line (the issue body goes to a temp file of its own, not to a fixed path in `/tmp`); `### Added` with a `**watch-ci**:` line (PR checks summary) (depends on: Phase 1) - Acceptance: `rg -n '^- \*\*catchup-upstream\*\*:' CHANGELOG.md`, `rg -n '^- \*\*watch-ci\*\*:.*PR checks' CHANGELOG.md` and `rg -n '^- \*\*sync-plan-issue\*\*:' CHANGELOG.md` each return a hit inside the `[Unreleased]` section.

**Exit Criteria**: `rg -n 'superpowers' skills` returns nothing; `tests/lib/bats-core/bin/bats tests/` green.

## Test Strategy

### Critical Scenarios
- **Happy path**: `load-memories.sh <path>` with a memory dir for that path under a fake HOME → Expected: each memory file printed under its header.
- **Edge case**: no argument → Expected: output identical to today (the existing `tests/load-memories.bats` cases pass unchanged).
- **Edge case**: an argument path with no memory dir → Expected: no output, exit 0.
- **Prose checks**: catchup-upstream, watch-ci, sync-plan-issue and README have no script surface; the `rg` acceptance lines are the check, and the completion note says so.

## Risks

- **`gh repo view` needs gh and a GitHub upstream**: the bare `git remote show` fallback covers both; it needs network access to the remote, as the current command does.
- **Same file as PRD 00005**: both edit `skills/watch-ci/SKILL.md`; this PRD runs after 00005 and finds its targets by text, not line number. The premise checks stop a task whose target text is gone.
- **Exit code 8 read as failure**: `gh pr checks` exits 8 while checks are pending; the step treats 0 and 8 as results, so pending checks are listed, not reported as a gh failure.
