#!/usr/bin/env bats
# Characterizes lib/resolve-base.sh — resolve_base_branch()'s five-tier
# fallback: origin/HEAD symref -> gh defaultBranchRef -> remote ref ->
# local ref -> literal "master".

load helpers/common

LIB="$BATS_TEST_DIRNAME/../lib/resolve-base.sh"
STUBS="$BATS_TEST_DIRNAME/helpers/stubs"

# Source the resolver and call it; print its stdout for the test to assert on.
# Resolve bash and git's absolute paths once, in the caller's normal PATH.
# Several tests below narrow PATH to a dir with no `gh` to prove the
# tiers that must work without it — but resolve_base_branch's own tiers 3-4
# still shell out to `git`, so that narrowed dir must still resolve it.
BASH_BIN="$(command -v bash)"
GIT_BIN="$(command -v git)"

call_resolver() {
  "$BASH_BIN" -c "source '$LIB'; resolve_base_branch"
}

# Build a PATH-stub dir with a `git` symlink but no `gh`, so `command -v gh`
# genuinely fails without also breaking the resolver's own git calls.
no_gh_path() {
  local dir="$TEST_TEMP_DIR/no-gh"
  mkdir -p "$dir"
  ln -sf "$GIT_BIN" "$dir/git"
  echo "$dir"
}

# Seed a bare remote whose default branch is main, clone it and cd into the
# clone, which sets origin/HEAD. The commit comes from the setup() repo: a fresh
# clone has no git identity of its own, so committing there fails on CI.
# --git-dir keeps this working under safe.bareRepository=explicit.
enter_main_default_clone() {
  local remote="$TEST_TEMP_DIR/remote"
  git init -q --bare "$remote"
  git --git-dir="$remote" symbolic-ref HEAD refs/heads/main
  git push -q "$remote" HEAD:main
  git clone -q "$remote" "$TEST_TEMP_DIR/clone"
  cd "$TEST_TEMP_DIR/clone" || return 1
}

@test "resolve-base: tier 1 - origin/HEAD symref set to main" {
  enter_main_default_clone

  run git symbolic-ref -q refs/remotes/origin/HEAD
  [ "$status" -eq 0 ]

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

  PATH="$(no_gh_path)" run call_resolver
  [ "$status" -eq 0 ]
  [ "$output" = "main" ]
}

@test "resolve-base: tier 3 fallback - origin/master exists, origin/main does not" {
  git remote add origin "$TEST_TEMP_DIR/nonexistent"
  git update-ref refs/remotes/origin/master "$(git rev-parse HEAD)"

  PATH="$(no_gh_path)" run call_resolver
  [ "$status" -eq 0 ]
  [ "$output" = "master" ]
}

@test "resolve-base: tier 4 - no remote at all, local main branch exists" {
  git branch -M main

  PATH="$(no_gh_path)" run call_resolver
  [ "$status" -eq 0 ]
  [ "$output" = "main" ]
}

@test "resolve-base: tier 4 fallback - no remote, local master branch exists" {
  # setup() already leaves the repo on a branch named master.
  PATH="$(no_gh_path)" run call_resolver
  [ "$status" -eq 0 ]
  [ "$output" = "master" ]
}

@test "resolve-base: tier 5 - nothing resolves, falls back to literal master" {
  git branch -M trunk

  PATH="$(no_gh_path)" run call_resolver
  [ "$status" -eq 0 ]
  [ "$output" = "master" ]
}

@test "resolve-base: precedence - tier 1 wins over a conflicting local master branch" {
  enter_main_default_clone
  git branch master

  run git symbolic-ref -q refs/remotes/origin/HEAD
  [ "$status" -eq 0 ]

  run call_resolver
  [ "$status" -eq 0 ]
  [ "$output" = "main" ]
}
