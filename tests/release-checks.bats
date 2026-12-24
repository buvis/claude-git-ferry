#!/usr/bin/env bats
# Characterizes the removed-skill gate of dev/bin/release-checks: a SKILL.md
# deleted since the last tag refuses the release (exit 1, message on stderr)
# unless the [Unreleased] section of CHANGELOG.md has a "### Removed" heading.
# The script reads the repo at its CWD, so each test runs the real script from
# a temp repo. That repo has no test suite, so a later gate always reports an
# "Error: " there. The pass-through tests use that to prove that the script
# went on past this gate and did not die silently inside it.

load helpers/common

bats_require_minimum_version 1.5.0

SCRIPT="$BATS_TEST_DIRNAME/../dev/bin/release-checks"

commit_all() {
  git add -A
  git commit -q -m "$1"
}

add_skill() {
  mkdir -p "skills/$1"
  printf -- '---\nname: %s\n---\nInstructions for skill %s.\n' "$1" "$1" >"skills/$1/SKILL.md"
}

# Commit skills a and b plus a CHANGELOG.md with an empty [Unreleased].
commit_two_skills() {
  add_skill a
  add_skill b
  printf '# Changelog\n\n## [Unreleased]\n' >CHANGELOG.md
  commit_all "add skills"
}

remove_skill() {
  git rm -q "skills/$1/SKILL.md"
  git commit -q -m "remove skill $1"
}

assert_passed_removal_gate() {
  [[ "$output" != *"skill removed since"* ]] || return 1
  [[ "$output" == *"Error: "* ]] || return 1
}

@test "release-checks: refuses a skill deletion with no Removed entry" {
  commit_two_skills
  git tag v1
  remove_skill a

  run --separate-stderr env -u TEST_TEMP_DIR "$SCRIPT"
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  [ "$stderr" = "Error: skill removed since v1 with no ### Removed entry in [Unreleased]: skills/a/SKILL.md" ]
}

@test "release-checks: allows a skill deletion recorded under Removed" {
  commit_two_skills
  git tag v1
  remove_skill a
  cat >CHANGELOG.md <<'EOF'
# Changelog

## [Unreleased]

### Added

- Something new.

### Removed

- **a**: skill removed.

## [0.1.0] - 2026-01-01

### Added

- Initial release.
EOF
  commit_all "record removal"

  run env -u TEST_TEMP_DIR "$SCRIPT"
  assert_passed_removal_gate
}

@test "release-checks: skips the removal check when no tag exists" {
  commit_two_skills
  remove_skill a

  run env -u TEST_TEMP_DIR "$SCRIPT"
  assert_passed_removal_gate
}

@test "release-checks: refuses when only an older released section has a Removed heading" {
  commit_two_skills
  git tag v1
  remove_skill a
  cat >CHANGELOG.md <<'EOF'
# Changelog

## [Unreleased]

### Fixed

- A bug.

## [0.1.0] - 2026-01-01

### Removed

- An older thing.
EOF
  commit_all "update changelog"

  run --separate-stderr env -u TEST_TEMP_DIR "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$stderr" == *"skill removed since v1"* ]]
}

@test "release-checks: refuses when Unreleased mentions Removed only outside a heading" {
  commit_two_skills
  git tag v1
  remove_skill a
  cat >CHANGELOG.md <<'EOF'
# Changelog

## [Unreleased]

### Changed

- Removed skill a, which belongs under a ### Removed heading.
EOF
  commit_all "update changelog"

  run --separate-stderr env -u TEST_TEMP_DIR "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$stderr" == *"skill removed since v1"* ]]
}

@test "release-checks: names every removed skill and no kept skill" {
  add_skill c
  commit_two_skills
  git tag v1
  remove_skill a
  remove_skill c

  run --separate-stderr env -u TEST_TEMP_DIR "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$stderr" == *"skill removed since v1"* ]]
  [[ "$stderr" == *"skills/a/SKILL.md"* ]]
  [[ "$stderr" == *"skills/c/SKILL.md"* ]]
  [[ "$stderr" != *"skills/b/SKILL.md"* ]]
}

@test "release-checks: refuses a renamed skill with no Removed entry" {
  commit_two_skills
  git tag v1
  git mv skills/a skills/z
  git commit -q -m "rename skill a to z"

  # Skill a no longer ships under its name, even though its content lives on.
  run --separate-stderr env -u TEST_TEMP_DIR "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$stderr" == *"skill removed since v1"* ]]
  [[ "$stderr" == *"skills/a/SKILL.md"* ]]
  [[ "$stderr" != *"skills/z/SKILL.md"* ]]
}

@test "release-checks: compares against the latest tag only" {
  add_skill c
  commit_two_skills
  git tag v1
  remove_skill a
  git tag v2

  # The deletion of a shipped in v2, so nothing is removed since the last tag.
  run env -u TEST_TEMP_DIR "$SCRIPT"
  assert_passed_removal_gate

  remove_skill c

  run --separate-stderr env -u TEST_TEMP_DIR "$SCRIPT"
  [ "$status" -eq 1 ]
  [ "$stderr" = "Error: skill removed since v2 with no ### Removed entry in [Unreleased]: skills/c/SKILL.md" ]
}

@test "release-checks: ignores an edited SKILL.md and deletions of other files" {
  mkdir -p docs/skills/x skills/a
  echo "Archived skill." >docs/skills/x/SKILL.md
  echo "Notes." >skills/a/notes.md
  commit_two_skills
  git tag v1
  git rm -q docs/skills/x/SKILL.md skills/a/notes.md
  echo "One more line." >>skills/b/SKILL.md
  commit_all "edit skill b, drop other files"

  run env -u TEST_TEMP_DIR "$SCRIPT"
  assert_passed_removal_gate
}
