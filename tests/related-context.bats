#!/usr/bin/env bats
# Drives skills/catchup/scripts/related-context.sh — topic construction only
# (no engram calls, no filtering/widen in this task).

load helpers/common

SCRIPT="$BATS_TEST_DIRNAME/../skills/catchup/scripts/related-context.sh"
WIP_DIR="docs/dev/project-management/prds/wip"
FIXTURES="$BATS_TEST_DIRNAME/fixtures/related-context"
NO_TOPIC_LINE="Related context: no topic (no feature branch and no single wip PRD)."

@test "related-context: single wip PRD with Problem Statement yields its paragraph, not the title" {
  mkdir -p "$WIP_DIR"
  cp "$FIXTURES/prd-problem.md" "$WIP_DIR/prd-problem.md"

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "Catchup currently surfaces related PRDs by keyword match alone, which misses context that uses different wording for the same capability." ]
}

@test "related-context: single wip PRD without Problem Statement yields its title" {
  mkdir -p "$WIP_DIR"
  cp "$FIXTURES/prd-no-problem.md" "$WIP_DIR/prd-no-problem.md"

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "Related Context Relevance v1 (no problem statement)" ]
}

@test "related-context: zero wip PRDs on base branch yields the no-topic line" {
  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "$NO_TOPIC_LINE" ]
}

@test "related-context: two or more wip PRDs yields the no-topic line" {
  mkdir -p "$WIP_DIR"
  cp "$FIXTURES/prd-problem.md" "$WIP_DIR/prd-problem.md"
  cp "$FIXTURES/prd-no-problem.md" "$WIP_DIR/prd-no-problem.md"

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "$NO_TOPIC_LINE" ]
}

@test "related-context: feature branch prefix is stripped and dashes become spaces" {
  git checkout -q -b feature/my-topic

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "my topic" ]
}

@test "related-context: branch sharing a prefix word without the slash is not stripped" {
  git checkout -q -b bugfix-urgent

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "bugfix urgent" ]
}

@test "related-context: hotfix prefix is stripped and underscores become spaces" {
  git checkout -q -b hotfix/fix_bug

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "fix bug" ]
}

@test "related-context: branch and PRD fragments join with a single space when both present" {
  git checkout -q -b feature/my-topic
  mkdir -p "$WIP_DIR"
  cp "$FIXTURES/prd-problem.md" "$WIP_DIR/prd-problem.md"

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "my topic Catchup currently surfaces related PRDs by keyword match alone, which misses context that uses different wording for the same capability." ]
}

@test "related-context: detached HEAD with zero wip PRDs yields the no-topic line" {
  sha="$(git rev-parse HEAD)"
  git checkout -q "$sha"

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "$NO_TOPIC_LINE" ]
}

@test "related-context: Problem Statement paragraph longer than 300 characters is cut to 300" {
  mkdir -p "$WIP_DIR"
  long_line="$(printf 'x%.0s' {1..350})"
  {
    printf '# Long PRD\n'
    printf '### Problem Statement\n'
    printf '\n'
    printf '%s\n' "$long_line"
  } > "$WIP_DIR/prd-long.md"

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  expected="$(printf 'x%.0s' {1..300})"
  [ "$output" = "$expected" ]
  [ "${#output}" -eq 300 ]
}

@test "related-context: Problem Statement lines are joined and internal whitespace runs collapse" {
  mkdir -p "$WIP_DIR"
  {
    printf '# Spacing PRD\n'
    printf '### Problem Statement\n'
    printf '\n'
    printf '  Foo   bar\n'
    printf 'baz   qux  \n'
  } > "$WIP_DIR/prd-spacing.md"

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "Foo bar baz qux" ]
}

@test "related-context: --base override changes which branch counts as the default branch" {
  git checkout -q -b develop

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "develop" ]

  run bash "$SCRIPT" --base develop
  [ "$status" -eq 0 ]
  [ "$output" = "$NO_TOPIC_LINE" ]
}

@test "related-context: every slash in a nested branch name becomes a space" {
  git checkout -q -b feature/area/thing

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "area thing" ]

  git checkout -q -b release/north/south-east/west_end

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "north south east west end" ]
}

@test "related-context: only the five git-flow prefixes are stripped from a branch name" {
  while read -r branch expected; do
    git checkout -q -b "$branch"

    run bash "$SCRIPT" </dev/null
    [ "$status" -eq 0 ]
    [ "$output" = "$expected" ]
  done <<'CASES'
payments/retry payments retry
features/login features login
myhotfix/crash myhotfix crash
team/support/desk team support desk
feature/search search
bugfix/leak leak
release/v2 v2
hotfix/panic panic
support/legacy legacy
CASES
}

@test "related-context: PRD title fallback is trimmed of surrounding spaces and carriage return" {
  mkdir -p "$WIP_DIR"
  printf '# Alpha Title   \r\n\r\nBody text.\r\n' > "$WIP_DIR/prd-crlf.md"

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "Alpha Title" ]

  printf '#    Second Heading \t \r\n' > "$WIP_DIR/prd-crlf.md"

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "Second Heading" ]
}

@test "related-context: unreadable single wip PRD on the default branch yields the no-topic line" {
  mkdir -p "$WIP_DIR"
  ln -s "$TEST_TEMP_DIR/missing-prd.md" "$WIP_DIR/prd-dangling.md"

  run bash -c 'bash "$1" 2>/dev/null' _ "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "$NO_TOPIC_LINE" ]

  # same link, now readable: its title is the topic
  printf '# Linked Title\n' > "$TEST_TEMP_DIR/missing-prd.md"

  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "Linked Title" ]
}

@test "related-context: unreadable single wip PRD on a feature branch keeps the branch topic" {
  git checkout -q -b feature/my-topic
  mkdir -p "$WIP_DIR"
  ln -s "$TEST_TEMP_DIR/missing-prd.md" "$WIP_DIR/prd-dangling.md"

  run bash -c 'bash "$1" 2>/dev/null' _ "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "my topic" ]
}
