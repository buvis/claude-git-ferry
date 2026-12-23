#!/bin/bash
# Related context: derive a search topic from the feature branch name and/or a
# single wip PRD, query engram, drop hits on that PRD itself and print the
# section body or one fixed line. Always exits 0.
# Usage: related-context.sh [--base <branch>], from the repo root.

set -e

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../lib" && pwd)/resolve-base.sh"

NO_TOPIC_LINE="Related context: no topic (no feature branch and no single wip PRD)."

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "$NO_TOPIC_LINE"
    exit 0
fi

BASE=""
if [ "$1" = "--base" ]; then
    BASE="$2"
fi
if [ -z "$BASE" ]; then
    BASE=$(resolve_base_branch)
fi

BRANCH_TOPIC=""
CURRENT=$(git branch --show-current)
if [ -n "$CURRENT" ] && [ "$CURRENT" != "$BASE" ]; then
    case "$CURRENT" in
        feature/*|bugfix/*|release/*|hotfix/*|support/*) BRANCH_TOPIC="${CURRENT#*/}" ;;
        *) BRANCH_TOPIC="$CURRENT" ;;
    esac
    BRANCH_TOPIC=$(printf '%s' "$BRANCH_TOPIC" | tr '/_-' '   ')
fi

PRD_TOPIC=""
WIP_DIR="docs/dev/project-management/prds/wip"
shopt -s nullglob
prds=("$WIP_DIR"/*.md)
if [ "${#prds[@]}" -eq 1 ] && [ -r "${prds[0]}" ]; then
    f="${prds[0]}"
    PRD_TOPIC=$(awk '
        /^###[[:space:]]*Problem Statement[[:space:]]*$/ { found = 1; next }
        !found { next }
        /^[[:space:]]*$/ { if (line != "") exit; next }
        /^#/ { exit }
        { line = (line == "" ? $0 : line " " $0) }
        END { print line }
    ' "$f")
    if [[ ! "$PRD_TOPIC" =~ [^[:space:]] ]]; then
        PRD_TOPIC=$(grep -m1 '^# ' "$f" | sed 's/^#[[:space:]]*//')
    fi
    PRD_TOPIC=$(printf '%s' "$PRD_TOPIC" | tr -s '[:space:]' ' ' | sed -e 's/^ //' -e 's/ $//')
    PRD_TOPIC="${PRD_TOPIC:0:300}"
fi

TOPIC="$BRANCH_TOPIC"
if [ -n "$PRD_TOPIC" ]; then
    if [ -n "$TOPIC" ]; then
        TOPIC="$TOPIC $PRD_TOPIC"
    else
        TOPIC="$PRD_TOPIC"
    fi
fi

if [ -z "$TOPIC" ]; then
    echo "$NO_TOPIC_LINE"
    exit 0
fi

if ! command -v engram >/dev/null; then
    echo "Related context: engram unavailable (not on PATH)."
    exit 0
fi

fail() {
    echo "Related context: engram unavailable (index or query failed)."
    exit 0
}

SELF=""
if [ "${#prds[@]}" -eq 1 ]; then
    SELF="$(git rev-parse --show-toplevel)/${prds[0]}"
fi

# Sets HITS to the rendered non-self rows of both scopes, repo first. A row is
# rank, score, path:start-end, heading (tab separated). A line directly after a
# surviving row is that row's body and is kept; a line directly after a dropped
# (self) row, or any other non-row line, is dropped.
query_pass() {
    local repo portfolio
    repo=$(engram query --scope repo "$1" -k 5) || fail
    portfolio=$(engram query --scope portfolio "$1" -k 5) || fail
    HITS=$(printf '%s\n' "$repo" "$portfolio" | SELF="$SELF" awk -F'\t' '
        $1 ~ /^[0-9]+$/ && $2 ~ /^[0-9]+\.[0-9][0-9][0-9][0-9]$/ && $3 ~ /^.+:[0-9]+-[0-9]+$/ {
            path = $3
            sub(/:[0-9]+-[0-9]+$/, "", path)
            keep_body = (path != ENVIRON["SELF"])
            if (keep_body) print $3 " — " $2
            after_row = 1
            next
        }
        {
            if (after_row && keep_body) print $0
            after_row = 0
        }
    ')
}

engram index >/dev/null || fail
query_pass "$TOPIC"

# widen once: query the single wip PRD's capability headings instead
if [ -z "$HITS" ] && [ "${#prds[@]}" -eq 1 ] && [ -r "${prds[0]}" ]; then
    WIDENED=$(awk '
        sub(/^### Capability:[[:space:]]*/, "") {
            sub(/[[:space:]]+$/, "")
            if ($0 != "") line = (line == "" ? $0 : line " " $0)
        }
        END { print line }
    ' "${prds[0]}")
    if [ -n "$WIDENED" ]; then
        TOPIC="$WIDENED"
        query_pass "$TOPIC"
    fi
fi

if [ -z "$HITS" ]; then
    echo "Related context: no prior art found."
    exit 0
fi

STALENESS=$(engram status --scope portfolio) || true
if [ -z "$STALENESS" ]; then
    STALENESS="unavailable"
fi
printf '%s\n' "$HITS" "Topic queried: \"$TOPIC\"" "Staleness: $STALENESS"
