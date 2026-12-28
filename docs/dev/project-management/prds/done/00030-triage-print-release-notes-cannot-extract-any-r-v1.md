---
catchup: skip
design: skip
ledger: deferred/202512131200-deferred.json
ledger_key: 962d31d232ee
source_prd: 00004-harden-release-pipeline-v1.md
severity: critical
---

# Triage: print-release-notes cannot extract any real CHANGELOG section: it opens a sec...

## Problem

Deferred finding with no PRD owner when this stub was minted: batch `202512131200`, ledger `deferred/202512131200-deferred.json`, type `critical-audit`, cycle `1`, consensus `3/4`, op_id `c2c89ef8952d-dd0`, raised against `00004-harden-release-pipeline-v1.md`.

Issue: print-release-notes cannot extract any real CHANGELOG section: it opens a section only on exact full-line equality with "## [<version>]", while every released heading in this repo carries a date suffix (## [0.5.2] - 2026-12-10). Orchestrator-verified: dev/bin/print-release-notes 0.5.2 exits 1 with "no CHANGELOG section for version 0.5.2".

## Solution

Attended triage. A human promotes this finding into a backlog PRD through normal PRD authoring and review, or closes it. Autopilot never drains `docs/dev/project-management/prds/hold/`, and this stub is never auto-promoted.

## Requirements

### Must have
- A triage decision for ledger key `962d31d232ee`: a backlog PRD, or closed.

### Nice to have
- None until triage.

## Implementation

### Module: triage
- **Location**: `docs/dev/project-management/prds/hold/`
- **Responsibility**: hold ledger key `962d31d232ee` from `00004-harden-release-pipeline-v1.md` until a human triages it
- **Exports**: none

### Dependencies
- triage: No dependencies (foundation)

## Tasks

### Phase 0: Foundation
- [x] triage: promote to backlog or close - Acceptance: this file is no longer under docs/dev/project-management/prds/hold/

Closed 2026-12-28: fixed on master. `dev/bin/print-release-notes 0.5.2` prints the section.

### Phase 1: Core
No implementation tasks until attended triage.

## Success Criteria

- This file is no longer under `docs/dev/project-management/prds/hold/`.
