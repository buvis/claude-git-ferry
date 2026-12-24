# Decision Audit Log: 00018-cap-branch-diff-size-v1

PRD: `00018-cap-branch-diff-size-v1.md`
Started: 2026-12-24T17:25:40Z
Completed: 2026-12-24T17:25:40Z
Autonomous: 3  |  Deferred: 1  |  Doubts: 0

### [autonomous] 2026-12-24T17:25:40Z

**Decision**: With a non-integer limit, the WARN prints inside the Full Diff section. Over the limit, that section then has two lines, although the PRD says the marker and nothing else. Move the validation up next to the fetch WARN, before "=== Branch Info ===", and drop the `tail -n 1` workaround at tests/branch-diff.bats:209

**Choice**: auto-fixed

**Rationale**: fixed by review-close

### [autonomous] 2026-12-24T17:25:40Z

**Decision**: Phase 2 does not say how to find the marker reliably. (a) It searches the entire output for `FULL_DIFF_OMITTED`, but a small branch can contain that text in its patch or commit history, including this change itself: require the marker to start the Full Diff section body. (b) It does not cover output that the Bash tool truncates or saves to a file. On very large branches, Changed Files and Diff Stats come before the marker (about 198 KB at 2000 files, per the PRD's figures), so the model may not see it: tell it to read the saved output to the end. Harness truncation behaviour was not measured

**Choice**: auto-fixed

**Rationale**: fixed by review-close

### [autonomous] 2026-12-24T17:25:40Z

**Decision**: Line 10 still says "On a clearly huge branch, fall back to a stat-only pass", but the new Phase 2 marker branch says to read the diffs and full files of the files that matter most. A model can follow line 10 and read no diffs. Delete that sentence and let Phase 2 own the huge-branch case

**Choice**: auto-fixed

**Rationale**: fixed by review-close

### [deferred] 2026-12-24T17:25:40Z

**Decision**: The guard counts changed lines, not bytes, so a few very long lines (minified or generated files) still print in full. This matches the PRD contract; record it as a follow-up, with no change required here

**Choice**: deferred

**Rationale**: deferred by review-close
