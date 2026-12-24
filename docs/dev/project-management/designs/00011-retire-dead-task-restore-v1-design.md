# Design: retire catchup's task-restore phase

## Architecture fit

Plugin = skills only. The change stays in the `catchup` skill (`SKILL.md` and `scripts/`), its bats suites under `tests/`, and `CHANGELOG.md`. No runtime logic is added.

## Module placement

No new files.

Edit: `skills/catchup/SKILL.md`, `tests/README.md`, `tests/load-memories.bats`, `CHANGELOG.md`.

Delete (`git rm`): `skills/catchup/scripts/list-task-sessions.sh`, `skills/catchup/scripts/dump-tasks.sh`, `tests/list-task-sessions.bats`, `tests/dump-tasks.bats`, `tests/fixtures/task-index/` (3 files).

## Interfaces & contracts

Premise, run before any deletion: `rg -n "list-task-sessions|dump-tasks" skills` hits only the `## Phase 4: Restore tasks` section of `skills/catchup/SKILL.md` and the two scripts. Otherwise skip and report.

`skills/catchup/SKILL.md`:
- Delete from the `## Phase 4: Restore tasks` heading up to, not including, `## Phase 5: Report`.
- Rename `## Phase 5: Report` to `## Phase 4: Report`.
- Change every other `Phase 5` to `Phase 4` (Phase 1 Sources list, the `**Recent default branch:**` paragraph, the Error handling table row for `ERROR: Cannot find ... branch`). Find them with `rg -n "Phase 5"`.
- Frontmatter and all other text stay as is.

The `SKILL.md` edit and the removal of both scripts are ONE commit: `dev/bin/lint-plugin` (a CI step) fails on a script that no `SKILL.md` references.

`tests/README.md`:
- Delete the sections `## skills/catchup/scripts/list-task-sessions.sh` and `## skills/catchup/scripts/dump-tasks.sh`, each with its trailing `---`.
- Delete the two Summary rows `| list-task-sessions.sh |` and `| dump-tasks.sh |`.
- Change `All ten scripts/files meet the 80% target.` to `All eight scripts/files meet the 80% target.`

`tests/load-memories.bats`, header comment lines after the `MEMORY_DIR = ...` line, replaced by:
`# (the script encodes pwd with `tr '/.' '-'`).`

`CHANGELOG.md`, new `### Removed` heading under `## [Unreleased]`, after the `### Fixed` block and before `## [0.5.2]`:
`- **catchup**: catchup no longer restores tasks from the previous session, because the task tools and task store it relied on no longer exist.`

Commit type: `fix(catchup)`, CHANGELOG entry staged in the same commit as the `SKILL.md` edit and script removal.

## Data flow

Removed path: `list-task-sessions.sh` -> session id -> `dump-tasks.sh` -> `TaskCreate`/`TaskUpdate`. Nothing else consumes either script's output. Catchup goes from Phase 3 (capsule) directly to Phase 4 (report).

## Reuse inventory

Deletion only; no new helper is needed. `dev/bin/lint-plugin` (run it from the repo root) already verifies that script references and `scripts/` contents agree. Sweep: `rg -n "list-task-sessions|dump-tasks|task-index|TaskCreate|TaskUpdate|TaskList|TaskGet|TodoWrite"` outside `docs/` hits only the files listed above plus historical `CHANGELOG.md` entries, which stay.

## Alternatives considered

1. **Delete the phase, readers, tests (chosen).** This is also the smallest complete diff.
2. Delete only the SKILL.md section and keep the scripts. Fails `lint-plugin` and leaves the `..` session-id read in `dump-tasks.sh`.
3. Report-only summary of unfinished tasks. The store is no longer written, so it would always say none.

## Risks & edge cases

- Likely next changes: other PRDs editing `catchup/SKILL.md` (find targets by heading, not line number); a future task-restore against a new store would be written from scratch. Nothing here boxes that in.
- `dev/bin/release-checks` and `.github/workflows/ci.yml` glob `skills/catchup/scripts/*.sh`; four scripts remain, so the glob still matches.
- The installed plugin keeps the old phase until the next release.

## Test strategy outline

No new behavior, so no new test. Checks after the change:
- `rg -n "TaskCreate|TaskUpdate|TaskList|TaskGet|TodoWrite|list-task-sessions|dump-tasks" skills tests README.md` returns nothing.
- `rg -n "Phase 5|Restored N tasks" skills/catchup/SKILL.md` returns nothing; `rg -n "^## Phase" skills/catchup/SKILL.md` shows Phases 1 to 4.
- `rg -n "task-index" tests` returns nothing.
- `dev/bin/lint-plugin` prints `LINT: ok`.
- `tests/lib/bats-core/bin/bats tests/` is green.

## Review log

- non-blocker: the one-commit rule does not say the bats suites and fixtures go in the same commit; `tests/dump-tasks.bats` fails if the scripts go first.
- non-blocker: the single-commit grouping replaces the PRD's per-phase split; plan it as one task.
- question: "no longer exist" in the CHANGELOG entry may be too absolute for a public plugin (the PRD asks for that reason).
- non-blocker: `meta/project-capsule.md` still names the deleted scripts; refresh at closeout.
dispatch 1 (claude): cardinal-sin 0, blocker 0, non-blocker 3, question 1
- non-blocker (dispatch 2): same commit should also remove the suites, fixtures and carry the `tests/` edits.
- non-blocker (dispatch 2): state that the single commit replaces the PRD's phase boundaries.
- non-blocker (dispatch 2): capsule lines on the deleted scripts need correction at closeout.
- question (dispatch 2): "no longer exist" wording scope.
dispatch 2: codex unavailable, Claude fallback
dispatch 2 (claude-fallback): cardinal-sin 0, blocker 0, non-blocker 3, question 1
