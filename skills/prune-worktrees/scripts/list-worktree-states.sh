#!/usr/bin/env bash
# Print one TSV row per git worktree with its prune state.
# Usage: list-worktree-states.sh [--base <branch>] [--stale-days <n>] [--orphans]
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../lib" && pwd)/resolve-base.sh"

validate_stale_days() {
  case "$1" in
    ''|*[!0-9]*)
      echo "list-worktree-states: --stale-days value must be a non-negative integer: '$1'" >&2
      exit 2
      ;;
  esac
}

base=""
orphans=no
stale_days="${GIT_FERRY_WORKTREE_STALE_DAYS:-14}"
while [ $# -gt 0 ]; do
  case "$1" in
    --base)
      [ $# -ge 2 ] || { echo "list-worktree-states: --base requires a value" >&2; exit 2; }
      base="$2"; shift 2 ;;
    --stale-days)
      [ $# -ge 2 ] || { echo "list-worktree-states: --stale-days requires a value" >&2; exit 2; }
      stale_days="$2"; shift 2 ;;
    --orphans) orphans=yes; shift ;;
    *) echo "list-worktree-states: unknown argument: $1" >&2; exit 2 ;;
  esac
done
validate_stale_days "$stale_days"

if ! porcelain="$(git worktree list --porcelain)"; then
  echo "list-worktree-states: not a git repository (git worktree list failed)" >&2
  exit 1
fi

[ -n "$base" ] || base="$(resolve_base_branch)"

# Resolve the base to a verified commit, once, the first time anything
# actually needs ancestry against it: a bare short name can be a dangling
# tier-5 fallback ("master" on a repo with neither a local nor a
# remote-tracking branch of that name), and every ancestry check must
# compare against an actual commit, not a short name that could also match a
# same-named tag. Lazy so a repo whose only worktree is the primary one (no
# ancestry needed at all) is unaffected by a base that does not resolve.
base_ref=""
resolve_and_verify_base_ref() {
  [ -n "$base_ref" ] && return 0
  base_ref="$(git rev-parse --verify -q "refs/heads/$base" 2>/dev/null)" \
    || base_ref="$(git rev-parse --verify -q "refs/remotes/origin/$base" 2>/dev/null)" \
    || { echo "list-worktree-states: base branch '$base' does not resolve" >&2; exit 1; }
}

# --orphans: local branches merged into base that no worktree has checked out.
if [ "$orphans" = yes ]; then
  resolve_and_verify_base_ref
  checked_out=$'\n'
  while IFS= read -r line; do
    case "$line" in
      "branch refs/heads/"*) checked_out+="${line#branch }"$'\n' ;;
    esac
  done <<< "$porcelain"

  base_full_ref="refs/heads/$base"
  printf 'branch\tlast_commit_date\n'
  while IFS= read -r ref; do
    name="${ref#refs/heads/}"
    [ "$ref" != "$base_full_ref" ] || continue
    [[ "$checked_out" != *$'\n'"$ref"$'\n'* ]] || continue
    printf '%s\t%s\n' "$name" "$(git log -1 --format=%cI "$ref")"
  done < <(git for-each-ref --format='%(refname)' --merged "$base_ref" refs/heads/)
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
# primary (yes/no), prunable (yes/no), the worktree's HEAD commit object id.
classify() {
  local path="$1" branch="$2" primary="$3" prunable="$4" head_sha="$5"
  local label="${branch:-(detached)}" tip="${head_sha:-HEAD}"
  local dirty=no date epoch status_out counts ahead behind

  if [ "$prunable" = yes ]; then
    emit "$path" "$label" prunable "" "" "" "" directory-missing
    return
  fi

  if ! status_out="$(git -C "$path" status --porcelain --untracked-files=all)"; then
    echo "list-worktree-states: git status failed for $path" >&2
    exit 1
  fi
  [ -z "$status_out" ] || dirty=yes
  read -r date epoch <<< "$(git -C "$path" log -1 --format='%cI %ct' "$tip")"

  if [ "$primary" = yes ]; then
    emit "$path" "$label" main "" "" "$dirty" "$date" primary-worktree
    return
  fi
  if [ -z "$branch" ]; then
    emit "$path" "$label" detached "" "" "$dirty" "$date" detached-head
    return
  fi

  resolve_and_verify_base_ref
  counts="$(git rev-list --left-right --count "$base_ref...$tip")"
  behind="${counts%%[[:space:]]*}"
  ahead="${counts##*[[:space:]]}"

  if [ "$dirty" = yes ]; then
    emit "$path" "$label" dirty "$ahead" "$behind" "$dirty" "$date" uncommitted-changes
    return
  fi
  if [ "$ahead" -eq 0 ] && git merge-base --is-ancestor "$tip" "$base_ref"; then
    emit "$path" "$label" merged "$ahead" "$behind" "$dirty" "$date" merged-into-base
    return
  fi
  if [ "$merge_tree" = yes ] && ! git merge-tree --write-tree "$base_ref" "$tip" >/dev/null 2>&1; then
    emit "$path" "$label" conflict "$ahead" "$behind" "$dirty" "$date" predicted-conflict
    return
  fi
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

path="" branch="" head_sha="" prunable=no primary=yes
while IFS= read -r line || [ -n "$path" ]; do
  case "$line" in
    "worktree "*) path="${line#worktree }" ;;
    "HEAD "*) head_sha="${line#HEAD }" ;;
    "branch "*) branch="${line#branch refs/heads/}" ;;
    prunable*) prunable=yes ;;
    "")
      if [ -n "$path" ]; then
        classify "$path" "$branch" "$primary" "$prunable" "$head_sha"
        primary=no
      fi
      path="" branch="" head_sha="" prunable=no
      ;;
  esac
done <<< "$porcelain"
