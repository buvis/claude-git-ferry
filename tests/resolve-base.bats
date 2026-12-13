#!/usr/bin/env bats
# Characterizes lib/resolve-base.sh — resolve_base_branch()'s five-tier
# fallback: origin/HEAD symref -> gh defaultBranchRef -> remote ref ->
# local ref -> literal "master".

load helpers/common

LIB="$BATS_TEST_DIRNAME/../lib/resolve-base.sh"
STUBS="$BATS_TEST_DIRNAME/helpers/stubs"

# Source the resolver and call it; print its stdout for the test to assert on.
call_resolver() {
  bash -c "source '$LIB'; resolve_base_branch"
}

@test "resolve-base: tier 1 - origin/HEAD symref set to main" {
  remote="$TEST_TEMP_DIR/remote"
  git init -q --bare "$remote"
  git -C "$remote" symbolic-ref HEAD refs/heads/main

  repo="$TEST_TEMP_DIR/clone"
  git clone -q "$remote" "$repo"
  cd "$repo" || return 1
  git commit -q --allow-empty -m init
  git push -q origin HEAD:main -u

  run call_resolver
  [ "$status" -eq 0 ]
  [ "$output" = "main" ]
}

@test "resolve-base: tier 2 - gh defaultBranchRef when origin/HEAD unset" {
  git remote add origin "$TEST_TEMP_DIR/nonexistent"
  PATH="$STUBS:$PATH" GH_STUB_DEFAULT_BRANCH=main run call_resolver
  [ "$status" -eq 0 ]
  [ "$output" = "main" ]
}

@test "resolve-base: tier 2 failure falls through to tier 3, not an abort" {
  git remote add origin "$TEST_TEMP_DIR/nonexistent"
  git update-ref refs/remotes/origin/main "$(git rev-parse HEAD)"

  PATH="$STUBS:$PATH" GH_STUB_EXIT=1 run call_resolver
  [ "$status" -eq 0 ]
  [ "$output" = "main" ]
}

@test "resolve-base: tier 3 - origin/main ref exists locally, no gh" {
  git remote add origin "$TEST_TEMP_DIR/nonexistent"
  git update-ref refs/remotes/origin/main "$(git rev-parse HEAD)"

  mkdir -p "$TEST_TEMP_DIR/empty"
  PATH="$TEST_TEMP_DIR/empty" run call_resolver
  [ "$status" -eq 0 ]
  [ "$output" = "main" ]
}

@test "resolve-base: tier 3 fallback - origin/master exists, origin/main does not" {
  git remote add origin "$TEST_TEMP_DIR/nonexistent"
  git update-ref refs/remotes/origin/master "$(git rev-parse HEAD)"

  mkdir -p "$TEST_TEMP_DIR/empty"
  PATH="$TEST_TEMP_DIR/empty" run call_resolver
  [ "$status" -eq 0 ]
  [ "$output" = "master" ]
}

@test "resolve-base: tier 4 - no remote at all, local main branch exists" {
  git branch -M main

  mkdir -p "$TEST_TEMP_DIR/empty"
  PATH="$TEST_TEMP_DIR/empty" run call_resolver
  [ "$status" -eq 0 ]
  [ "$output" = "main" ]
}

@test "resolve-base: tier 4 fallback - no remote, local master branch exists" {
  # setup() already leaves the repo on a branch named master.
  mkdir -p "$TEST_TEMP_DIR/empty"
  PATH="$TEST_TEMP_DIR/empty" run call_resolver
  [ "$status" -eq 0 ]
  [ "$output" = "master" ]
}

@test "resolve-base: tier 5 - nothing resolves, falls back to literal master" {
  git branch -M trunk

  mkdir -p "$TEST_TEMP_DIR/empty"
  PATH="$TEST_TEMP_DIR/empty" run call_resolver
  [ "$status" -eq 0 ]
  [ "$output" = "master" ]
}

@test "resolve-base: precedence - tier 1 wins over a conflicting local master branch" {
  remote="$TEST_TEMP_DIR/remote"
  git init -q --bare "$remote"
  git -C "$remote" symbolic-ref HEAD refs/heads/main

  repo="$TEST_TEMP_DIR/clone"
  git clone -q "$remote" "$repo"
  cd "$repo" || return 1
  git commit -q --allow-empty -m init
  git push -q origin HEAD:main -u
  git branch master

  run call_resolver
  [ "$status" -eq 0 ]
  [ "$output" = "main" ]
}
