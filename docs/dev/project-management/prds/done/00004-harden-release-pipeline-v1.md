# Release Preflight Gates and Release-Notes Extraction

Closed 2026-12-28: the code is on master; the work stopped at the review cap. PRD 00054 takes the open review findings.

## Overview

### Problem Statement
`dev/bin/release` is a 21-line shim that execs `../claude-plugins/scripts/release-plugin`; the shared script in the sibling repo bumps, stamps, commits, tags and pushes. This repo hooks into it through `dev/bin/release-checks`, which the shared script runs before the bump. Its test step runs pytest only if `test_*.py` files exist under `skills/` (`dev/bin/release-checks`, lines 10-15), and none do. The repo's actual suite is bats tests plus a shellcheck gate, and neither runs before a release. A release can ship broken scripts that CI would have caught. Separately, no tool prints one version's CHANGELOG section, which publishing GitHub Releases with notes needs: the GitHub Releases page is blank, so users get no release notes.

Scope note: the branch guard, the `gh release create` publish step and the backfill of past tags left this PRD on 2026-12-10. They belong to `scripts/release-plugin` in buvis/claude-plugins and are recorded there as one intake item (the "## Gaps" section of that repo's 2026-12-10 backlog review); the backfill is an attended one-off. This PRD ships the tested notes extractor that the publish step and the backfill can call. Both changes here are maintainer tooling, so no CHANGELOG entry.

### Target Users
The maintainer, who needs releases gated on the real test suite. Plugin users, once the claude-plugins publish step uses the extractor for Release notes.

### Success Metrics
- `dev/bin/release-checks` exits non-zero when `tests/lib/bats-core/bin/bats tests/` fails or `shellcheck -S warning` reports findings; the shared release script runs it before the bump, so nothing is committed, tagged, or pushed.
- `dev/bin/print-release-notes <version>` prints that version's CHANGELOG section; `tests/print-release-notes.bats` green.
- Notes extraction is covered by bats tests (>= 80% branch coverage, per project rule).

## Functional Decomposition

### Capability: Release gating on the real test suite
Block a release unless the same checks CI runs are green locally.

#### Feature: bats preflight
- **Description**: Run the bats suite as a step of `dev/bin/release-checks`.
- **Inputs**: `tests/` and the vendored `tests/lib/bats-core` runner.
- **Outputs**: Pass, or a non-zero exit with the bats failure output.
- **Behavior**: If `tests/` exists, run `tests/lib/bats-core/bin/bats tests/`; non-zero makes `dev/bin/release-checks` exit non-zero, which aborts the release before the bump. If the runner is missing (submodule not initialized), exit non-zero with the init command - never skip silently.

#### Feature: shellcheck preflight
- **Description**: Run the lint gate as a step of `dev/bin/release-checks`.
- **Inputs**: All `*.sh` under `skills/**/scripts/` and `dev/bin/`.
- **Outputs**: Pass, or a non-zero exit with shellcheck diagnostics.
- **Behavior**: `shellcheck -S warning` on the same file set CI lints; non-zero makes `dev/bin/release-checks` exit non-zero. If shellcheck is not installed, exit non-zero with an install hint - never skip silently.

### Capability: Release-notes extraction
Print one version's notes for the claude-plugins publish step and the attended backfill.

#### Feature: Extract version notes from CHANGELOG
- **Description**: Print the CHANGELOG section for one version.
- **Inputs**: `CHANGELOG.md`, a version string.
- **Outputs**: The section body between `## [X.Y.Z]` and the next `## [` heading, on stdout.
- **Behavior**: awk extraction (the same pattern `scripts/release-plugin` in claude-plugins uses for `[Unreleased]`); empty result is an error, not empty notes.

## Structural Decomposition

### Repository Structure

```
dev/bin/
├── release-checks         # Maps to: bats preflight, shellcheck preflight (EDIT)
└── print-release-notes    # Maps to: Extract version notes from CHANGELOG (NEW)
tests/
└── print-release-notes.bats   # Maps to: notes-extraction coverage
```

### Module: dev/bin/release-checks
- **Maps to capability**: Release gating on the real test suite
- **Responsibility**: The repo-specific checks the shared `release-plugin` runs before the bump: every skill ships a SKILL.md, the bats suite passes, shellcheck is clean.
- **Exports**:
  - `dev/bin/release-checks` - run with CWD = repo root; exit 0 only when every check passes

### Module: dev/bin/print-release-notes
- **Maps to capability**: Release-notes extraction
- **Responsibility**: Deterministic, testable CHANGELOG section extraction.
- **Exports**:
  - `dev/bin/print-release-notes <version>` - prints the section body, exits non-zero when the version heading is absent or the section is empty

## Dependency Graph

### Foundation Layer (Phase 0)
No dependencies - built first.

- **tests/print-release-notes.bats**: the extraction contract, pinned by failing tests.

### Core Layer (Phase 1)
- **dev/bin/print-release-notes**: Depends on [tests/print-release-notes.bats].

### Integration Layer (Phase 2)
- **dev/bin/release-checks (bats + shellcheck gates)**: Depends on [dev/bin/print-release-notes] (the new gate then also runs `tests/print-release-notes.bats`). The publish step and the backfill are not here; they moved to claude-plugins (see Scope note).

## Implementation Phases

### Phase 0: Foundation
**Goal**: The extraction contract, pinned by failing tests.

**Tasks**:
- [ ] Write failing bats tests for `print-release-notes`: existing version, missing version, empty section, version is the last section in the file (no deps) - Acceptance: tests fail before the script exists.

**Exit Criteria**: `tests/print-release-notes.bats` exists and fails for the right reasons.

### Phase 1: Core
**Goal**: Tested notes extraction.

**Tasks**:
- [ ] Write `dev/bin/print-release-notes` (depends on: Phase 0) - Acceptance: all extraction tests pass; shellcheck clean.

**Exit Criteria**: `tests/print-release-notes.bats` green; coverage table added to `tests/README.md`.

### Phase 2: Integration
**Goal**: Release checks that run the real gates.

**Tasks**:
- [ ] Replace the `test_*.py` step in `dev/bin/release-checks` with bats + shellcheck steps that exit non-zero loudly when the tool or suite is missing (depends on: Phase 1) - Acceptance: `dev/bin/release-checks` exits 0 on the repo; with one bats test changed to fail, it exits non-zero; with `shellcheck` absent from PATH, it exits non-zero with an install hint.

**Exit Criteria**: `shellcheck -S warning dev/bin/release-checks dev/bin/print-release-notes` clean; `tests/lib/bats-core/bin/bats tests/` green.

## Test Strategy

### Critical Scenarios
- **Happy path**: `print-release-notes 0.2.1` -> prints the 0.2.1 section, exit 0.
- **Edge case**: version is the newest (section ends at next heading) and the oldest (section ends at EOF) -> both extract correctly.
- **Error case**: unknown version or empty section -> non-zero exit with a clear message, never empty stdout with exit 0.
- **Error case**: bats suite red -> `dev/bin/release-checks` exits non-zero, so `release-plugin` stops before the bump.

## Risks

- **`dev/bin/release-checks` runs the whole suite**, so a bats test that calls it would recurse into itself: keep its new logic trivial (calling the gates) and verify it by running it; the logic worth testing lives in `print-release-notes`, which is fully bats-tested. State in the completion note which paths were verified by test vs by inspection (fail loud about the method).
