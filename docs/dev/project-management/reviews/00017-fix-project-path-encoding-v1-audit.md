# Decision Audit Log: 00017-fix-project-path-encoding-v1

PRD: `00017-fix-project-path-encoding-v1.md`
Started: 2026-12-24T16:53:23Z
Completed: 2026-12-24T16:53:23Z
Autonomous: 4  |  Deferred: 1  |  Doubts: 0

### [autonomous] 2026-12-24T16:53:23Z

**Decision**: R1: encoding of non-ASCII paths depends on the locale (load-memories.sh:8)

**Choice**: discarded

**Rationale**: the PRD prescribes this expression and marks non-ASCII paths as unobserved

### [autonomous] 2026-12-24T16:53:23Z

**Decision**: R2, R5: shellcheck success criterion not met locally, SC2337 at dev/bin/lint-plugin:178 and :181

**Choice**: settled deferral

**Rationale**: pre-existing in a file outside this PRD; already in the batch deferred JSON

### [autonomous] 2026-12-24T16:53:23Z

**Decision**: R3: test decoy keeps the underscore only in the project basename (tests/load-memories.bats:55)

**Choice**: discarded

**Rationale**: single-voice; the fact.md assert still fails on the old encoding

### [autonomous] 2026-12-24T16:53:23Z

**Decision**: R4, R7, R8: bash 3.2 assert behavior, paths over about 200 characters, embedded newlines in paths

**Choice**: discarded

**Rationale**: single-voice; outside the PRD requirements

### [deferred] 2026-12-24T16:53:23Z

**Decision**: Outside this repo and PRD scope: `project_memory_dir` in buvis/agent-skills (skills/review-prd-backlog/scripts/check_links.py, line 36) has the same defect, since it encodes only `/` and `.`. Record it as a follow-up there.

**Choice**: deferred

**Rationale**: deferred by review-close
