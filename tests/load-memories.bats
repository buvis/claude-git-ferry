#!/usr/bin/env bats
# Characterizes skills/catchup/scripts/load-memories.sh — happy + empty paths.
#
# MEMORY_DIR = $HOME/.claude/projects/<encoded project path>/memory
# (the script encodes its first argument, default the working directory,
# turning `/` and `.` into `-`).

load helpers/common

SCRIPT="$BATS_TEST_DIRNAME/../skills/catchup/scripts/load-memories.sh"

# Build the memory dir path the script will derive for the current pwd + fake HOME.
mem_dir() {
  local enc
  enc="$(pwd | tr '/.' '-')"
  echo "$TEST_TEMP_DIR/home/.claude/projects/$enc/memory"
}

@test "load-memories: no memory dir produces no output and exits 0" {
  HOME="$TEST_TEMP_DIR/home" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "load-memories: only MEMORY.md is skipped, no output, exits 0" {
  mem="$(mem_dir)"; mkdir -p "$mem"
  printf '# index\n' > "$mem/MEMORY.md"

  HOME="$TEST_TEMP_DIR/home" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "load-memories: emits each memory file header but skips MEMORY.md" {
  mem="$(mem_dir)"; mkdir -p "$mem"
  printf 'hello memory\n' > "$mem/foo.md"
  printf '# index\n' > "$mem/MEMORY.md"

  HOME="$TEST_TEMP_DIR/home" run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"--- foo.md ---"* ]]
  [[ "$output" == *"hello memory"* ]]
  [[ "$output" != *"--- MEMORY.md ---"* ]]
}

@test "load-memories: reads the memory dir of the path given as the first argument" {
  other="$TEST_TEMP_DIR/home/.claude/projects/-some-other-project/memory"
  mkdir -p "$other"
  printf 'other project memory\n' > "$other/foo.md"
  # Decoy in the working directory's memory dir: must not be read.
  mem="$(mem_dir)"; mkdir -p "$mem"
  printf 'cwd memory\n' > "$mem/cwd-only.md"

  HOME="$TEST_TEMP_DIR/home" run bash "$SCRIPT" /some/other.project
  [ "$status" -eq 0 ]
  [[ "$output" == *"--- foo.md ---"* ]]
  [[ "$output" == *"other project memory"* ]]
  [[ "$output" != *"--- cwd-only.md ---"* ]]
}

@test "load-memories: a path argument with no memory dir produces no output and exits 0" {
  mem="$(mem_dir)"; mkdir -p "$mem"
  printf 'cwd memory\n' > "$mem/cwd-only.md"

  HOME="$TEST_TEMP_DIR/home" run bash "$SCRIPT" /unseeded/project
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}
