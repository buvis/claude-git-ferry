#!/usr/bin/env bash
# Print one TSV row per git worktree with its prune state.
# Usage: list-worktree-states.sh [--base <branch>] [--stale-days <n>] [--orphans]
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../lib" && pwd)/resolve-base.sh"

base=""
orphans=no
stale_days="${GIT_FERRY_WORKTREE_STALE_DAYS:-14}"
while [ $# -gt 0 ]; do
  case "$1" in
    --base) base="$2"; shift 2 ;;
    --stale-days) stale_days="$2"; shift 2 ;;
    --orphans) orphans=yes; shift ;;
    *) echo "list-worktree-states: unknown argument: $1" >&2; exit 2 ;;
  esac
done

if ! porcelain="$(git worktree list --porcelain)"; then
  echo "list-worktree-states: not a git repository (git worktree list failed)" >&2
  exit 1
fi

[ -n "$base" ] || base="$(resolve_base_branch)"

# --orphans: local branches merged into base that no worktree has checked out.
if [ "$orphans" = yes ]; then
  checked_out=$'\n'
  while IFS= read -r line; do
    case "$line" in
      "branch refs/heads/"*) checked_out+="${line#branch refs/heads/}"$'\n' ;;
    esac
  done <<< "$porcelain"

  printf 'branch\tlast_commit_date\n'
  while IFS= read -r name; do
    [ -n "$name" ] && [ "$name" != "$base" ] || continue
    [[ "$checked_out" != *$'\n'"$name"$'\n'* ]] || continue
    git merge-base --is-ancestor "refs/heads/$name" "$base" || continue
    printf '%s\t%s\n' "$name" "$(git log -1 --format=%cI "refs/heads/$name")"
  done < <(git for-each-ref --format='%(refname:short)' refs/heads/)
  exit 0
fi

# Conflict prediction needs git merge-tree --write-tree (git 2.38+).
merge_tree=yes
version="$(git --version | awk '{print $3}')"
major="${version%%.*}"
minor="${version#*.}"
minor="${minor%%.*}"
if [ "$major" -lt 2 ] || { [ "$major" -eq 2 ] && [ "$minor" -lt 38 ]; }; then
  merge_tree=no
fi
[ -z "${GIT_FERRY_FORCE_NO_MERGE_TREE:-}" ] || merge_tree=no

now="$(date +%s)"

emit() {
  local gc_safe=no
  [ "$3" = merged ] && gc_safe=yes
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" "$5" "$6" "$7" "$gc_safe" "$8"
}

# Classify one porcelain record: path, short branch (empty if detached),
# primary (yes/no), prunable (yes/no).
classify() {
  local path="$1" branch="$2" primary="$3" prunable="$4"
  local label="${branch:-(detached)}" tip="${branch:-HEAD}"
  local dirty=no date epoch counts ahead behind

  if [ "$prunable" = yes ]; then
    emit "$path" "$label" prunable "" "" "" "" directory-missing
    return
  fi

  [ -z "$(git -C "$path" status --porcelain)" ] || dirty=yes
  date="$(git -C "$path" log -1 --format=%cI "$tip")"

  if [ "$primary" = yes ]; then
    emit "$path" "$label" main "" "" "$dirty" "$date" primary-worktree
    return
  fi
  if [ -z "$branch" ]; then
    emit "$path" "$label" detached "" "" "$dirty" "$date" detached-head
    return
  fi

  counts="$(git rev-list --left-right --count "$base...$tip")"
  behind="${counts%%[[:space:]]*}"
  ahead="${counts##*[[:space:]]}"

  if [ "$dirty" = yes ]; then
    emit "$path" "$label" dirty "$ahead" "$behind" "$dirty" "$date" uncommitted-changes
    return
  fi
  if [ "$ahead" -eq 0 ] && git merge-base --is-ancestor "$tip" "$base"; then
    emit "$path" "$label" merged "$ahead" "$behind" "$dirty" "$date" merged-into-base
    return
  fi
  if [ "$merge_tree" = yes ] && ! git merge-tree --write-tree "$base" "$tip" >/dev/null 2>&1; then
    emit "$path" "$label" conflict "$ahead" "$behind" "$dirty" "$date" predicted-conflict
    return
  fi
  epoch="$(git -C "$path" log -1 --format=%ct "$tip")"
  if [ "$epoch" -lt $(( now - stale_days * 86400 )) ]; then
    emit "$path" "$label" stale "$ahead" "$behind" "$dirty" "$date" unmerged-commits-stale
    return
  fi
  if [ "$merge_tree" = yes ]; then
    emit "$path" "$label" merge-ready "$ahead" "$behind" "$dirty" "$date" unmerged-commits
  else
    emit "$path" "$label" merge-ready "$ahead" "$behind" "$dirty" "$date" conflict-prediction-unavailable
  fi
}

printf 'path\tbranch\tstate\tahead\tbehind\tdirty\tlast_commit_date\tgc_safe\treason\n'

path="" branch="" prunable=no primary=yes
while IFS= read -r line || [ -n "$path" ]; do
  case "$line" in
    "worktree "*) path="${line#worktree }" ;;
    "branch "*) branch="${line#branch refs/heads/}" ;;
    prunable*) prunable=yes ;;
    "")
      if [ -n "$path" ]; then
        classify "$path" "$branch" "$primary" "$prunable"
        primary=no
      fi
      path="" branch="" prunable=no
      ;;
  esac
done <<< "$porcelain"
