#!/usr/bin/env bash
# Picks or adds the upstream remote of a fork.
# Usage: resolve-upstream-remote.sh [OWNER/REPO | GitHub URL]
# stdout: REMOTE=, URL=, REPO= (empty when not on github.com)
# Exit: 0 ok, 1 remote name taken or git failed, 2 bad argument, 3 cannot pick (lists remotes).
set -euo pipefail
# git's own statuses overlap with these: get-url exits 2 for a missing remote.
trap 'exit 1' ERR
shopt -s nocasematch

# Print the URL of remote $1. git's own message can hold userinfo
# (transfer.credentialsInUrl), so it is replaced.
url_of() {
  git remote get-url -- "$1" 2>/dev/null || {
    printf 'ERROR: git cannot read the URL of remote %s. To see why, run this in your own terminal: git remote get-url -- %q\n' "$1" "$1" >&2
    exit 1
  }
}

# Remove the userinfo part. Cuts up to the last "@", so a password that holds
# "@" or "/" cannot survive.
redact() {
  case "$1" in
    *://*@*) printf '%s\n' "${1%%://*}://${1##*@}" ;;
    # An "@" in a local path is not userinfo; anything else is cut, even if malformed.
    /* | ./* | ../* | "~"*) printf '%s\n' "$1" ;;
    *) printf '%s\n' "${1##*@}" ;;
  esac
}

# Print OWNER/REPO when $1 is the prefix pattern $2 followed by a valid slug.
slug_of() {
  local pattern="^$2([A-Za-z0-9][A-Za-z0-9-]*)/([A-Za-z0-9._-]+)/?\$" repo last
  [[ $1 =~ $pattern ]] || return 0
  # OWNER and REPO are the last two groups, however many the prefix has.
  last=$((${#BASH_REMATCH[@]} - 1))
  repo="${BASH_REMATCH[last]}"
  repo="${repo%.[Gg][Ii][Tt]}"
  [ -z "$repo" ] || printf '%s\n' "${BASH_REMATCH[last - 1]}/$repo"
}

# Prefixes of a github.com remote URL.
github='((https|ssh)://([^/]*@)?github\.com/|([^/:]*@)?github\.com:)'

report() {
  printf 'REMOTE=%s\nURL=%s\nREPO=%s\n' "$1" "$2" "$3"
}

if [ $# -gt 1 ]; then
  # The arguments are not echoed: any of them may hold userinfo.
  echo "ERROR: expected at most one argument" >&2
  exit 2
fi

if [ $# -gt 0 ]; then
  wanted="$(slug_of "$1" '(https://github\.com/)?')"
  if [ -z "$wanted" ]; then
    # No local-path exemption here: the argument is not a configured remote.
    printf 'ERROR: not a GitHub owner/repo: %s\n' "${1##*@}" >&2
    exit 2
  fi
  owner="${wanted%/*}"
  taken=""
  remotes="$(git remote)"
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    # Read in the main shell, so that a failing get-url ends the script.
    raw="$(url_of "$name")"
    slug="$(slug_of "$raw" "$github")"
    if [[ $slug == "$wanted" ]]; then
      report "$name" "$(redact "$raw")" "$slug"
      exit 0
    fi
    # "[" stays case-sensitive despite nocasematch, as remote names are.
    [ "$name" != "$owner" ] || taken=1
  done <<<"$remotes"
  if [ -n "$taken" ]; then
    echo "ERROR: remote $owner exists and points elsewhere" >&2
    exit 1
  fi
  url="https://github.com/$wanted.git"
  git remote add -- "$owner" "$url"
  report "$owner" "$url" "$wanted"
  exit 0
fi

listing=""
picked=""
others=0
remotes="$(git remote)"
while IFS= read -r name; do
  [ -n "$name" ] || continue
  raw="$(url_of "$name")"
  url="$(redact "$raw")"
  listing+="$name $url"$'\n'
  if [ "$name" != origin ]; then
    picked="$name"
    picked_url="$url"
    picked_slug="$(slug_of "$raw" "$github")"
    others=$((others + 1))
  fi
done <<<"$remotes"
if [ "$others" -ne 1 ]; then
  printf '%s' "$listing"
  exit 3
fi
report "$picked" "$picked_url" "$picked_slug"
