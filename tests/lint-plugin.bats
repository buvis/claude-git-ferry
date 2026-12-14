#!/usr/bin/env bats
# Characterizes dev/bin/lint-plugin — one @test per fixture case in
# tests/fixtures/lint-plugin/<case>/, asserting the violation lines and exit
# code the design doc's Interfaces & contracts section specifies.

load helpers/common

SCRIPT="$BATS_TEST_DIRNAME/../dev/bin/lint-plugin"
FIXTURES="$BATS_TEST_DIRNAME/fixtures/lint-plugin"

@test "lint-plugin: clean tree prints LINT: ok and exits 0" {
  run "$SCRIPT" "$FIXTURES/clean"
  [ "$status" -eq 0 ]
  [[ "$output" == *"LINT: ok"* ]]
}

@test "lint-plugin: bogus repo-root exits 2 with usage on stderr, never a false LINT: ok" {
  run "$SCRIPT" "$FIXTURES/does-not-exist"
  [ "$status" -eq 2 ]
  [[ "$output" == *"Usage: dev/bin/lint-plugin [repo-root]"* ]]
}

@test "lint-plugin: missing-script flags a referenced script that does not exist" {
  run "$SCRIPT" "$FIXTURES/missing-script"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: script-ref: sample/SKILL.md references missing scripts/run.sh"* ]]
  [[ "$output" == *"LINT: 1 violation"* ]]
}

@test "lint-plugin: nonexecutable-script flags a referenced script that is not executable" {
  run "$SCRIPT" "$FIXTURES/nonexecutable-script"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: script-ref: sample/scripts/run.sh referenced but not executable"* ]]
  [[ "$output" == *"LINT: 1 violation"* ]]
}

@test "lint-plugin: unreferenced-script flags a script no SKILL.md references" {
  run "$SCRIPT" "$FIXTURES/unreferenced-script"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: script-ref: skills/sample/scripts/orphan.sh is not referenced by sample/SKILL.md"* ]]
  [[ "$output" == *"LINT: 1 violation"* ]]
}

@test "lint-plugin: directory-as-script flags a referenced path that is a directory, and its contents separately" {
  run "$SCRIPT" "$FIXTURES/directory-as-script"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: script-ref: sample/SKILL.md references scripts/run.sh, which is a directory, not a script"* ]]
  [[ "$output" == *"VIOLATION: script-ref: skills/sample/scripts/run.sh/placeholder is not referenced by sample/SKILL.md"* ]]
  [[ "$output" == *"LINT: 2 violations"* ]]
}

@test "lint-plugin: bad-frontmatter flags a SKILL.md with no closing frontmatter block" {
  run "$SCRIPT" "$FIXTURES/bad-frontmatter"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: frontmatter: sample/SKILL.md missing --- frontmatter block"* ]]
  [[ "$output" == *"LINT: 1 violation"* ]]
}

@test "lint-plugin: bad-frontmatter-missing-name flags a SKILL.md with no name: key" {
  run "$SCRIPT" "$FIXTURES/bad-frontmatter-missing-name"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: frontmatter: sample/SKILL.md missing name:"* ]]
  [[ "$output" == *"LINT: 1 violation"* ]]
}

@test "lint-plugin: bad-frontmatter-missing-description flags a SKILL.md with no description: key" {
  run "$SCRIPT" "$FIXTURES/bad-frontmatter-missing-description"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: frontmatter: sample/SKILL.md missing description:"* ]]
  [[ "$output" == *"LINT: 1 violation"* ]]
}

@test "lint-plugin: bad-frontmatter-name-mismatch flags name: not equal to the directory" {
  run "$SCRIPT" "$FIXTURES/bad-frontmatter-name-mismatch"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: frontmatter: sample/SKILL.md name 'wrong-name' != directory 'sample'"* ]]
  [[ "$output" == *"LINT: 1 violation"* ]]
}

@test "lint-plugin: version-skew flags plugin.json/CHANGELOG.md disagreement" {
  run "$SCRIPT" "$FIXTURES/version-skew"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: version: plugin.json (1.0.0) != CHANGELOG.md (1.0.1)"* ]]
  [[ "$output" == *"LINT: 1 violation"* ]]
}

@test "lint-plugin: version-skew-marketplace flags plugin.json/marketplace.json disagreement" {
  run "$SCRIPT" "$FIXTURES/version-skew-marketplace"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: version: plugin.json (1.0.0) != marketplace.json (1.0.1)"* ]]
  [[ "$output" == *"LINT: 1 violation"* ]]
}

@test "lint-plugin: version-missing-marketplace flags a missing marketplace.json instead of silently passing" {
  run "$SCRIPT" "$FIXTURES/version-missing-marketplace"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: version: .claude-plugin/marketplace.json is missing"* ]]
  [[ "$output" == *"LINT: 1 violation"* ]]
}

@test "lint-plugin: version-missing-changelog flags a missing CHANGELOG.md instead of silently passing" {
  run "$SCRIPT" "$FIXTURES/version-missing-changelog"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: version: CHANGELOG.md is missing"* ]]
  [[ "$output" == *"LINT: 1 violation"* ]]
}

@test "lint-plugin: version-no-released-heading flags a CHANGELOG.md with no released heading" {
  run "$SCRIPT" "$FIXTURES/version-no-released-heading"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: version: CHANGELOG.md has no released heading"* ]]
  [[ "$output" == *"LINT: 1 violation"* ]]
}

@test "lint-plugin: readme-missing flags a missing README.md instead of silently passing" {
  run "$SCRIPT" "$FIXTURES/readme-missing"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: readme-table: README.md is missing"* ]]
  [[ "$output" == *"LINT: 1 violation"* ]]
}

@test "lint-plugin: invalid-version-shape flags all three non-semver sources" {
  run "$SCRIPT" "$FIXTURES/invalid-version-shape"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: version: plugin.json is not a valid X.Y.Z version (got '1')"* ]]
  [[ "$output" == *"VIOLATION: version: marketplace.json is not a valid X.Y.Z version (got '1')"* ]]
  [[ "$output" == *"VIOLATION: version: CHANGELOG.md is not a valid X.Y.Z version (got '1')"* ]]
  [[ "$output" == *"LINT: 3 violations"* ]]
}

@test "lint-plugin: invalid-newest-heading flags the malformed newest heading, not the older valid one" {
  run "$SCRIPT" "$FIXTURES/invalid-newest-heading"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: version: CHANGELOG.md is not a valid X.Y.Z version (got '1')"* ]]
  [[ "$output" != *"1.2.3"* ]]
  [[ "$output" == *"LINT: 1 violation"* ]]
}

@test "lint-plugin: malformed-json flags an unparseable plugin.json" {
  run "$SCRIPT" "$FIXTURES/malformed-json"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: version: failed to read"* ]]
  [[ "$output" == *"plugin.json"* ]]
  [[ "$output" == *"jq exit"* ]]
}

@test "lint-plugin: readme-drift flags both a missing skill and a stale row" {
  run "$SCRIPT" "$FIXTURES/readme-drift"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: readme-table: skills/sample/ missing from README table"* ]]
  [[ "$output" == *"VIOLATION: readme-table: README table row 'ghost' names a nonexistent skill"* ]]
  [[ "$output" == *"LINT: 2 violations"* ]]
}

@test "lint-plugin: readme-unrelated-table/above ignores an unrelated table above the skill table" {
  run "$SCRIPT" "$FIXTURES/readme-unrelated-table/above"
  [ "$status" -eq 0 ]
  [[ "$output" == *"LINT: ok"* ]]
}

@test "lint-plugin: readme-unrelated-table/below ignores an unrelated table below the skill table" {
  run "$SCRIPT" "$FIXTURES/readme-unrelated-table/below"
  [ "$status" -eq 0 ]
  [[ "$output" == *"LINT: ok"* ]]
}

@test "lint-plugin: readme-malformed-row-hides-stale keeps scanning past a malformed row to find the stale one" {
  run "$SCRIPT" "$FIXTURES/readme-malformed-row-hides-stale"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: readme-table: malformed row in skill table: | not-backticked | triggers |"* ]]
  [[ "$output" == *"VIOLATION: readme-table: README table row 'ghost' names a nonexistent skill"* ]]
  [[ "$output" == *"LINT: 2 violations"* ]]
}

@test "lint-plugin: two-violations reports the aggregate count across two check classes" {
  run "$SCRIPT" "$FIXTURES/two-violations"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: script-ref:"* ]]
  [[ "$output" == *"VIOLATION: readme-table:"* ]]
  [[ "$output" == *"LINT: 2 violations"* ]]
}

@test "lint-plugin: nested-script-ref resolves a nested scripts/lib/foo.sh reference with no false directory violation" {
  run "$SCRIPT" "$FIXTURES/nested-script-ref"
  [ "$status" -eq 0 ]
  [[ "$output" == *"LINT: ok"* ]]
}

@test "lint-plugin: sourced-lib-exempt does not flag a helper sourced via the anchored BASH_SOURCE idiom" {
  run "$SCRIPT" "$FIXTURES/sourced-lib-exempt"
  [ "$status" -eq 0 ]
  [[ "$output" == *"LINT: ok"* ]]
  [[ "$output" != *"scripts/lib/foo.sh is not referenced"* ]]
}

@test "lint-plugin: sourced-lib-exempt-same-skill-basename flags an unsourced same-basename file (path-exactness)" {
  run "$SCRIPT" "$FIXTURES/sourced-lib-exempt-same-skill-basename"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: script-ref: skills/sample/scripts/lib/foo.sh is not referenced by sample/SKILL.md"* ]]
  [[ "$output" == *"LINT: 1 violation"* ]]
}

@test "lint-plugin: sourced-lib-exempt-other-skill-basename flags an unrelated skill's own unsourced lib file (same-skill scoping)" {
  run "$SCRIPT" "$FIXTURES/sourced-lib-exempt-other-skill-basename"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: script-ref: skills/other/scripts/lib/foo.sh is not referenced by other/SKILL.md"* ]]
  [[ "$output" != *"skills/sample/scripts/lib/foo.sh is not referenced"* ]]
  [[ "$output" == *"LINT: 1 violation"* ]]
}

@test "lint-plugin: sourced-lib-exempt-nonanchored flags a helper sourced via a non-anchored source line" {
  run "$SCRIPT" "$FIXTURES/sourced-lib-exempt-nonanchored"
  [ "$status" -eq 1 ]
  [[ "$output" == *"VIOLATION: script-ref: skills/sample/scripts/lib/foo.sh is not referenced by sample/SKILL.md"* ]]
  [[ "$output" == *"LINT: 1 violation"* ]]
}
