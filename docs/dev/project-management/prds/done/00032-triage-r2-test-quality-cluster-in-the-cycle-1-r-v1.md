---
catchup: skip
design: skip
ledger: deferred/202512131200-deferred.json
ledger_key: dce1f6528ecd
source_prd: 00004-harden-release-pipeline-v1.md
severity: high
---

# Triage: R2: test-quality cluster in the cycle-1 rework's new bats cases - the real-CH...

## Problem

Deferred finding with no PRD owner when this stub was minted: batch `202512131200`, ledger `deferred/202512131200-deferred.json`, type `cap-overflow`, cycle `2`, consensus `2/4`, op_id `c2c89ef8952d-dd2`, raised against `00004-harden-release-pipeline-v1.md`.

Issue: R2: test-quality cluster in the cycle-1 rework's new bats cases - the real-CHANGELOG inventory test duplicates test 7's sed expression and never calls the extractor (:356, :395); both inventory tests use mapfile -t, which needs Bash 4 while macOS ships Bash 3.2, so the release gate goes red on the system shell; the dated-prefix regression test also passes against the pre-change extractor (:324); and the ENVIRON["HEADING"] hardening has no test.

## Solution

Attended triage. A human promotes this finding into a backlog PRD through normal PRD authoring and review, or closes it. Autopilot never drains `docs/dev/project-management/prds/hold/`, and this stub is never auto-promoted.

## Requirements

### Must have
- A triage decision for ledger key `dce1f6528ecd`: a backlog PRD, or closed.

### Nice to have
- None until triage.

## Implementation

### Module: triage
- **Location**: `docs/dev/project-management/prds/hold/`
- **Responsibility**: hold ledger key `dce1f6528ecd` from `00004-harden-release-pipeline-v1.md` until a human triages it
- **Exports**: none

### Dependencies
- triage: No dependencies (foundation)

## Tasks

### Phase 0: Foundation
- [x] triage: promote to backlog or close - Acceptance: this file is no longer under docs/dev/project-management/prds/hold/

Closed 2026-12-28: checked. The mapfile part is fixed in pull request 4, the other three parts are still true. Taken by PRD 00054.

### Phase 1: Core
No implementation tasks until attended triage.

## Success Criteria

- This file is no longer under `docs/dev/project-management/prds/hold/`.
