---
catchup: skip
design: skip
ledger: deferred/202512131200-deferred.json
ledger_key: 6e740027b41a
source_prd: 00002-dynamic-default-branch-v1.md
severity: high
---

# Triage: R3: The cycle-1 ref fix qualified only the existence checks; `git merge-base`...

## Problem

Deferred finding with no PRD owner when this stub was minted: batch `202512131200`, ledger `deferred/202512131200-deferred.json`, type `cap-overflow`, cycle `2`, consensus `1/4`, op_id `7f3a9730c3fd-dd2`, raised against `00002-dynamic-default-branch-v1.md`.

Issue: R3: The cycle-1 ref fix qualified only the existence checks; `git merge-base` and the base passed to the skill still receive the short name `origin/<base>`, which git resolves as refs/tags/origin/<base> before refs/remotes/origin/<base>, so a tag of that name wins. Fix: carry the qualified ref through lookup, git operations and the skill handoff, and qualify the resolver's own remote-ref fallbacks. Classified a regression introduced by this cycle's own rework (commit e1d4b3c).

## Solution

Attended triage. A human promotes this finding into a backlog PRD through normal PRD authoring and review, or closes it. Autopilot never drains `docs/dev/project-management/prds/hold/`, and this stub is never auto-promoted.

## Requirements

### Must have
- A triage decision for ledger key `6e740027b41a`: a backlog PRD, or closed.

### Nice to have
- None until triage.

## Implementation

### Module: triage
- **Location**: `docs/dev/project-management/prds/hold/`
- **Responsibility**: hold ledger key `6e740027b41a` from `00002-dynamic-default-branch-v1.md` until a human triages it
- **Exports**: none

### Dependencies
- triage: No dependencies (foundation)

## Tasks

### Phase 0: Foundation
- [x] triage: promote to backlog or close - Acceptance: this file is no longer under docs/dev/project-management/prds/hold/

Closed 2026-12-28: still true. Taken by PRD 00055.

### Phase 1: Core
No implementation tasks until attended triage.

## Success Criteria

- This file is no longer under `docs/dev/project-management/prds/hold/`.
