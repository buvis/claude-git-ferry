# Decision Audit Log: 00019-gate-release-on-removed-skill-v1

PRD: `00019-gate-release-on-removed-skill-v1.md`
Started: 2026-12-24T17:59:54Z
Completed: 2026-12-24T17:59:54Z
Autonomous: 2  |  Deferred: 2  |  Doubts: 0

### [autonomous] 2026-12-24T17:59:54Z

**Decision**: Should renaming a skill directory count as a deletion? git diff reports it as R, which the PRD awk filter on D misses

**Choice**: Yes: add --no-renames to the git diff in the gate, since the old skill disappears from the release

### [autonomous] 2026-12-24T17:59:54Z

**Decision**: The changelog parser ends `[Unreleased]` at any `## ` heading and accepts `[Unreleased]` prefixes, while the PRD contract and release-plugin end the section at `## [`. A non-bracketed `## ` line before `### Removed` would be refused. Match the exact opening heading and stop at the next `## [` as specified. Add regression tests for both boundaries.

**Choice**: auto-fixed

**Rationale**: fixed by review-close

### [deferred] 2026-12-24T17:59:54Z

**Decision**: PRD success criterion "the two shellcheck commands exit 0" is still unmet: SC2337 at dev/bin/lint-plugin:178 and :181 makes the CI command exit 1. This predates the diff and is already recorded in the deferred file; dev/bin/release-checks and tests/release-checks.bats are clean

**Choice**: deferred

**Rationale**: deferred by review-close

### [deferred] 2026-12-24T17:59:54Z

**Decision**: The gate passes any skill deletion when [Unreleased] already has an unrelated `### Removed` heading. CHANGELOG.md:43 has one now, so an accidental delete would ship in the next release. The code matches the spec text, so this is a PRD gap (requiring the removed skill's name under the heading would close it).

**Choice**: deferred

**Rationale**: deferred by review-close
