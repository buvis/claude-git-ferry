---
design: skip
default_model: sonnet
model_tier_rationale: one sed expression in one or two scripts and one named test each
---
# Project memories are silently not loaded when the project path contains an underscore

Source: agoge run 2026-12-11, finding 6 of 27 (MEDIUM, verified, lane heidi), `docs/dev/project-management/audit-results/agoge-2026-12-11.md`.

## Problem

Claude Code stores a project's data under `~/.claude/projects/<dir>`, where `<dir>` is the project path with every non-alphanumeric character turned into `-`. `skills/catchup/scripts/load-memories.sh` builds `<dir>` with `tr '/.' '-'`, which converts only `/` and `.`. For a path with `_` it builds the wrong directory, finds no memory directory and exits 0 with no output, so catchup silently skips that project's memories. `skills/catchup/scripts/list-task-sessions.sh` has the same encoder and returns `no_project_data`. Likelihood is moderate across a user's repos; nothing shows an error.

## Solution

Encode the path with `sed 's/[^a-zA-Z0-9]/-/g'` in `load-memories.sh`. The rule is observed for `_` on real disk. Spaces, `@`, `+` and non-ASCII follow the same rule by inference and were not observed. Apply the same change to `list-task-sessions.sh` only if that file still exists when this PRD runs (PRD 00011 may delete it).

## Requirements

### Must have
- With `HOME` set to a scratch directory and cwd `<scratch>/my_proj`, memory placed under `<HOME>/.claude/projects/<scratch with / . _ as ->-my-proj/memory/fact.md`, `load-memories.sh` prints `--- fact.md ---`.
- `rg -n "tr '/\.' '-'" skills tests` returns nothing.
- `CHANGELOG.md` `[Unreleased]` `### Fixed` has an entry prefixed `**catchup**:` saying project memories are found for paths that contain `_` or other non-alphanumeric characters.

### Nice to have
- None.

## Implementation

### Module: path encoding
- **Location**: `skills/catchup/scripts/load-memories.sh`, `skills/catchup/scripts/list-task-sessions.sh` (only if present), `tests/load-memories.bats`, `tests/list-task-sessions.bats` (only if present), `tests/README.md`, `CHANGELOG.md`
- **Responsibility**: match Claude Code's project directory naming.
- **Exports**: none
- New symbols: `load-memories: finds the memory dir for a project path containing an underscore`, `list-task-sessions: finds the project dir for a path containing an underscore` (only if the script exists)
- **Risk**: the real rule belongs to Claude Code and may change; both scripts break again if it does. Claude Code also records real paths (`/private/var/...`), so a logical `pwd` under `/var` might miss too. That was not confirmed, so do not change `pwd` here. If someone confirms it, switch to `pwd -P` in a separate PRD.

### Dependencies
- path encoding: No dependencies (foundation)

## Test Strategy

Evidence for the real-disk part is verified; the `load-memories.sh` run was mocked (synthetic HOME), so the test below stands in for it and the real check is the `list-task-sessions.sh` command run against a real HOME.

```
Real disk: Claude Code recorded cwd /private/var/folders/.../T/tmp_gufxhcn/live-run/project. Its project directory is -private-var-folders-...-T-tmp-gufxhcn-live-run-project, so `_` became `-`. A second case: same_session-0 became same-session-0.
Mocked run, synthetic HOME: cwd .../agoge-heidi.9nync2/my_proj, memory placed under ...-my-proj/memory/fact.md. load-memories printed nothing, exit 0. Control directory plain-proj printed `--- fact.md ---`.
Real HOME: bash list-task-sessions.sh /private/var/folders/m6/.../T/tmp_gufxhcn/live-run/project -> {"error": "no_project_data"} rc=1, although ~/.claude/projects/-private-var-...-tmp-gufxhcn-live-run-project exists with 2 .jsonl files and memory/.
```

## Tasks

### Phase 0: Fix
- [ ] Add `load-memories: finds the memory dir for a project path containing an underscore`; watch it fail - Acceptance: `tests/lib/bats-core/bin/bats tests/load-memories.bats -f "underscore"` fails on the unmodified script.
- [ ] Replace `tr '/.' '-'` with `sed 's/[^a-zA-Z0-9]/-/g'` in `load-memories.sh`, and in `list-task-sessions.sh` with its test only if the file exists. In `tests/load-memories.bats` make the same replacement in the `enc=` helper and in the header comment, which both repeat the old expression (PRD 00011 may have reworded the comment; change whatever names `tr '/.' '-'`) (depends on: previous task) - Acceptance: `tests/lib/bats-core/bin/bats tests/load-memories.bats -f "underscore"` passes; `rg -n "tr '/\.' '-'" skills tests` returns nothing.
- [ ] Add the `### Fixed` entry under `[Unreleased]` in `CHANGELOG.md` (depends on: previous task) - Acceptance: `rg -n "^- \*\*catchup\*\*: .*underscore|^- \*\*catchup\*\*: .*non-alphanumeric" CHANGELOG.md` returns a hit in `[Unreleased]`.

## Success Criteria

- The named tests pass; `tests/lib/bats-core/bin/bats tests/` passes; the two `shellcheck` commands of the "Lint shell scripts" step in `.github/workflows/ci.yml` exit 0.
