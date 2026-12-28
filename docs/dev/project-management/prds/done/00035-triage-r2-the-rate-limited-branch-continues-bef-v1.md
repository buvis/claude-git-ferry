---
catchup: skip
design: skip
ledger: deferred/202512131200-deferred.json
ledger_key: 658a4d1a16f5
source_prd: 00005-watch-ci-poll-script-v1.md
severity: high
---

# Triage: R2: the rate-limited branch continues before parsing status, dropping a compl...

## Problem

Deferred finding with no PRD owner when this stub was minted: batch `202512131200`, ledger `deferred/202512131200-deferred.json`, type `cap-overflow`, cycle `2`, consensus `3/4`, op_id `d49be5d36f9c-dd1`, raised against `00005-watch-ci-poll-script-v1.md`.

Issue: R2: the rate-limited branch continues before parsing status, dropping a completed status in the same response; the non-rate-limit sleep is not capped to the remaining timeout budget, so the timeout can overshoot by up to one poll interval (skills/watch-ci/scripts/watch-run.sh:88).

## Solution

Attended triage. A human promotes this finding into a backlog PRD through normal PRD authoring and review, or closes it. Autopilot never drains `docs/dev/project-management/prds/hold/`, and this stub is never auto-promoted.

## Requirements

### Must have
- A triage decision for ledger key `658a4d1a16f5`: a backlog PRD, or closed.

### Nice to have
- None until triage.

## Implementation

### Module: triage
- **Location**: `docs/dev/project-management/prds/hold/`
- **Responsibility**: hold ledger key `658a4d1a16f5` from `00005-watch-ci-poll-script-v1.md` until a human triages it
- **Exports**: none

### Dependencies
- triage: No dependencies (foundation)

## Tasks

### Phase 0: Foundation
- [x] triage: promote to backlog or close - Acceptance: this file is no longer under docs/dev/project-management/prds/hold/

Closed 2026-12-28: still true. Taken by PRD 00051.

### Phase 1: Core
No implementation tasks until attended triage.

## Success Criteria

- This file is no longer under `docs/dev/project-management/prds/hold/`.
