#!/bin/bash
# Related-context topic construction: derive a search topic from the feature
# branch name and/or a single wip PRD. No engram calls, no filtering.

set -e

# shellcheck disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../lib" && pwd)/resolve-base.sh"

NO_TOPIC_LINE="Related context: no topic (no feature branch and no single wip PRD)."

BASE=""
if [ "$1" = "--base" ]; then
    BASE="$2"
fi
if [ -z "$BASE" ]; then
    BASE=$(resolve_base_branch)
fi

# Branch fragment: empty on detached HEAD or when on the base branch.
# Strip the prefix before the first slash, then dashes/underscores to spaces.
BRANCH_TOPIC=""
CURRENT=$(git branch --show-current)
if [ -n "$CURRENT" ] && [ "$CURRENT" != "$BASE" ]; then
    BRANCH_TOPIC="${CURRENT#*/}"
    BRANCH_TOPIC=$(printf '%s' "$BRANCH_TOPIC" | tr '_-' '  ')
fi

# PRD fragment: only when exactly one wip PRD exists. Prefer its Problem
# Statement paragraph; fall back to its title.
PRD_TOPIC=""
WIP_DIR="docs/dev/project-management/prds/wip"
shopt -s nullglob
prds=("$WIP_DIR"/*.md)
if [ "${#prds[@]}" -eq 1 ]; then
    f="${prds[0]}"
    PRD_TOPIC=$(awk '
        /^###[[:space:]]*Problem Statement[[:space:]]*$/ { found = 1; next }
        !found { next }
        /^[[:space:]]*$/ { if (line != "") exit; next }
        /^#/ { exit }
        { line = (line == "" ? $0 : line " " $0) }
        END { print line }
    ' "$f")
    PRD_TOPIC=$(printf '%s' "$PRD_TOPIC" | tr -s '[:space:]' ' ' | sed -e 's/^ //' -e 's/ $//')
    if [ -z "$PRD_TOPIC" ]; then
        PRD_TOPIC=$(grep -m1 '^# ' "$f" | sed 's/^#[[:space:]]*//')
    fi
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
else
    echo "$TOPIC"
fi