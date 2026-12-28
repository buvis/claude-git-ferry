---
catchup: skip
design: skip
ledger: deferred/202512131200-deferred.json
ledger_key: 9e3ceefb34e9
source_prd: 00002-dynamic-default-branch-v1.md
severity: high
---

# Triage: R2: Both resolver fixtures reach the bare remote via `git -C`, which fails wi...

## Problem

Deferred finding with no PRD owner when this stub was minted: batch `202512131200`, ledger `deferred/202512131200-deferred.json`, type `cap-overflow`, cycle `2`, consensus `2/4`, op_id `7f3a9730c3fd-dd1`, raised against `00002-dynamic-default-branch-v1.md`.

Issue: R2: Both resolver fixtures reach the bare remote via `git -C`, which fails with exit 128 under safe.bareRepository=explicit (Carl reproduced tests 47 and 55 failing in such a shell), and they commit in a clone that does not inherit the fixture's local Git identity. Fix: seed the bare remote from the configured fixture repo and use `git --git-dir=`, then clone it.

## Solution

Attended triage. A human promotes this finding into a backlog PRD through normal PRD authoring and review, or closes it. Autopilot never drains `docs/dev/project-management/prds/hold/`, and this stub is never auto-promoted.

## Requirements

### Must have
- A triage decision for ledger key `9e3ceefb34e9`: a backlog PRD, or closed.

### Nice to have
- None until triage.

## Implementation

### Module: triage
- **Location**: `docs/dev/project-management/prds/hold/`
- **Responsibility**: hold ledger key `9e3ceefb34e9` from `00002-dynamic-default-branch-v1.md` until a human triages it
- **Exports**: none

### Dependencies
- triage: No dependencies (foundation)

## Tasks

### Phase 0: Foundation
- [x] triage: promote to backlog or close - Acceptance: this file is no longer under docs/dev/project-management/prds/hold/

Closed 2026-12-28: fixed in pull request 4 (branch bugfix/resolve-base-git-identity), plan step 4.

### Phase 1: Core
No implementation tasks until attended triage.

## Success Criteria

- This file is no longer under `docs/dev/project-management/prds/hold/`.
