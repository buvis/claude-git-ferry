#!/usr/bin/env bats
# Characterizes dev/bin/print-release-notes <version> — extracts one
# version's CHANGELOG.md section body: exit 0 + body on stdout when found
# and non-empty, exit 1 + a one-line stderr message otherwise. Exact-string
# heading match (never a regex), bracket-delimited "## [X.Y.Z]" headings,
# leading/trailing blank-or-whitespace trimmed, embedded blanks preserved,
# newest section ends at EOF, every other section ends at the next heading.

load helpers/common

bats_require_minimum_version 1.5.0

SCRIPT="$BATS_TEST_DIRNAME/../dev/bin/print-release-notes"

# Build a fixture "repo root" containing dev/bin/<symlink to the real
# script path> plus a CHANGELOG.md this test fully controls. The script
# resolves CHANGELOG.md two directories above its OWN path (dev/bin/<script>
# -> repo root), so invoking the symlink makes that resolution land on this
# fixture's CHANGELOG.md, regardless of the test's current working directory.
make_fixture_repo() {
  local root="$TEST_TEMP_DIR/fixture-$RANDOM$RANDOM"
  mkdir -p "$root/dev/bin"
  ln -s "$SCRIPT" "$root/dev/bin/print-release-notes"
  echo "$root"
}

@test "print-release-notes: happy path prints the requested version's section body" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.2.1]
Fixed a bug.

## [0.1.0]
Initial release.
EOF

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.2.1"
  [ "$status" -eq 0 ]
  [ "$output" = "Fixed a bug." ]
}

@test "print-release-notes: unknown version exits non-zero with stderr message and empty stdout" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.1.0]
Initial release.
EOF

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "9.9.9"
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  [ "${#stderr_lines[@]}" -eq 1 ]
}

@test "print-release-notes: section empty via two adjacent headings exits non-zero" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.2.0]
## [0.1.0]
Initial release.
EOF

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.2.0"
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  [ "${#stderr_lines[@]}" -eq 1 ]
}

@test "print-release-notes: section empty via a single blank line exits non-zero" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.2.0]

## [0.1.0]
Initial release.
EOF

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.2.0"
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  [ "${#stderr_lines[@]}" -eq 1 ]
}

@test "print-release-notes: embedded blank line inside a section is preserved" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.3.0]
Line one.

Line two.

## [0.2.0]
Older.
EOF

  run --separate-stderr --keep-empty-lines env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.3.0"
  [ "$status" -eq 0 ]
  [ "$output" = $'Line one.\n\nLine two.\n' ]
}

@test "print-release-notes: newest version's section ends at the next heading" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.4.0]
Newest body.

## [0.3.0]
Older body.
EOF

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.4.0"
  [ "$status" -eq 0 ]
  [ "$output" = "Newest body." ]
}

@test "print-release-notes: oldest version's section ends at EOF" {
  # Reuses version 0.2.1 (also used by the happy-path test with body
  # "Fixed a bug.") with a different body here, so a per-version
  # hardcoded-output table cannot satisfy both tests at once.
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.4.0]
Newest body.

## [0.2.1]
Different oldest body.
EOF

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.2.1"
  [ "$status" -eq 0 ]
  [ "$output" = "Different oldest body." ]
}

@test "print-release-notes: version that is a strict prefix of another heading's version is not found" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.5.2]
Body for 0.5.2.

## [0.5.0]
Body for 0.5.0.
EOF

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.5"
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  [ "${#stderr_lines[@]}" -eq 1 ]
}

@test "print-release-notes: version containing a regex metacharacter matches exactly as a literal string" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [1.0.0+build.5]
Metadata body.

## [1.0.0]
Plain body.
EOF

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "1.0.0+build.5"
  [ "$status" -eq 0 ]
  [ "$output" = "Metadata body." ]

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "1.0.0"
  [ "$status" -eq 0 ]
  [ "$output" = "Plain body." ]
}

@test "print-release-notes: v-prefixed version is not found when only a bare heading exists" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.5.2]
Body text.
EOF

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "v0.5.2"
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  [ "${#stderr_lines[@]}" -eq 1 ]
}

@test "print-release-notes: missing CHANGELOG.md exits non-zero naming the missing file" {
  root="$(make_fixture_repo)"

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.1.0"
  missing_file_status="$status"
  missing_file_stderr="$stderr"
  [ "$missing_file_status" -eq 1 ]
  [ -z "$output" ]
  [ "${#stderr_lines[@]}" -eq 1 ]
  # Must name the exact missing path, not just happen to mention the
  # filename inside a generic "version not found" message.
  [[ "$missing_file_stderr" == *"$root/CHANGELOG.md"* ]]

  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.2.0]
Some body.
EOF
  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.1.0"
  not_found_stderr="$stderr"

  # The missing-file message must be distinguishable from the
  # version-not-found message for the same requested version.
  [ "$missing_file_stderr" != "$not_found_stderr" ]
}

@test "print-release-notes: invoked from a different CWD still finds the real CHANGELOG.md" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.2.1]
Fixed a bug.

## [0.1.0]
Initial release.
EOF

  elsewhere="$TEST_TEMP_DIR/elsewhere"
  mkdir -p "$elsewhere"
  cd "$elsewhere" || return 1

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.2.1"
  [ "$status" -eq 0 ]
  [ "$output" = "Fixed a bug." ]
}

@test "print-release-notes: section containing only spaces and tabs exits non-zero" {
  root="$(make_fixture_repo)"
  printf '## [0.2.0]\n   \t  \n## [0.1.0]\nInitial release.\n' >"$root/CHANGELOG.md"

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.2.0"
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  [ "${#stderr_lines[@]}" -eq 1 ]
}

@test "print-release-notes: near-match draft heading does not leak into the real section" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.5.2]-draft
Draft body text.

## [0.5.2]
Real body text.
EOF

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.5.2"
  [ "$status" -eq 0 ]
  [ "$output" = "Real body text." ]
}

@test "print-release-notes: called with no argument exits non-zero with empty stdout" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.1.0]
Initial release.
EOF

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes"
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  [ "${#stderr_lines[@]}" -eq 1 ]
}

@test "print-release-notes: called with two arguments exits non-zero with empty stdout" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.1.0]
Initial release.
EOF

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.1.0" "extra"
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  [ "${#stderr_lines[@]}" -eq 1 ]
}

@test "print-release-notes: section body with a lower-level subheading and indented line is preserved intact" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.6.0]
### Added
- Top-level item.
  - nested item

## [0.5.0]
Older.
EOF

  run --separate-stderr --keep-empty-lines env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.6.0"
  [ "$status" -eq 0 ]
  [ "$output" = $'### Added\n- Top-level item.\n  - nested item\n' ]
}

@test "print-release-notes: dated Keep a Changelog heading opens the section" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.5.2] - 2026-12-10
Fixed a bug.

## [0.5.1] - 2026-10-25
Older.
EOF

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.5.2"
  [ "$status" -eq 0 ]
  [ "$output" = "Fixed a bug." ]
}

@test "print-release-notes: dated oldest section ends at EOF" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.5.2] - 2026-12-10
Fixed a bug.

## [0.5.1] - 2026-10-25
Older.
EOF

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.5.1"
  [ "$status" -eq 0 ]
  [ "$output" = "Older." ]
}

@test "print-release-notes: dated heading does not match a shorter version prefix" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.5.0] - 2026-10-10
Body for 0.5.0.
EOF

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.5"
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  [ "${#stderr_lines[@]}" -eq 1 ]
}

@test "print-release-notes: a space-separated draft heading does not supply the body" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.5.2] - draft
Draft body.

## [0.5.2] - 2026-12-10
Real body.
EOF

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.5.2"
  [ "$status" -eq 0 ]
  [ "$output" = "Real body." ]
}

@test "print-release-notes: the real-CHANGELOG inventory parse matches exactly what the extractor opens" {
  fixture="$TEST_TEMP_DIR/inventory-$RANDOM$RANDOM.md"
  printf '## [Unreleased]\n\n## [0.5.2] - 2026-12-10\nFixed.\n\n## [0.5.1]-draft\nDraft.\n\n## [0.4.0]\t-\t2026-08-26\nOlder.\n' >"$fixture"

  versions=()
  while IFS= read -r v; do
    versions+=("$v")
  done < <(sed -n 's/^## \[\([0-9][^]]*\)\][[:space:]][[:space:]]*-[[:space:]][[:space:]]*[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9][[:space:]]*$/\1/p' "$fixture")

  [ "${#versions[@]}" -eq 2 ]
  [ "${versions[0]}" = "0.5.2" ]
  [ "${versions[1]}" = "0.4.0" ]
}

@test "print-release-notes: repeated identical heading does not merge two sections" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.2.0]
First body.

## [0.2.0]
Second body.
EOF

  run --separate-stderr env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.2.0"
  [ "$status" -eq 0 ]
  [ "$output" = "First body." ]
}

@test "print-release-notes: successful output ends with exactly one newline" {
  root="$(make_fixture_repo)"
  cat >"$root/CHANGELOG.md" <<'EOF'
## [0.2.1]
Fixed a bug.

## [0.1.0]
Initial release.
EOF

  out_file="$TEST_TEMP_DIR/stdout-$RANDOM$RANDOM"
  env -u TEST_TEMP_DIR "$root/dev/bin/print-release-notes" "0.2.1" >"$out_file"
  last_byte="$(tail -c 1 "$out_file" | od -An -c | tr -d ' ')"
  [ "$last_byte" = '\n' ]
}

@test "print-release-notes: every released version in the real CHANGELOG.md extracts" {
  versions=()
  while IFS= read -r v; do
    versions+=("$v")
  done < <(sed -n 's/^## \[\([0-9][^]]*\)\][[:space:]][[:space:]]*-[[:space:]][[:space:]]*[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9][[:space:]]*$/\1/p' "$BATS_TEST_DIRNAME/../CHANGELOG.md")

  [ "${#versions[@]}" -ge 3 ]

  found_newest=0
  for v in "${versions[@]}"; do
    if [ "$v" = "0.5.2" ]; then
      found_newest=1
    fi
    run --separate-stderr "$SCRIPT" "$v"
    [ "$status" -eq 0 ]
    [ -n "$output" ]
  done
  [ "$found_newest" -eq 1 ]
}
