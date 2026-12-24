# Decision Audit Log: 00015-fix-github-state-output-v1

PRD: `00015-fix-github-state-output-v1.md`
Started: 2026-12-24T16:22:34Z
Completed: 2026-12-24T16:22:34Z
Autonomous: 4  |  Deferred: 0  |  Doubts: 0

### [autonomous] 2026-12-24T16:22:34Z

**Decision**: Current-branch block is untested for fixes 2 and 3: restoring the old jq field order and `read` order there, or the old `--log-failed` excerpt with `--repo` added, keeps the tests green (checked by reading, not by running). The PRD requires both blocks. Give the branch fixture a workflow name with spaces, then assert the whole `Run` line and a `--- job:` header under the branch failures

**Choice**: auto-fixed

**Rationale**: fixed by review-close

### [autonomous] 2026-12-24T16:22:34Z

**Decision**: CHANGELOG has six `**catchup**:` bullets under `### Fixed` for these fixes; the PRD must-have and the task 8 contract require one entry for all six

**Choice**: auto-fixed

**Rationale**: fixed by review-close

### [autonomous] 2026-12-24T16:22:34Z

**Decision**: New log-helper behaviors have no test: the 3-job cap (a PRD requirement), both `(could not fetch logs)` paths (including surviving `set -e`) and the last-100-lines fallback. This puts github-state.sh at 78%, below the README's 80% target. The stub knobs `GH_STUB_JOBS_FAIL` and `GH_STUB_LOG_FAILED_FAIL` already cover the two failure paths

**Choice**: auto-fixed

**Rationale**: fixed by review-close

### [autonomous] 2026-12-24T16:22:34Z

**Decision**: R4 to R18 of the cycle 1 review not swept

**Choice**: discarded

**Rationale**: R4 is a settled deferral (pre-existing SC2337), R10 duplicates R3, the rest are single-voice; each has a reason in the PRD review ledger
