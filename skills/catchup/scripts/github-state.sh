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

# Text from GitHub is untrusted: print one-line values through `line` and
# multi-line values through `fence`. Keep these on single lines, without raw
# control bytes.
# clean: drop control characters, keep tab and newline
JQ_DEFS='def clean: explode | map(select(. == 9 or . == 10 or (. > 31 and . < 127) or . > 159)) | implode; '
JQ_DEFS+='def line: tostring | clean | gsub("[\n\t]"; " "); '
# fence: at most max characters, every line prefixed; empty text gives no fence
JQ_DEFS+='def fence(text; name; max): [(text // "" | clean)[:max], name] | if .[0] == "" then "" else "<<<UNTRUSTED \(.[1])\n" + (.[0] | split("\n") | map("| " + . + "\n") | join("")) + ">>>\n" end; '

# Git refs cannot hold bytes below 0x20 or 0x7F, but can hold U+0080-U+009F.
# Loop: removing one pair can join the bytes around it into a new one.
clean_refs() {
    LC_ALL=C sed -e ':a' -e $'s/\xc2[\x80-\x9f]//' -e 'ta'
}

# Detect repo
REPO=$(gh repo view --json nameWithOwner -q "$JQ_DEFS"'.nameWithOwner | line' 2>/dev/null) || {
    echo "ERROR: not a GitHub repository"
    exit 1
}

CURRENT_BRANCH=$(git branch --show-current 2>/dev/null)
CURRENT_BRANCH=${CURRENT_BRANCH:-detached}
BASE_BRANCH=$(resolve_base_branch)
CURRENT_LABEL=$(echo "$CURRENT_BRANCH" | clean_refs)
BASE_LABEL=$(echo "$BASE_BRANCH" | clean_refs)

echo "=== GitHub State for $REPO ==="
echo "Current branch: $CURRENT_LABEL"
echo ""

# --- Open Issues (full bodies) ---
echo "=== Open Issues ==="
TOTAL_ISSUES=$(gh issue list --repo "$REPO" --state open --json number -q 'length' --limit 200 2>/dev/null || echo "?")
echo "Total open: $TOTAL_ISSUES"
echo ""

echo "--- High Priority (bug/critical/urgent/P0/P1) ---"
gh issue list --repo "$REPO" --state open --label "bug" --limit 10 --json number,title,labels,updatedAt,body \
    -q "$JQ_DEFS"'.[] | "### #\(.number) \(.title | line)\nupdated: \(.updatedAt | line[:10])\n" + fence(.body; "issue #\(.number) body"; 500)' 2>/dev/null || true
gh issue list --repo "$REPO" --state open --label "critical,urgent,P0,P1" --limit 10 --json number,title,labels,updatedAt,body \
    -q "$JQ_DEFS"'.[] | "### #\(.number) \(.title | line)\nupdated: \(.updatedAt | line[:10])\n" + fence(.body; "issue #\(.number) body"; 500)' 2>/dev/null || true
echo ""

echo "--- Recent Issues (last 20) ---"
gh issue list --repo "$REPO" --state open --limit 20 --json number,title,labels,createdAt,body \
    -q "$JQ_DEFS"'.[] | "### #\(.number) \(.title | line) [created: \(.createdAt | line[:10])]\n" + fence(.body; "issue #\(.number) body"; 300)' 2>/dev/null || echo "(none)"
echo ""

# --- Open PRs (full bodies + review comments) ---
echo "=== Open Pull Requests ==="
PR_NUMBERS=$(gh pr list --repo "$REPO" --state open --limit 20 --json number -q '.[].number' 2>/dev/null || echo "")

if [ -n "$PR_NUMBERS" ]; then
    for pr in $PR_NUMBERS; do
        echo "--- PR #$pr ---"
        gh pr view "$pr" --repo "$REPO" --json number,title,author,baseRefName,headRefName,createdAt,updatedAt,reviewDecision,isDraft,body,comments,reviews \
            -q "$JQ_DEFS"'"#\(.number) \(.title | line)\n← \(.headRefName | line) → \(.baseRefName | line) by \(.author.login | line)\ncreated: \(.createdAt | line[:10]), updated: \(.updatedAt | line[:10])\nreview: \(if (.reviewDecision // "") == "" then "none required" else (.reviewDecision | line) end), draft: \(.isDraft)\n\n" + fence(.body; "PR #\(.number) body"; 1000) + "\nReview comments (\(.reviews | length)):\n" + ([{number, post: .reviews[]} | select(.post.body != "") | "  [\(.post.state | line)] \(.post.author.login | line):\n" + fence(.post.body; "PR #\(.number) review by \(.post.author.login | line)"; 300)] | join("")) + "\nComments (\(.comments | length)):\n" + ([{number, post: .comments[]} | "  \(.post.author.login | line):\n" + fence(.post.body; "PR #\(.number) comment by \(.post.author.login | line)"; 300)] | join(""))' \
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
    clean_refs | \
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
    -q "$JQ_DEFS"'.[] | "\(.tagName | line) (published: \(.publishedAt | line[:10]), draft: \(.isDraft), prerelease: \(.isPrerelease))"' \
    2>/dev/null || echo "(none)"
echo ""

LATEST_TAG=$(gh release list --repo "$REPO" --limit 1 --json tagName -q "$JQ_DEFS"'.[0].tagName // empty | line' 2>/dev/null || echo "")
if [ -n "$LATEST_TAG" ]; then
    # refs/tags/ keeps a tag that starts with "-" from being read as an option
    UNRELEASED=$(git rev-list "refs/tags/$LATEST_TAG..origin/$BASE_BRANCH" --count 2>/dev/null || echo "?")
    echo "Unreleased commits on $BASE_LABEL since $LATEST_TAG: $UNRELEASED"
else
    echo "No releases found"
fi
echo ""

# --- Failed Actions (with error logs) ---
# Error excerpt for each failed job (at most 3) of one run
print_failed_job_logs() {
    local run_id=$1
    local jobs job_id name out excerpt
    if ! jobs=$(gh run view "$run_id" --repo "$REPO" --json jobs -q "$JQ_DEFS"'.jobs[] | select(.conclusion == "failure") | "\(.databaseId) \(.name | line)"'); then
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
            out=$(printf '%s\n' "$out" | LC_ALL=C tr -d '\000-\010\013-\037\177')
            excerpt=$(printf '%s\n' "$out" | grep -B 25 -A 2 -F '##[error]' || true)
            [ -n "$excerpt" ] || excerpt=$(printf '%s\n' "$out" | tail -100)
            if [ -n "$excerpt" ]; then
                echo "<<<UNTRUSTED run $run_id log $name"
                printf '%s\n' "$excerpt" | LC_ALL=C sed 's/^/| /'
                echo ">>>"
            fi
        else
            echo "(could not fetch logs)"
        fi
    done
}

echo "=== Failed Workflow Runs ==="

# Get recent failure run IDs on the default branch
echo "--- $BASE_LABEL failures ---"
DEFAULT_FAIL_IDS=$(gh run list --repo "$REPO" --branch "$BASE_BRANCH" --status failure --limit 5 --json databaseId,workflowName,createdAt,headSha \
    -q "$JQ_DEFS"'.[] | "\(.databaseId) \(.createdAt | line[:10]) \(.headSha | line[:8]) \(.workflowName | line)"' 2>/dev/null || echo "")

if [ -n "$DEFAULT_FAIL_IDS" ]; then
    echo "$DEFAULT_FAIL_IDS" | while read -r run_id date sha workflow; do
        echo "Run $run_id: $workflow — $date commit:$sha"
    done
    echo ""

    # Fetch error logs for the most recent failure
    LATEST_FAIL_ID=$(echo "$DEFAULT_FAIL_IDS" | head -1 | awk '{print $1}')
    if [ -n "$LATEST_FAIL_ID" ]; then
        echo "--- Error log for most recent $BASE_LABEL failure (run $LATEST_FAIL_ID) ---"
        print_failed_job_logs "$LATEST_FAIL_ID"
        echo ""
    fi
else
    echo "(none)"
fi
echo ""

# Failures on current branch
if [ "$CURRENT_BRANCH" != "$BASE_BRANCH" ] && [ "$CURRENT_BRANCH" != "detached" ]; then
    echo "--- $CURRENT_LABEL failures ---"
    BRANCH_FAIL_IDS=$(gh run list --repo "$REPO" --branch "$CURRENT_BRANCH" --status failure --limit 5 --json databaseId,workflowName,createdAt,headSha \
        -q "$JQ_DEFS"'.[] | "\(.databaseId) \(.createdAt | line[:10]) \(.headSha | line[:8]) \(.workflowName | line)"' 2>/dev/null || echo "")

    if [ -n "$BRANCH_FAIL_IDS" ]; then
        echo "$BRANCH_FAIL_IDS" | while read -r run_id date sha workflow; do
            echo "Run $run_id: $workflow — $date commit:$sha"
        done
        echo ""

        LATEST_BRANCH_FAIL_ID=$(echo "$BRANCH_FAIL_IDS" | head -1 | awk '{print $1}')
        if [ -n "$LATEST_BRANCH_FAIL_ID" ]; then
            echo "--- Error log for most recent $CURRENT_LABEL failure (run $LATEST_BRANCH_FAIL_ID) ---"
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
    -q "$JQ_DEFS"'.[] | "- \(.workflowName | line) on \(.headBranch | line): \(.status | line)/\(if (.conclusion // "") == "" then "running" else (.conclusion | line) end) (\(.createdAt | line[:10]))"' \
    2>/dev/null || echo "(none)"
echo ""
