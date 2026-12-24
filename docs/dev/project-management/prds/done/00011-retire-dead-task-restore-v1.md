# Retire catchup's task-restore phase, which is built on tools that no longer exist

Source: deferred finding of `~/.claude` PRD 00120's cycle-1 review
(`~/.claude/dev/local/autopilot/deferred/202608162223-deferred.json`, link-ok: file outside this repo, HIGH, raised by
Bob, 2026-08-16). Confirmed at git-ferry HEAD on 2026-08-17.

## Overview

### Problem Statement

`skills/catchup/SKILL.md:143` instructs the model to call `TaskCreate` with
`subject`/`description`/`activeForm`, then `TaskUpdate` with `addBlockedBy`, to restore the
previous session's tasks. **Neither tool exists.** CLAUDE_CODE_ENABLE_TODO_TOOLS was
removed from the user's `settings.json` when `~/.claude` PRD 00120 migrated autopilot task
tracking to statectl, and the task tools are not available on this model tier at all.

The two readers behind the phase are dead as well: no `tasks/` directory exists under any
`~/.claude/projects/*/` on this machine, so `list-task-sessions.sh` returns
`no_tasks_dir` and Phase 4 already skips silently on every run.

So the phase is dormant rather than broken today, which is the trap. The instruction is
live prose a model executes. The moment a session does find a `tasks/` directory - an older
transcript, a different tier, a machine where the flag is still set - catchup reaches Phase
4, follows line 143, and calls a tool that is not there. A skill whose documented path ends
in a nonexistent tool call is a defect whether or not it fires this week.

`rg 'TaskCreate|TaskUpdate|TaskList|TaskGet|TodoWrite'` over the whole repo returns exactly
one file and one line, so the blast radius is small and known.

Added 2026-12-13 from the agoge report
(`docs/dev/project-management/audit-results/agoge-2026-12-11.md`). New evidence: 7 of 115
project dirs hold a `sessions-index.json`, all last written 2026-04-17, and the Claude Code
2.1.341 binary has no `sessions-index` string, so nothing writes the index any more.
Deleting `list-task-sessions.sh` also closes two findings of that report, with no extra
task: finding 21 (the script starts 5 processes per session, 52 s at 5000 sessions) and
finding 27 (v0.2.1 removed its `--limit` and `--all` flags with no CHANGELOG entry; the
`### Removed` entry below records the script's end instead). Deleting both task readers
also closes finding 7 of the security lane's report
(`docs/dev/project-management/audit-results/agoge-2026-12-13.md`): `dump-tasks.sh` follows
`..` in a session id and prints `*.json` files outside the tasks directory. If this PRD is
dropped, that finding needs its own fix (reject ids that do not match `^[A-Za-z0-9-]+$`).

### Target Users

The operator running `/catchup` at the start of a session, and any other user of the
released git-ferry plugin (v0.3.0 is the installed version and carries the same line).

### Success Metrics

- `rg 'TaskCreate|TaskUpdate|TaskList|TaskGet|TodoWrite|list-task-sessions|dump-tasks' skills tests README.md`: **0 hits**.
- No shipped script reads a task store that no longer exists.
- `/catchup` report phase is unchanged for a session with no prior tasks - the common
  case today - so the retirement is invisible to normal use.

## Functional Decomposition

### Capability: Catchup stops promising a restore it cannot perform

Phase 4 is removed from `skills/catchup/SKILL.md`, together with the two helper scripts that
exist only to feed it and their tests. The report phase loses its `Restored N tasks from
session …` line.

**Recommended over the alternative, and why:** the alternative is to keep the readers and
degrade the phase to a report-only summary ("N unfinished tasks from the last session"),
which preserves some value. It is rejected because the store it reads no longer exists on
this platform, so the degraded phase would print nothing forever while still costing two
script invocations per catchup. Delete beats a feature that can only ever say "none".

Premise for every deletion below: `rg -n "list-task-sessions|dump-tasks" skills` hits only
Phase 4 of `skills/catchup/SKILL.md` and the two scripts; if not, skip and report.

#### Feature: Remove the restore phase from the skill
- **Description**: `skills/catchup/SKILL.md` no longer has a task-restore phase.
- **Inputs**: The `## Phase 4: Restore tasks` section and every later reference to Phase 5.
- **Outputs**: A skill with Phases 1 to 4, where Phase 4 is the report.
- **Behavior**: Delete the section from its `## Phase 4: Restore tasks` heading up to the
  `## Phase 5: Report` heading, rename that heading to `## Phase 4: Report`, and change every
  other "Phase 5" in the file (for example "what you flag in Phase 5" in Phase 1's Sources
  list) to "Phase 4". The frontmatter description names no task restore and stays as is.

#### Feature: Delete the task readers
- **Description**: The two scripts that read the dead task store are gone.
- **Inputs**: `skills/catchup/scripts/list-task-sessions.sh`, `skills/catchup/scripts/dump-tasks.sh`.
- **Outputs**: Neither file exists. `branch-diff.sh`, `github-state.sh`, `load-memories.sh`
  and `related-context.sh` stay untouched.
- **Behavior**: `git rm` both files.

#### Feature: Delete the readers' tests
- **Description**: No test, fixture or coverage note covers a deleted script.
- **Inputs**: `tests/list-task-sessions.bats`, `tests/dump-tasks.bats`, the three files of
  `tests/fixtures/task-index/`, the two script sections of `tests/README.md`, the header
  comment of `tests/load-memories.bats`.
- **Outputs**: The suite runs without them; `tests/README.md` lists only live scripts.
- **Behavior**: `git rm` the two suites and the fixture directory. In `tests/README.md`
  delete the `## skills/catchup/scripts/list-task-sessions.sh` and
  `## skills/catchup/scripts/dump-tasks.sh` sections, their two rows in the Summary table,
  and correct the script count in the sentence under that table. In
  `tests/load-memories.bats` reword lines 5-6 of the header comment so they no longer name
  `list-task-sessions.sh` (state only that the script encodes pwd with `tr '/.' '-'`).

#### Feature: Record the removal
- **Description**: The CHANGELOG tells plugin users that a documented capability is gone.
- **Inputs**: `CHANGELOG.md` `## [Unreleased]`.
- **Outputs**: One `### Removed` entry prefixed `**catchup**:`.
- **Behavior**: State that catchup no longer restores tasks from the previous session,
  because the task tools and store it relied on no longer exist.

## Structural Decomposition

### Repository Structure

```
skills/catchup/
├── SKILL.md                          # Maps to: Remove the restore phase from the skill (EDIT)
└── scripts/
    ├── list-task-sessions.sh         # Maps to: Delete the task readers (DELETE)
    └── dump-tasks.sh                 # Maps to: Delete the task readers (DELETE)
tests/
├── list-task-sessions.bats           # Maps to: Delete the readers' tests (DELETE)
├── dump-tasks.bats                   # Maps to: Delete the readers' tests (DELETE)
├── load-memories.bats                # Maps to: Delete the readers' tests (EDIT: header comment)
├── README.md                         # Maps to: Delete the readers' tests (EDIT: two sections, two Summary rows)
└── fixtures/
    └── task-index/                   # Maps to: Delete the readers' tests (DELETE)
        ├── sessions-index.json
        └── tasks/
            ├── sess-newer/
            │   └── task-1.json
            └── sess-older/
                └── task-1.json
CHANGELOG.md                          # Maps to: Record the removal (EDIT)
```

### Module: skills/catchup/SKILL.md
- **Maps to capability**: Catchup stops promising a restore it cannot perform
- **Responsibility**: The catchup workflow prose, without a restore phase.
- **Exports**: catchup workflow (Phases 1 to 4)

### Module: skills/catchup/scripts
- **Maps to capability**: Catchup stops promising a restore it cannot perform
- **Responsibility**: The remaining catchup helpers; the two task readers are removed.
- **Exports**: none removed beyond `list-task-sessions.sh` and `dump-tasks.sh`

### Module: tests
- **Maps to capability**: Catchup stops promising a restore it cannot perform
- **Responsibility**: The bats suite and its coverage notes, without the deleted scripts.
- **Exports**: bats cases; `tests/README.md` coverage tables

### Module: CHANGELOG.md
- **Maps to capability**: Catchup stops promising a restore it cannot perform
- **Responsibility**: The user-visible record of the removal.
- **Exports**: the `### Removed` entry

## Dependency Graph

### Foundation Layer (Phase 0)
No dependencies - built first.

- **skills/catchup/SKILL.md**: the phase that calls the scripts goes first, so no live
  instruction points at a deleted file.

### Core Layer (Phase 1)
- **skills/catchup/scripts, tests**: Depend on [skills/catchup/SKILL.md].

### Integration Layer (Phase 2)
- **CHANGELOG.md**: Depends on [skills/catchup/scripts, tests].

## Implementation Phases

### Phase 0: Foundation
**Goal**: The skill no longer instructs a restore.

**Tasks**:
- [ ] Run the premise `rg -n "list-task-sessions|dump-tasks" skills`; if it hits anything
  outside Phase 4 of `skills/catchup/SKILL.md` and the two scripts, skip this PRD and
  report. Otherwise delete the `## Phase 4: Restore tasks` section, rename
  `## Phase 5: Report` to `## Phase 4: Report`, and change every other "Phase 5" in the
  file to "Phase 4" (no deps) - Acceptance: `rg -n "TaskCreate|TaskUpdate|list-task-sessions|dump-tasks|Restored N tasks|Phase 5" skills/catchup/SKILL.md`
  returns nothing; `rg -n "^## Phase" skills/catchup/SKILL.md` shows Phases 1 to 4.

**Exit Criteria**: `rg -n "list-task-sessions|dump-tasks" skills` hits only the two scripts.

### Phase 1: Core
**Goal**: The dead readers and their tests are gone.

**Tasks**:
- [ ] Re-run `rg -n "list-task-sessions|dump-tasks" skills`; if it hits anything but the
  two scripts, skip and report. Otherwise `git rm skills/catchup/scripts/list-task-sessions.sh skills/catchup/scripts/dump-tasks.sh`
  (depends on: Phase 0) - Acceptance: `rg -n "list-task-sessions|dump-tasks" skills`
  returns nothing; `rg --files skills/catchup/scripts` lists neither script.
- [ ] Run `rg -l "list-task-sessions|dump-tasks|task-index" tests`; if it lists any file
  other than `tests/list-task-sessions.bats`, `tests/dump-tasks.bats`,
  `tests/load-memories.bats` and `tests/README.md`, skip and report. Otherwise
  `git rm -r tests/list-task-sessions.bats tests/dump-tasks.bats tests/fixtures/task-index`,
  delete the two script sections and their two Summary rows from `tests/README.md`, correct
  the script count under the Summary table, and reword the header comment of
  `tests/load-memories.bats` (depends on: Phase 0) - Acceptance:
  `rg -n "list-task-sessions|dump-tasks|task-index" tests` returns nothing;
  `tests/lib/bats-core/bin/bats tests/load-memories.bats` green.

**Exit Criteria**: no file under `skills/` or `tests/` names a deleted script.

### Phase 2: Integration
**Goal**: The removal is recorded for plugin users.

**Tasks**:
- [ ] Add a `### Removed` entry prefixed `**catchup**:` under `## [Unreleased]` in
  `CHANGELOG.md` (depends on: Phase 1) - Acceptance: `rg -n "^- \*\*catchup\*\*: .*restore" CHANGELOG.md`
  returns a hit inside the `[Unreleased]` section.

**Exit Criteria**: `rg -n "TaskCreate|TaskUpdate|TaskList|TaskGet|TodoWrite|list-task-sessions|dump-tasks" skills tests README.md`
returns nothing; `rg -n "^## Phase" skills/catchup/SKILL.md` shows Phases 1 to 4;
`tests/lib/bats-core/bin/bats tests/` green.

## Test Strategy

### Critical Scenarios
- **Happy path**: the sweep `rg -n "TaskCreate|TaskUpdate|TaskList|TaskGet|TodoWrite|list-task-sessions|dump-tasks" skills tests README.md` → Expected: no hits.
- **Edge case**: the skill's phase headings after the deletion → Expected: `## Phase 1` to `## Phase 4`, the last one the report, and no "Phase 5" left in the file.
- **Error case**: the premise `rg` hits a file outside Phase 4 and the two scripts (a new
  consumer appeared) → Expected: the task skips and reports; nothing is deleted.

## Risks

- **Someone wanted the restore.** It has been silently skipping on this machine already, so
  nothing observable is lost. If task tools return to the tier, the phase can come back
  against whatever the new store is - the deleted version would not have worked with it
  anyway.
- **Other PRDs edit the same SKILL.md first** (00002, 00003, 00010): line numbers move, so
  every step here finds its target by heading or by `rg`, never by line number.
