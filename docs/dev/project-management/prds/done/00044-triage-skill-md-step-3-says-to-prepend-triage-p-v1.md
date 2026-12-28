---
catchup: skip
design: skip
ledger: deferred/202512131200-deferred.json
ledger_key: 46294e624cfd
source_prd: 00008-search-dep-prs-v1.md
severity: high
---

# Triage: SKILL.md step 3 says to prepend "⚠ triage partial: <N> scopes unavailable" fo...

## Problem

Deferred finding with no PRD owner when this stub was minted: batch `202512131200`, ledger `deferred/202512131200-deferred.json`, type `cap-overflow`, cycle `2`, consensus `2/4`, op_id `0b31579c3336-dd0`, raised against `00008-search-dep-prs-v1.md`.

Issue: SKILL.md step 3 says to prepend "⚠ triage partial: <N> scopes unavailable" for a `(truncated: ...)` marker as well. A truncation-only sweep has Gap count 0, so the line would read "0 scopes unavailable", or the agent must invent N. Give the truncated case its own wording, for example "⚠ triage partial: <N> queries truncated at the limit". (cycle 2; skills/review-deps-prs/SKILL.md:36; classified by `autopilot cap-check` as a regression introduced by the cycle-1 rework commit 02af50e)

## Solution

Attended triage. A human promotes this finding into a backlog PRD through normal PRD authoring and review, or closes it. Autopilot never drains `docs/dev/project-management/prds/hold/`, and this stub is never auto-promoted.

## Requirements

### Must have
- A triage decision for ledger key `46294e624cfd`: a backlog PRD, or closed.

### Nice to have
- None until triage.

## Implementation

### Module: triage
- **Location**: `docs/dev/project-management/prds/hold/`
- **Responsibility**: hold ledger key `46294e624cfd` from `00008-search-dep-prs-v1.md` until a human triages it
- **Exports**: none

### Dependencies
- triage: No dependencies (foundation)

## Tasks

### Phase 0: Foundation
- [x] triage: promote to backlog or close - Acceptance: this file is no longer under docs/dev/project-management/prds/hold/

Closed 2026-12-28: still true. Taken by PRD 00053.

### Phase 1: Core
No implementation tasks until attended triage.

## Success Criteria

- This file is no longer under `docs/dev/project-management/prds/hold/`.
