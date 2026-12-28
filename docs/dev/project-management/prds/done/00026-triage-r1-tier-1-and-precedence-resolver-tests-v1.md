---
catchup: skip
design: skip
ledger: deferred/202512131200-deferred.json
ledger_key: 7ca7c7e2945a
source_prd: 00002-dynamic-default-branch-v1.md
severity: high
---

# Triage: R1: Tier-1 and precedence resolver tests are still tautological after the cyc...

## Problem

Deferred finding with no PRD owner when this stub was minted: batch `202512131200`, ledger `deferred/202512131200-deferred.json`, type `cap-overflow`, cycle `2`, consensus `2/4`, op_id `7f3a9730c3fd-dd0`, raised against `00002-dynamic-default-branch-v1.md`.

Issue: R1: Tier-1 and precedence resolver tests are still tautological after the cycle-1 rework. tests/resolve-base.bats sets origin/HEAD to main while origin/main also exists, so tier 3 returns main too; Alice mutated lib/resolve-base.sh so tier 1 can never match and all 9 resolver tests still passed. Fix: point origin/HEAD at a branch tiers 2-5 cannot produce (e.g. trunk) and assert that value.

## Solution

Attended triage. A human promotes this finding into a backlog PRD through normal PRD authoring and review, or closes it. Autopilot never drains `docs/dev/project-management/prds/hold/`, and this stub is never auto-promoted.

## Requirements

### Must have
- A triage decision for ledger key `7ca7c7e2945a`: a backlog PRD, or closed.

### Nice to have
- None until triage.

## Implementation

### Module: triage
- **Location**: `docs/dev/project-management/prds/hold/`
- **Responsibility**: hold ledger key `7ca7c7e2945a` from `00002-dynamic-default-branch-v1.md` until a human triages it
- **Exports**: none

### Dependencies
- triage: No dependencies (foundation)

## Tasks

### Phase 0: Foundation
- [x] triage: promote to backlog or close - Acceptance: this file is no longer under docs/dev/project-management/prds/hold/

Closed 2026-12-28: checked and still true (with tier 1 switched off all nine tests pass). Taken by PRD 00055.

### Phase 1: Core
No implementation tasks until attended triage.

## Success Criteria

- This file is no longer under `docs/dev/project-management/prds/hold/`.
