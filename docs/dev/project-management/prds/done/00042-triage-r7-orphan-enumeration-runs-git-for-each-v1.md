---
catchup: skip
design: skip
ledger: deferred/202512131200-deferred.json
ledger_key: bea015b7d1db
source_prd: 00007-prune-worktrees-v1.md
severity: high
---

# Triage: R7 orphan enumeration runs `git for-each-ref` in process substitution with it...

## Problem

Deferred finding with no PRD owner when this stub was minted: batch `202512131200`, ledger `deferred/202512131200-deferred.json`, type `cap-overflow`, cycle `2`, consensus `1/4`, op_id `3ef994d8f452-dd2`, raised against `00007-prune-worktrees-v1.md`.

Issue: R7 orphan enumeration runs `git for-each-ref` in process substitution with its exit status unchecked and the header already printed, so a failed enumeration prints a header-only table and exits 0, reading to the user as nothing to clean

## Solution

Attended triage. A human promotes this finding into a backlog PRD through normal PRD authoring and review, or closes it. Autopilot never drains `docs/dev/project-management/prds/hold/`, and this stub is never auto-promoted.

## Requirements

### Must have
- A triage decision for ledger key `bea015b7d1db`: a backlog PRD, or closed.

### Nice to have
- None until triage.

## Implementation

### Module: triage
- **Location**: `docs/dev/project-management/prds/hold/`
- **Responsibility**: hold ledger key `bea015b7d1db` from `00007-prune-worktrees-v1.md` until a human triages it
- **Exports**: none

### Dependencies
- triage: No dependencies (foundation)

## Tasks

### Phase 0: Foundation
- [x] triage: promote to backlog or close - Acceptance: this file is no longer under docs/dev/project-management/prds/hold/

Closed 2026-12-28: still true. Taken by PRD 00052.

### Phase 1: Core
No implementation tasks until attended triage.

## Success Criteria

- This file is no longer under `docs/dev/project-management/prds/hold/`.
