# Decision Audit Log: 00022-require-bot-author-batch-merge-v1

PRD: `00022-require-bot-author-batch-merge-v1.md`
Started: 2026-12-24T22:11:01Z
Completed: 2026-12-24T22:11:01Z
Autonomous: 7  |  Deferred: 0  |  Doubts: 0

### [autonomous] 2026-12-24T22:11:01Z

**Decision**: R1: SKILL.md repeats the four bot logins and the bot-only rule

**Choice**: fix in the tail sweep

**Rationale**: two reviewers, mechanical wording fix

### [autonomous] 2026-12-24T22:11:01Z

**Decision**: R2: app/renovate[bot] and app/dependabot[bot] are missing from the negative login tests

**Choice**: discarded

**Rationale**: single-voice

### [autonomous] 2026-12-24T22:11:01Z

**Decision**: R3: five strengthened tests also pass against the old classifier

**Choice**: discarded, tests kept

**Rationale**: not hollow: all five fail on a copy mutated to break the behavior they pin

### [autonomous] 2026-12-24T22:11:01Z

**Decision**: R4: tests/README.md says set instead of non-empty for GH_STUB_MANUAL_PRS

**Choice**: discarded

**Rationale**: single-voice

### [autonomous] 2026-12-24T22:11:01Z

**Decision**: R5: confirm the red run of the classed tests

**Choice**: check run, passed

**Rationale**: 4 of 4 classed tests fail against the script from bb3feda

### [autonomous] 2026-12-24T22:11:01Z

**Decision**: R6: SC2337 in dev/bin/lint-plugin keeps the CI shellcheck command red

**Choice**: no new record

**Rationale**: pre-existing, already open in the batch deferred file

### [autonomous] 2026-12-24T22:11:01Z

**Decision**: Duplicated prose: line 24 lists the four bot logins again after line 21, and line 28 states "bot PRs only" twice in a row. Simpler: line 24 "The script marks each PR with `class`: `bot` when the author is one of those four logins, else `manual`.", and delete "The tiers hold `bot` PRs only." from line 28

**Choice**: auto-fixed

**Rationale**: fixed by review-close
