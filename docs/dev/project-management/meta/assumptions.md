# Assumption Ledger

## PRD 00006-plugin-consistency-lint-v1

### Task 1 — Build lint-plugin fixture trees

- Treated the "Files you may read and modify" allowlist as the hard scope boundary, taking precedence over the richer prose spec when they disagreed; this correctly produced a blocker report for 2 of 15 trees on the first dispatch, resolved by a corrected retry dispatch.
- For cases where a check's files are entirely omitted (e.g. bad-frontmatter/ has no README.md, plugin.json, etc.), treated that as deliberate self-consistency-by-omission per the task's own "omit the rest if a case doesn't exercise that check" line, not an additional violation.
- Used placeholder script bodies (`echo "sample"`, `echo "orphan"`, a no-op `foo()`) and placeholder content — exact text was unspecified and not test-relevant.
- two-violations/README.md has a table with header+separator but zero skill rows (not just a missing `sample` row) — simplest way to have exactly one missing-row violation with no other skills to list, since the tree only has `sample`.
- readme-unrelated-table/{above,below}/README.md used the exact "## Commands" / "## What's inside" block content given verbatim in the retry spec, with no additional content.
