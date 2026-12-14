# Assumption Ledger

## PRD 00006-plugin-consistency-lint-v1

### Task 1 — Build lint-plugin fixture trees

- Treated the "Files you may read and modify" allowlist as the hard scope boundary, taking precedence over the richer prose spec when they disagreed; this correctly produced a blocker report for 2 of 15 trees on the first dispatch, resolved by a corrected retry dispatch.
- For cases where a check's files are entirely omitted (e.g. bad-frontmatter/ has no README.md, plugin.json, etc.), treated that as deliberate self-consistency-by-omission per the task's own "omit the rest if a case doesn't exercise that check" line, not an additional violation.
- Used placeholder script bodies (`echo "sample"`, `echo "orphan"`, a no-op `foo()`) and placeholder content — exact text was unspecified and not test-relevant.
- two-violations/README.md has a table with header+separator but zero skill rows (not just a missing `sample` row) — simplest way to have exactly one missing-row violation with no other skills to list, since the tree only has `sample`.
- readme-unrelated-table/{above,below}/README.md used the exact "## Commands" / "## What's inside" block content given verbatim in the retry spec, with no additional content.

### Task 2 — Write failing lint-plugin.bats tests

- Task 1's own assumption ledger entry says omitting README.md/.claude-plugin/CHANGELOG.md from a fixture tree was deliberate ("self-consistency-by-omission"). Per the design doc's version check (`jq -r '.version' <path>`, "a non-zero jq exit status IS a failure"), a missing plugin.json/marketplace.json makes jq fail, which the contract requires to be reported as a `version` violation — so the omission would have let a second, unintended violation class leak into every single-violation-class tree. Flagging this as a real disagreement between task 1's interpretation and the design doc contract, not asserting my own reading is certainly right.
- Resolved it for task 2 by adding the missing baseline `.claude-plugin/plugin.json` + `marketplace.json` + `CHANGELOG.md` (all version `1.0.0`, mutually consistent) to every tree that lacked them, plus a baseline `README.md` (skill table listing `sample`) to the trees whose violation isn't about the README, so each tree is left isolating exactly the single violation class its name promises, per task 1's own acceptance criterion.
- `bad-frontmatter/skills/sample/SKILL.md` has no script reference line, so adding the baseline files did not also need touching the SKILL.md itself.
- `two-violations/`, `readme-drift/`, `readme-malformed-row-hides-stale/`, `readme-unrelated-table/{above,below}/` already had their own README.md (the file under test), so only `.claude-plugin/` + `CHANGELOG.md` were added, never a second README.
- Assumed exact violation-message wording from the design doc's `## Interfaces & contracts` section is what `dev/bin/lint-plugin` (task 3) will actually emit verbatim (e.g. `script-ref: sample/SKILL.md references missing scripts/run.sh`), since the design doc gives those strings as the contract, not just an example.
- `version-skew`/`invalid-version-shape`/`invalid-newest-heading`/`malformed-json` have no `skills/` directory and no `README.md` at all (task 1's own build); assumed an absent `skills/` tree and an absent README each resolve to "nothing found" (zero skills, zero table rows) rather than a read-failure violation, since only `jq` failures are contractually failures, not `find`/`grep` on a missing path — so these four trees stay isolated to the `version` check.
