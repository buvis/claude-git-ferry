#!/usr/bin/env bats
# skills/catchup-upstream/scripts/resolve-upstream-remote.sh: picks or adds
# the upstream remote of a fork and never prints the userinfo part of a URL.

load helpers/common

SCRIPT="$BATS_TEST_DIRNAME/../skills/catchup-upstream/scripts/resolve-upstream-remote.sh"

# Keep the developer's url.insteadOf rules away from the fixture URLs.
export GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_SYSTEM=/dev/null

# URLs with a userinfo part are assembled here so no literal one is tracked.
CRED="FAKE-CRED-MARKER"
AT="@"

# Run the script in the cwd; $output holds stdout, $err holds stderr.
resolve() {
  run bash -c 'bash "$0" "$@" 2>stderr.txt' "$SCRIPT" "$@"
  err="$(<stderr.txt)"
}

has_line() {
  printf '%s\n' "$output" | grep -qxF -- "$1"
}

no_marker() {
  case "$output$err" in
    *"$CRED"*) return 1 ;;
  esac
}

assert_result() {
  [ "$status" -eq 0 ]
  [ "${#lines[@]}" -eq 3 ]
  has_line "REMOTE=$1"
  has_line "URL=$2"
  has_line "REPO=$3"
}

@test "resolve-upstream-remote: an owner with shell syntax is refused and no remote is added" {
  mkdir canary
  real_git="$(command -v git)"
  make_stub_path
  printf '#!/bin/sh\necho "$@" >>"%s"\nexec "%s" "$@"\n' \
    "$TEST_TEMP_DIR/git-calls" "$real_git" >"$STUB_BIN/git"
  chmod +x "$STUB_BIN/git"

  for arg in 'x;touch canary/y' '$(touch canary/y)/tool' \
    'acme/tool;touch canary/y' 'ac_me/tool' 'acme' 'acme/tool/extra' '' \
    'https://gitlab.com/acme/tool' 'https://github.com.example.org/acme/tool' \
    'acme/.git'; do
    resolve "$arg"
    [ "$status" -eq 2 ]
    [ -z "$output" ]
    [ "$err" = "ERROR: not a GitHub owner/repo: $arg" ]
  done

  resolve "https://someone:${CRED}${AT}github.com/acme/tool"
  [ "$status" -eq 2 ]
  printf '%s\n' "$err" | grep -qF 'ERROR: not a GitHub owner/repo: '
  no_marker

  # Malformed URLs must not leak either.
  for arg in "https:/someone:${CRED}${AT}github.com/acme/tool" \
    "someone:pa/${CRED}${AT}github.com:acme/tool" \
    "//someone:${CRED}${AT}github.com/acme/tool" \
    "~someone:${CRED}${AT}github.com/acme/tool"; do
    resolve "$arg"
    [ "$status" -eq 2 ]
    no_marker
  done

  [ ! -e git-calls ]
  [ -z "$(ls -A canary)" ]
  [ -z "$("$real_git" remote)" ]
}

@test "resolve-upstream-remote: a valid owner/repo adds a remote named after the owner" {
  # Near misses: none of these is github.com/acme/tool.
  git remote add longer https://github.com/acme/tool-extra.git
  git remote add shorter https://github.com/acme/too.git
  git remote add suffix https://github.com/not-acme/tool.git
  git remote add elsewhere https://gitlab.com/acme/tool.git
  git remote add lookalike https://github.com.example.org/acme/tool.git

  resolve acme/tool
  assert_result acme https://github.com/acme/tool.git acme/tool
  [ "$(git remote get-url acme)" = "https://github.com/acme/tool.git" ]

  resolve https://github.com/Other-Org/my.lib_x.git/
  assert_result Other-Org https://github.com/Other-Org/my.lib_x.git Other-Org/my.lib_x
  [ "$(git remote get-url Other-Org)" = "https://github.com/Other-Org/my.lib_x.git" ]

  # A remote with the owner's name that points elsewhere is an error.
  git remote add taken https://github.com/taken/different.git
  before="$(git remote -v)"
  resolve taken/tool
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  [ "$err" = "ERROR: remote taken exists and points elsewhere" ]
  [ "$(git remote -v)" = "$before" ]
}

@test "resolve-upstream-remote: a remote that already points at the repo is reused" {
  git remote add origin https://github.com/me/tool.git
  git remote add acme https://github.com/acme/unrelated.git
  git remote add up "git${AT}github.com:acme/tool.git"
  git remote add zed-mirror https://github.com/Zed/Lib
  before="$(git remote -v)"

  # A match wins even though a remote named after the owner points elsewhere.
  resolve https://github.com/acme/tool
  [ "$status" -eq 0 ]
  [ "${#lines[@]}" -eq 3 ]
  has_line "REMOTE=up"
  has_line "REPO=acme/tool"
  # The scp form may be printed with or without its "git" user.
  printf '%s\n' "$output" | grep -qxE 'URL=(git@)?github\.com:acme/tool\.git'
  [ "$(git remote -v)" = "$before" ]

  # Case and a final .git do not matter.
  resolve zed/lib.git
  [ "$status" -eq 0 ]
  has_line "REMOTE=zed-mirror"
  has_line "URL=https://github.com/Zed/Lib"
  printf '%s\n' "$output" | grep -qixF 'REPO=zed/lib'
  [ "$(git remote -v)" = "$before" ]

  git remote add secure "ssh://git${AT}github.com/sec/tool.git"
  resolve sec/tool
  assert_result secure ssh://github.com/sec/tool.git sec/tool

  # An "@" in the path does not turn another host into github.com.
  git remote add trap "https://other.host/x${AT}github.com/trap/tool"
  resolve trap/tool
  [ "$status" -eq 1 ]
  [ "$err" = "ERROR: remote trap exists and points elsewhere" ]

  # git reads this as host "other.host", not github.com.
  git remote add colon "other.host:x${AT}github.com:colon/tool"
  resolve colon/tool
  [ "$status" -eq 1 ]
  [ "$err" = "ERROR: remote colon exists and points elsewhere" ]
}

@test "resolve-upstream-remote: the userinfo part of a remote URL is never printed" {
  git remote add up "https://someone:${CRED}${AT}github.com/acme/tool.git"

  resolve
  assert_result up https://github.com/acme/tool.git acme/tool
  no_marker

  resolve acme/tool
  assert_result up https://github.com/acme/tool.git acme/tool
  no_marker

  resolve other/thing
  assert_result other https://github.com/other/thing.git other/thing
  no_marker

  # Token-only userinfo, listed together with the other remotes.
  git remote add taken "https://${CRED}${AT}gitlab.com/x/y.git"
  resolve
  [ "$status" -eq 3 ]
  has_line "up https://github.com/acme/tool.git"
  has_line "taken https://gitlab.com/x/y.git"
  no_marker

  # The error path must not leak either.
  resolve taken/tool
  [ "$status" -eq 1 ]
  [ "$err" = "ERROR: remote taken exists and points elsewhere" ]
  no_marker
}

@test "resolve-upstream-remote: git's warning about credentials in a URL does not print a token" {
  # git hides the password there but prints the user, and GitHub takes a token
  # as the user.
  git remote add up "https://${CRED}:x-oauth-basic${AT}github.com/acme/tool.git"
  git config transfer.credentialsInUrl warn

  for arg in '' acme/tool; do
    resolve ${arg:+"$arg"}
    assert_result up https://github.com/acme/tool.git acme/tool
    [ -z "$err" ]
  done

  git config transfer.credentialsInUrl die
  for arg in '' acme/tool new/tool; do
    resolve ${arg:+"$arg"}
    [ "$status" -eq 1 ]
    [ -z "$output" ]
    [ "$err" = 'ERROR: git cannot read the URL of remote up. To see why, run this in your own terminal: git remote get-url -- up' ]
  done
}

@test "resolve-upstream-remote: with no argument and one non-origin remote, that remote is used" {
  # No remote at all, then only origin: nothing to pick.
  resolve
  [ "$status" -eq 3 ]
  [ -z "$output" ]
  git remote add origin https://github.com/me/tool.git
  resolve
  [ "$status" -eq 3 ]
  [ "$output" = "origin https://github.com/me/tool.git" ]

  git remote add up https://github.com/acme/tool.git
  resolve
  assert_result up https://github.com/acme/tool.git acme/tool

  # A name that only starts with "origin" is not origin; not on github.com.
  git remote remove up
  git remote add origin-source https://gitlab.com/group/lib.git
  resolve
  assert_result origin-source https://gitlab.com/group/lib.git ""
  [ "$(git remote | wc -l)" -eq 2 ]
}

@test "resolve-upstream-remote: with no argument and two non-origin remotes, exit 3 lists both" {
  git remote add origin https://github.com/me/tool.git
  git remote add up https://github.com/acme/tool.git
  git remote add other https://gitlab.com/x/y.git
  before="$(git remote -v)"

  resolve
  [ "$status" -eq 3 ]
  has_line "up https://github.com/acme/tool.git"
  has_line "other https://gitlab.com/x/y.git"
  [ "$(printf '%s\n' "$output" | grep -c '^REMOTE=')" -eq 0 ]
  [ "$(git remote -v)" = "$before" ]

  git remote add third https://github.com/third/tool.git
  resolve
  [ "$status" -eq 3 ]
  has_line "up https://github.com/acme/tool.git"
  has_line "other https://gitlab.com/x/y.git"
  has_line "third https://github.com/third/tool.git"

  # An "@" in a local path is not userinfo, so the path is listed unchanged.
  for path in /srv/a@b/tool ./a@b/tool ../a@b/tool '~a@b/tool'; do
    git remote add local "$path"
    resolve
    [ "$status" -eq 3 ]
    has_line "local $path"
    git remote remove local
  done
}

# Put a git on PATH that records each call in git-calls, then runs the real git.
log_git_calls() {
  real_git="$(command -v git)"
  make_stub_path
  printf '#!/bin/sh\necho "$@" >>"%s"\nexec "%s" "$@"\n' \
    "$TEST_TEMP_DIR/git-calls" "$real_git" >"$STUB_BIN/git"
  chmod +x "$STUB_BIN/git"
}

# Put a git on PATH whose "remote get-url" fails for the remote named $1
# (every remote if $1 is empty). It prints a URL with userinfo before failing
# with 2: git's status for a missing remote, the script's for a bad argument.
break_get_url() {
  real_git="$(command -v git)"
  make_stub_path
  cat >"$STUB_BIN/git" <<STUB
#!/bin/sh
case " \$* " in
  *" remote get-url "*"$1 "*)
    echo "https://someone:${CRED}${AT}github.com/acme/tool.git"
    echo "fatal: https://someone:${CRED}${AT}github.com/acme/tool.git" >&2
    exit 2 ;;
esac
exec "$real_git" "\$@"
STUB
  chmod +x "$STUB_BIN/git"
}

assert_failed_without_result() {
  [ "$status" -eq 1 ]
  [ "$(printf '%s\n' "$output" | grep -cE '^(REMOTE|URL|REPO)=')" -eq 0 ]
  no_marker
}

assert_refused() {
  resolve "$@"
  [ "$status" -eq 2 ]
  [ -z "$output" ]
  [ -n "$err" ]
  no_marker
}

@test "resolve-upstream-remote: an owner that starts with a hyphen is refused before git runs" {
  log_git_calls

  for arg in '--all/x' '-x/tool' '-/tool' 'https://github.com/--all/x' \
    'https://github.com/-x/tool.git'; do
    resolve "$arg"
    [ "$status" -eq 2 ]
    [ -z "$output" ]
    [ "$err" = "ERROR: not a GitHub owner/repo: $arg" ]
  done

  [ ! -e git-calls ]
  [ -z "$("$real_git" remote)" ]
}

@test "resolve-upstream-remote: an owner with a hyphen after its first character is accepted" {
  # The first call runs in a repository without remotes.
  [ -z "$(git remote)" ]
  resolve my-org/tool
  assert_result my-org https://github.com/my-org/tool.git my-org/tool

  resolve https://github.com/x-/lib
  assert_result x- https://github.com/x-/lib.git x-/lib
  [ "$(git remote get-url x-)" = "https://github.com/x-/lib.git" ]
}

@test "resolve-upstream-remote: a failing get-url with no argument fails and prints no result" {
  git remote add up "https://someone:${CRED}${AT}github.com/acme/tool.git"
  break_get_url ""

  resolve
  assert_failed_without_result

  # origin plus a single candidate with another name and host.
  "$real_git" remote rename up mirror
  "$real_git" remote add origin https://github.com/me/tool.git
  "$real_git" remote set-url mirror https://gitlab.com/group/lib.git
  resolve
  assert_failed_without_result
}

@test "resolve-upstream-remote: a failing get-url with an argument fails and prints no result" {
  break_get_url ""

  # A remote that would match is already there.
  "$real_git" remote add up "https://someone:${CRED}${AT}github.com/other/thing.git"
  resolve other/thing
  assert_failed_without_result
}

@test "resolve-upstream-remote: one unreadable remote fails the run even if a later one matches" {
  git remote add aaa https://github.com/me/unrelated.git
  git remote add up https://github.com/acme/tool.git
  break_get_url aaa

  resolve acme/tool
  assert_failed_without_result
}

@test "resolve-upstream-remote: a git failure exits 1, never with the status of a bad argument" {
  # A key in the global config makes git list a remote that the repo lacks;
  # get-url then exits 2.
  printf '[remote "ghost"]\n\tprune = true\n' >global-config
  export GIT_CONFIG_GLOBAL="$TEST_TEMP_DIR/global-config"
  git remote add up https://github.com/acme/tool.git
  run git remote get-url -- ghost
  [ "$status" -eq 2 ]

  resolve
  assert_failed_without_result
  [ -n "$err" ]
  resolve acme/tool
  assert_failed_without_result
  [ -n "$err" ]
  export GIT_CONFIG_GLOBAL=/dev/null

  # git cannot write the new remote to a locked config.
  touch .git/config.lock
  resolve other/thing
  assert_failed_without_result
  [ -n "$err" ]
  rm .git/config.lock

  # Outside a repository git exits 128.
  mv .git not-a-repo
  resolve
  assert_failed_without_result
  resolve acme/tool
  assert_failed_without_result
}

@test "resolve-upstream-remote: an existing remote whose name starts with a hyphen is reported by that name" {
  git remote add -- --all https://github.com/acme/tool.git

  resolve
  assert_result --all https://github.com/acme/tool.git acme/tool
  resolve acme/tool
  assert_result --all https://github.com/acme/tool.git acme/tool
}

@test "resolve-upstream-remote: a URL that shows github.com only after redaction has no REPO" {
  git remote add trap "https://other.host/x${AT}github.com/trap/tool"

  resolve
  assert_result trap https://github.com/trap/tool ""
}

@test "resolve-upstream-remote: more than one argument is refused before git runs" {
  log_git_calls

  assert_refused acme/tool extra
  assert_refused acme/tool other/thing
  assert_refused acme/tool ''
  assert_refused '' acme/tool
  assert_refused acme/tool b/c d/e
  assert_refused acme/tool "https://someone:${CRED}${AT}github.com/a/b"
  assert_refused "https://someone:${CRED}${AT}github.com/a/b" extra

  [ ! -e git-calls ]
  [ -z "$("$real_git" remote)" ]
}
