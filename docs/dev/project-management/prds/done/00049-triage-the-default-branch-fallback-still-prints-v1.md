---
catchup: skip
design: skip
ledger: deferred/202512131200-deferred.json
ledger_key: feb7de618578
source_prd: 00024-harden-upstream-remote-step-v1.md
severity: 🟠
---

# Triage: The default-branch fallback still prints a token. When `REPO=` is empty (non-...

## Problem

Deferred finding with no PRD owner when this stub was minted: batch `202512131200`, ledger `deferred/202512131200-deferred.json`, type `deferred_decision`, cycle `1`, op_id `71a9d45291be-dd0`, raised against `00024-harden-upstream-remote-step-v1.md`.

Issue: The default-branch fallback still prints a token. When `REPO=` is empty (non-GitHub host) or `gh` fails, the skill runs `git remote show <remote>`, which prints `Fetch URL:` and `Push  URL:` with the userinfo part (reproduced with a fake token and `git remote show -n`). It is outside the PRD's remote-selection block and already recorded as deferred

## Solution

Attended triage. A human promotes this finding into a backlog PRD through normal PRD authoring and review, or closes it. Autopilot never drains `docs/dev/project-management/prds/hold/`, and this stub is never auto-promoted.

## Requirements

### Must have
- A triage decision for ledger key `feb7de618578`: a backlog PRD, or closed.

### Nice to have
- None until triage.

## Implementation

### Module: triage
- **Location**: `docs/dev/project-management/prds/hold/`
- **Responsibility**: hold ledger key `feb7de618578` from `00024-harden-upstream-remote-step-v1.md` until a human triages it
- **Exports**: none

### Dependencies
- triage: No dependencies (foundation)

## Tasks

### Phase 0: Foundation
- [x] triage: promote to backlog or close - Acceptance: this file is no longer under docs/dev/project-management/prds/hold/

Closed 2026-12-29: fixed in `f783ad5` to `9f0f99d`. No documented command of the skill prints a token now. Review: `reviews/00024-harden-upstream-remote-step-v1-review-3.md`.

### Phase 1: Core
No implementation tasks until attended triage.

## Success Criteria

- This file is no longer under `docs/dev/project-management/prds/hold/`.
