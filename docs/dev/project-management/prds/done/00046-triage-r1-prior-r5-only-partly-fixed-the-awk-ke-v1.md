---
catchup: skip
design: skip
ledger: deferred/202512131200-deferred.json
ledger_key: 70d613d19e8d
source_prd: 00010-related-context-relevance-v1.md
severity: high
---

# Triage: R1: Prior R5 only partly fixed - the awk keeps just the first body line after...

## Problem

Deferred finding with no PRD owner when this stub was minted: batch `202512131200`, ledger `deferred/202512131200-deferred.json`, type `cap-overflow`, cycle `2`, consensus `3/3`, op_id `cd4337bfe392-dd0`, raised against `00010-related-context-relevance-v1.md`.

Issue: R1: Prior R5 only partly fixed - the awk keeps just the first body line after a surviving row (keep_body = 0 after one print) and drops the rest, although the PRD says every non-row line is kept or dropped with its row. File: skills/catchup/scripts/related-context.sh:105

## Solution

Attended triage. A human promotes this finding into a backlog PRD through normal PRD authoring and review, or closes it. Autopilot never drains `docs/dev/project-management/prds/hold/`, and this stub is never auto-promoted.

## Requirements

### Must have
- A triage decision for ledger key `70d613d19e8d`: a backlog PRD, or closed.

### Nice to have
- None until triage.

## Implementation

### Module: triage
- **Location**: `docs/dev/project-management/prds/hold/`
- **Responsibility**: hold ledger key `70d613d19e8d` from `00010-related-context-relevance-v1.md` until a human triages it
- **Exports**: none

### Dependencies
- triage: No dependencies (foundation)

## Tasks

### Phase 0: Foundation
- [x] triage: promote to backlog or close - Acceptance: this file is no longer under docs/dev/project-management/prds/hold/

Closed 2026-12-24: fixed in 502f0ee, reviewed in `reviews/00010-related-context-relevance-v1-review-3.md`.

### Phase 1: Core
No implementation tasks until attended triage.

## Success Criteria

- This file is no longer under `docs/dev/project-management/prds/hold/`.
