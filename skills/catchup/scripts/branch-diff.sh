#!/bin/bash
# Branch diff: show changes since fork from base branch
# Outputs metadata AND full diff — caller has context budget for it

set -e

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../lib" && pwd)/resolve-base.sh"

# Get current branch
CURRENT=$(git branch --show-current)

if [ -z "$CURRENT" ]; then
    echo "SKIP: Detached HEAD state (commit $(git rev-parse --short HEAD))"
    exit 0
fi

BASE_BRANCH=$(resolve_base_branch)

if git rev-parse --verify -q "refs/remotes/origin/$BASE_BRANCH" >/dev/null; then
    BASE="origin/$BASE_BRANCH"
elif git rev-parse --verify -q "refs/heads/$BASE_BRANCH" >/dev/null; then
    BASE="$BASE_BRANCH"
else
    echo "ERROR: Cannot find $BASE_BRANCH branch"
    exit 1
fi

# Check if on base branch
if [ "$CURRENT" = "$BASE_BRANCH" ]; then
    echo "SKIP: On base branch ($CURRENT), no branch diff needed"
    exit 0
fi

# Fetch latest (remote base only — a local base has no remote to fetch from)
if [ "$BASE" = "origin/$BASE_BRANCH" ]; then
    echo "Fetching latest from ${BASE}..."
    if ! git fetch origin "$BASE_BRANCH" 2>/dev/null; then
        echo "WARN: fetch failed, base $BASE may be stale"
    fi
fi

# Find fork point
FORK_POINT=$(git merge-base "$BASE" HEAD) || { echo "ERROR: no merge base with $BASE" >&2; exit 1; }

echo ""
echo "=== Branch Info ==="
echo "Current branch: $CURRENT"
echo "Base branch:    $BASE"
echo "Fork point:     ${FORK_POINT:0:8}"
echo ""

echo "=== Changed Files ==="
git diff "$FORK_POINT"..HEAD --name-only
echo ""

echo "=== Diff Stats ==="
git diff "$FORK_POINT"..HEAD --stat
echo ""

echo "=== Commit History ==="
git log "$FORK_POINT"..HEAD --oneline
echo ""

echo "=== Full Diff ==="
git diff "$FORK_POINT"..HEAD
