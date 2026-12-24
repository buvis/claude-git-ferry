#!/bin/bash
# GitHub state: survey issues, PRs, branches, releases, and failed actions
# Designed for large context windows — fetches full bodies and error logs
# Requires: gh CLI, authenticated, in a git repo with a GitHub remote

set -e

# Check prerequisites
if ! command -v gh &>/dev/null; then
    echo "ERROR: gh CLI not installed"
    exit 1
fi

if ! gh auth status &>/dev/null 2>&1; then
    echo "ERROR: gh not authenticated (run 'gh auth login')"
    exit 1
fi

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../lib" && pwd)/resolve-base.sh"

# Detect repo
REPO=$(gh repo view --json nameWithOwner -q '.nameWithOwner' 2>/dev/null) || {
    echo "ERROR: not a GitHub repository"
    exit 1
}

CURRENT_BRANCH=$(git branch --show-current 2>/dev/null)
CURRENT_BRANCH=${CURRENT_BRANCH:-detached}
BASE_BRANCH=$(resolve_base_branch)

echo "=== GitHub State for $REPO ==="
echo "Current branch: $CURRENT_BRANCH"
echo ""

# --- Open Issues (full bodies) ---
echo "=== Open Issues ==="
TOTAL_ISSUES=$(gh issue list --repo "$REPO" --state open --json number -q 'length' --limit 200 2>/dev/null || echo "?")
echo "Total open: $TOTAL_ISSUES"
echo ""

echo "--- High Priority (bug/critical/urgent/P0/P1) ---"
gh issue list --repo "$REPO" --state open --label "bug" --limit 10 --json number,title,labels,updatedAt,body \
    -q '.[] | "### #\(.number) \(.title)\nupdated: \(.updatedAt[:10])\n\(.body[:500])\n"' 2>/dev/null || true
gh issue list --repo "$REPO" --state open --label "critical,urgent,P0,P1" --limit 10 --json number,title,labels,updatedAt,body \
    -q '.[] | "### #\(.number) \(.title)\nupdated: \(.updatedAt[:10])\n\(.body[:500])\n"' 2>/dev/null || true
echo ""

echo "--- Recent Issues (last 20) ---"
gh issue list --repo "$REPO" --state open --limit 20 --json number,title,labels,createdAt,body \
    -q '.[] | "### #\(.number) \(.title) [created: \(.createdAt[:10])]\n\(.body[:300])\n"' 2>/dev/null || echo "(none)"
echo ""

# --- Open PRs (full bodies + review comments) ---
echo "=== Open Pull Requests ==="
PR_NUMBERS=$(gh pr list --repo "$REPO" --state open --limit 20 --json number -q '.[].number' 2>/dev/null || echo "")

if [ -n "$PR_NUMBERS" ]; then
    for pr in $PR_NUMBERS; do
        echo "--- PR #$pr ---"
        gh pr view "$pr" --repo "$REPO" --json number,title,author,baseRefName,headRefName,createdAt,updatedAt,reviewDecision,isDraft,body,comments,reviews \
            -q '"#\(.number) \(.title)\n← \(.headRefName) → \(.baseRefName) by \(.author.login)\ncreated: \(.createdAt[:10]), updated: \(.updatedAt[:10])\nreview: \(if (.reviewDecision // "") == "" then "none required" else .reviewDecision end), draft: \(.isDraft)\n\n\(.body[:1000])\n\nReview comments (\(.reviews | length)):\n" + ([.reviews[] | select(.body != "") | "  [\(.state)] \(.author.login): \(.body[:300])"] | join("\n")) + "\n\nComments (\(.comments | length)):\n" + ([.comments[] | "  \(.author.login): \(.body[:300])"] | join("\n"))' \
            2>/dev/null || echo "(failed to fetch)"
        echo ""
    done
else
    echo "(none)"
fi
echo ""

# --- Active Branches ---
echo "=== Active Branches (remote, last 14 days) ==="
git fetch --prune origin 2>/dev/null || true
git for-each-ref --sort=-committerdate --format='%(refname:short) %(committerdate:short) %(committerdate:relative)' refs/remotes/origin/ 2>/dev/null | \
    head -20 | \
    while read -r branch date relative; do
        [ "$branch" = "origin/HEAD" ] && continue
        [ "$branch" = "origin" ] && continue
        branch_epoch=$(date -j -f "%Y-%m-%d" "$date" "+%s" 2>/dev/null || date -d "$date" "+%s" 2>/dev/null || echo "0")
        cutoff_epoch=$(date -v-14d "+%s" 2>/dev/null || date -d "14 days ago" "+%s" 2>/dev/null || echo "0")
        if [ "$branch_epoch" -ge "$cutoff_epoch" ] 2>/dev/null; then
            echo "  $branch ($date, $relative)"
        fi
    done
echo ""

# --- Releases ---
echo "=== Releases ==="
gh release list --repo "$REPO" --limit 3 --json tagName,publishedAt,isDraft,isPrerelease \
    -q '.[] | "\(.tagName) (published: \(.publishedAt[:10]), draft: \(.isDraft), prerelease: \(.isPrerelease))"' \
    2>/dev/null || echo "(none)"
echo ""

LATEST_TAG=$(gh release list --repo "$REPO" --limit 1 --json tagName -q '.[0].tagName' 2>/dev/null || echo "")
if [ -n "$LATEST_TAG" ]; then
    UNRELEASED=$(git rev-list "$LATEST_TAG..origin/$BASE_BRANCH" --count 2>/dev/null || echo "?")
    echo "Unreleased commits on $BASE_BRANCH since $LATEST_TAG: $UNRELEASED"
else
    echo "No releases found"
fi
echo ""

# --- Failed Actions (with error logs) ---
# Error excerpt for each failed job (at most 3) of one run
print_failed_job_logs() {
    local run_id=$1
    local jobs job_id name out excerpt
    if ! jobs=$(gh run view "$run_id" --repo "$REPO" --json jobs -q '.jobs[] | select(.conclusion == "failure") | "\(.databaseId) \(.name)"'); then
        echo "(could not fetch logs)"
        return
    fi
    if [ -z "$jobs" ]; then
        echo "(no failed jobs listed)"
        return
    fi
    echo "$jobs" | head -3 | while read -r job_id name; do
        [ -n "$job_id" ] || continue
        echo "--- job: $name ---"
        if out=$(gh run view --job "$job_id" --repo "$REPO" --log-failed </dev/null); then
            excerpt=$(echo "$out" | grep -B 25 -A 2 -F '##[error]' || true)
            if [ -n "$excerpt" ]; then
                echo "$excerpt"
            else
                echo "$out" | tail -100
            fi
        else
            echo "(could not fetch logs)"
        fi
    done
}

echo "=== Failed Workflow Runs ==="

# Get recent failure run IDs on the default branch
echo "--- $BASE_BRANCH failures ---"
DEFAULT_FAIL_IDS=$(gh run list --repo "$REPO" --branch "$BASE_BRANCH" --status failure --limit 5 --json databaseId,workflowName,createdAt,headSha \
    -q '.[] | "\(.databaseId) \(.createdAt[:10]) \(.headSha[:8]) \(.workflowName)"' 2>/dev/null || echo "")

if [ -n "$DEFAULT_FAIL_IDS" ]; then
    echo "$DEFAULT_FAIL_IDS" | while read -r run_id date sha workflow; do
        echo "Run $run_id: $workflow — $date commit:$sha"
    done
    echo ""

    # Fetch error logs for the most recent failure
    LATEST_FAIL_ID=$(echo "$DEFAULT_FAIL_IDS" | head -1 | awk '{print $1}')
    if [ -n "$LATEST_FAIL_ID" ]; then
        echo "--- Error log for most recent $BASE_BRANCH failure (run $LATEST_FAIL_ID) ---"
        print_failed_job_logs "$LATEST_FAIL_ID"
        echo ""
    fi
else
    echo "(none)"
fi
echo ""

# Failures on current branch
if [ "$CURRENT_BRANCH" != "$BASE_BRANCH" ] && [ "$CURRENT_BRANCH" != "detached" ]; then
    echo "--- $CURRENT_BRANCH failures ---"
    BRANCH_FAIL_IDS=$(gh run list --repo "$REPO" --branch "$CURRENT_BRANCH" --status failure --limit 5 --json databaseId,workflowName,createdAt,headSha \
        -q '.[] | "\(.databaseId) \(.createdAt[:10]) \(.headSha[:8]) \(.workflowName)"' 2>/dev/null || echo "")

    if [ -n "$BRANCH_FAIL_IDS" ]; then
        echo "$BRANCH_FAIL_IDS" | while read -r run_id date sha workflow; do
            echo "Run $run_id: $workflow — $date commit:$sha"
        done
        echo ""

        LATEST_BRANCH_FAIL_ID=$(echo "$BRANCH_FAIL_IDS" | head -1 | awk '{print $1}')
        if [ -n "$LATEST_BRANCH_FAIL_ID" ]; then
            echo "--- Error log for most recent $CURRENT_BRANCH failure (run $LATEST_BRANCH_FAIL_ID) ---"
            print_failed_job_logs "$LATEST_BRANCH_FAIL_ID"
            echo ""
        fi
    else
        echo "(none)"
    fi
    echo ""
fi

# Overall latest runs
echo "--- Latest workflow runs ---"
gh run list --repo "$REPO" --limit 5 --json workflowName,status,conclusion,headBranch,createdAt \
    -q '.[] | "\(.workflowName) on \(.headBranch): \(.status)/\(if (.conclusion // "") == "" then "running" else .conclusion end) (\(.createdAt[:10]))"' \
    2>/dev/null || echo "(none)"
echo ""
