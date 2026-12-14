#!/bin/bash
# Blocking CI watcher: resolve the run for HEAD, poll until terminal, collect
# failure detail, notify, and print exactly one RESULT line.
# Requires: gh CLI, authenticated, in a git repo.

set -euo pipefail

WATCH_CI_POLL_SECONDS="${WATCH_CI_POLL_SECONDS:-30}"
WATCH_CI_TIMEOUT_SECONDS="${WATCH_CI_TIMEOUT_SECONDS:-900}"
WATCH_CI_RETRY_SECONDS="${WATCH_CI_RETRY_SECONDS:-10}"

# Check prerequisites (mirrors github-state.sh:9-16 verbatim)
if ! command -v gh &>/dev/null; then
    echo "ERROR: gh CLI not installed"
    exit 1
fi

if ! gh auth status &>/dev/null 2>&1; then
    echo "ERROR: gh not authenticated (run 'gh auth login')"
    exit 1
fi

resolve_run() {
    local json id attempt err_file err
    for attempt in 1 2; do
        err_file=$(mktemp)
        json=$(gh run list --commit "$(git rev-parse HEAD)" --limit 5 \
            --json databaseId,status,conclusion,workflowName,createdAt,headSha 2>"$err_file" || echo "[]")
        err=$(cat "$err_file")
        rm -f "$err_file"
        if [[ -n "$err" ]]; then
            echo "ERROR: gh run list failed: $err" >&2
        fi
        id=$(jq -r '.[0].databaseId // empty' <<<"$json" 2>/dev/null || true)
        if [[ -n "$id" ]]; then
            RUN_ID="$id"
            return 0
        fi
        if [[ "$attempt" -eq 1 ]]; then
            sleep "$WATCH_CI_RETRY_SECONDS"
        fi
    done
    echo "RESULT: no_runs"
    exit 1
}

poll_run() {
    local interval="$WATCH_CI_POLL_SECONDS"
    local err_file json err status_val conclusion_val last_status="" remaining
    SECONDS=0
    while true; do
        if ((SECONDS >= WATCH_CI_TIMEOUT_SECONDS)); then
            echo "last status: ${last_status:-unknown}"
            notify timeout
            echo "RESULT: timeout"
            exit 1
        fi

        err_file=$(mktemp)
        json=$(gh run view "$RUN_ID" --json status,conclusion 2>"$err_file" || echo "{}")
        err=$(cat "$err_file")
        rm -f "$err_file"

        if grep -qi 'rate limit' <<<"$err"; then
            ((interval == 0)) && interval=1
            interval=$((interval * 2))
            ((interval > 60)) && interval=60
            remaining=$((WATCH_CI_TIMEOUT_SECONDS - SECONDS))
            ((remaining < 0)) && remaining=0
            ((interval > remaining)) && interval=$remaining
            sleep "$interval"
            continue
        fi

        if [[ -n "$err" ]]; then
            echo "ERROR: gh run view failed: $err" >&2
        fi

        status_val=$(jq -r '.status // empty' <<<"$json" 2>/dev/null || true)
        conclusion_val=$(jq -r '.conclusion // empty' <<<"$json" 2>/dev/null || true)
        [[ -n "$status_val" ]] && last_status="$status_val"

        if [[ "$status_val" == "completed" ]]; then
            CONCLUSION="$conclusion_val"
            return 0
        fi

        sleep "$interval"
    done
}

report_failure() {
    echo "--- Failed jobs ---"
    gh run view "$RUN_ID" --json jobs \
        --jq '.jobs[] | select(.conclusion == "failure") | "\(.name): \(.conclusion)"' 2>/dev/null \
        || echo "(unavailable: gh run view --json jobs failed)"
    echo ""
    echo "--- Failure logs ---"
    gh run view "$RUN_ID" --log-failed 2>/dev/null \
        || echo "(unavailable: gh run view --log-failed failed)"
    echo ""
}

notify() {
    local token="$1" branch repo sent reason

    branch="$(git branch --show-current 2>/dev/null || true)"
    [[ -z "$branch" ]] && branch="$(git rev-parse --short HEAD 2>/dev/null || echo unknown)"

    repo="$(gh repo view --json nameWithOwner -q .nameWithOwner 2>/dev/null || true)"
    [[ -z "$repo" ]] && repo="(unknown)"

    sent=0
    reason=""

    if [[ -x "$HOME/.claude/hooks/notify.py" || -f "$HOME/.claude/hooks/notify.py" ]]; then
        if python3 "$HOME/.claude/hooks/notify.py" --send "CI $token" "$repo $branch" 2>/dev/null; then
            sent=1
        else
            reason="notify.py exited non-zero"
        fi
    else
        reason="no notify.py"
    fi

    if [[ "$sent" -eq 0 && -n "${NTFY_URL:-}" && -n "${NTFY_TOPIC:-}" ]]; then
        if curl -sS --fail-with-body --netrc-optional -d "CI $token for $branch" "${NTFY_URL}/${NTFY_TOPIC}" >/dev/null 2>&1; then
            sent=1
        else
            reason="curl to ntfy failed"
        fi
    elif [[ "$sent" -eq 0 && -z "${NTFY_URL:-}${NTFY_TOPIC:-}" ]]; then
        [[ -z "$reason" ]] && reason="no notify.py, no NTFY_URL/NTFY_TOPIC"
    fi

    if [[ "$sent" -eq 0 ]]; then
        echo "(notification not sent: $reason)"
    fi
}

RUN_ID=""
CONCLUSION=""

resolve_run
poll_run

case "$CONCLUSION" in
    success)
        notify success
        echo "RESULT: success"
        exit 0
        ;;
    failure)
        report_failure
        notify failure
        echo "RESULT: failure"
        exit 1
        ;;
    cancelled)
        notify cancelled
        echo "RESULT: cancelled"
        exit 1
        ;;
    *)
        token="${CONCLUSION:-unknown}"
        report_failure
        notify "$token"
        echo "RESULT: $token"
        exit 1
        ;;
esac
