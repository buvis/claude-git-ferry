#!/usr/bin/env bash
# Shared default-branch resolver, consumed by skills/catchup/scripts/*.sh and
# (per PRD 00007) future skills needing the repo's actual default branch
# instead of a hardcoded "master".
#
# Exports resolve_base_branch(): prints the resolved branch name (no origin/
# prefix) and always returns 0. Five-tier fallback, each fallible call
# individually guarded so a caller running under `set -e` never aborts here:
#   1. the local origin/HEAD symref (fast path, no network)
#   2. `gh repo view --json defaultBranchRef` (covers no origin/HEAD)
#   3. an existing origin/main or origin/master remote-tracking ref
#   4. an existing local main or master branch (no-remote repos)
#   5. the literal fallback "master"

resolve_base_branch() {
  local ref
  # Tier 1: the remote's reported default via the local HEAD symref.
  ref=$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null) && {
    echo "${ref#origin/}"
    return 0
  }
  # Tier 2: ask GitHub directly (covers a repo cloned without origin/HEAD set).
  if command -v gh >/dev/null 2>&1; then
    ref=$(gh repo view --json defaultBranchRef -q '.defaultBranchRef.name' 2>/dev/null) || ref=""
    if [ -n "$ref" ] && [ "$ref" != "null" ]; then
      echo "$ref"
      return 0
    fi
  fi
  # Tier 3: a remote-tracking ref exists even without origin/HEAD.
  if git rev-parse --verify -q origin/main >/dev/null; then
    echo "main"
    return 0
  fi
  if git rev-parse --verify -q origin/master >/dev/null; then
    echo "master"
    return 0
  fi
  # Tier 4: no remote at all — fall back to a local branch.
  if git rev-parse --verify -q refs/heads/main >/dev/null; then
    echo "main"
    return 0
  fi
  if git rev-parse --verify -q refs/heads/master >/dev/null; then
    echo "master"
    return 0
  fi
  # Tier 5: nothing resolved — the documented last resort.
  echo "master"
}
