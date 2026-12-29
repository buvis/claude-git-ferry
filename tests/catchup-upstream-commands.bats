#!/usr/bin/env bats
# Runs the git blocks of skills/catchup-upstream/SKILL.md as documented, in
# order, in a fork whose remotes are reached through a fake ssh.

load helpers/common

SKILL="$BATS_TEST_DIRNAME/../skills/catchup-upstream/SKILL.md"

# Keep the developer's git config (insteadOf rules, hooks) out of the fixture.
export GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_SYSTEM=/dev/null

# URLs with a userinfo part are assembled here so no literal one is tracked.
CRED="FAKE-CRED-MARKER"
AT="@"

# Make the cwd a fork of acme/tool, one commit behind its default branch
# "trunk", with the upstream remote named $1. Both remote URLs hold a token.
make_fork() {
  mkdir -p remotes/me remotes/acme
  git clone -q --bare . remotes/me/tool.git
  git clone -q --bare . remotes/acme/tool.git
  git -C remotes/acme/tool.git branch -M trunk
  add_commit acme trunk

  # git calls it as: ssh-stub HOST "git-upload-pack '/OWNER/REPO.git'"
  # A command that starts with $REFUSE fails, with HOST in the error. That stands
  # in for git's "could not read Password for 'https://TOKEN@HOST'".
  cat >ssh-stub <<'STUB'
#!/bin/sh
case "$2" in
  "${REFUSE:-nothing}"*) echo "$1: Permission denied" >&2; exit 255 ;;
esac
eval "set -- $2"
exec git "${1#git-}" "$TEST_TEMP_DIR/remotes$2"
STUB
  chmod +x ssh-stub
  export GIT_SSH_COMMAND="$TEST_TEMP_DIR/ssh-stub" GIT_SSH_VARIANT=simple

  git remote add origin "ssh://${CRED}:x${AT}github.com/me/tool.git"
  git remote add -- "$1" "ssh://${CRED}:x${AT}github.com/acme/tool.git"
  git fetch -q origin
  # With this setting git also warns, and the warning holds the user part.
  git config transfer.credentialsInUrl warn
}

# Give branch $2 of the repo of owner $1 a commit that adds a file named $1.
add_commit() {
  blob="$(echo "$1" | git hash-object -w --stdin)"
  tree="$(printf '100644 blob %s\t%s\n' "$blob" "$1" | git mktree)"
  git push -q "remotes/$1/tool.git" \
    "$(git commit-tree -p HEAD -m "$1" "$tree"):refs/heads/$2"
}

# Print the skill's bash blocks that run git, for the upstream remote $1. Each
# block ends with the RS character.
documented_blocks() {
  awk '
    /^```bash$/ { on = 1; block = ""; next }
    /^```$/ { if (on && block ~ /^git /) printf "%s\036", block; on = 0 }
    on { block = block $0 "\n" }
  ' "$SKILL" |
    sed "s/<remote>/$1/g; s/<branch>/trunk/g; s/<current-branch>/$(git branch --show-current)/g"
}

# Run each block as one call. $transcript holds what an agent would see, $failed
# the blocks that failed.
run_documented() {
  transcript=""
  failed=""
  while IFS= read -r -d $'\036' block; do
    run bash -c "$block" </dev/null
    transcript+="$block$output"$'\n'
    [ "$status" -eq 0 ] || failed+="$block"
  done < <(documented_blocks "$1")
  printf '%s' "$transcript"
}

# Unlike a bare [[ ]], a failing call ends the test on bash 3.2 too.
contains() {
  case "$1" in
    *"$2"*) ;;
    *) return 1 ;;
  esac
}

no_marker() {
  case "$transcript" in
    *"$CRED"*) return 1 ;;
  esac
}

# The new upstream commit was listed and merged for remote $1, its change was
# not taken, and origin has the result.
assert_synced() {
  printf '%s\n' "$transcript" | grep -qxF $'ref: refs/heads/trunk\tHEAD'
  printf '%s\n' "$transcript" | grep -qE '^[0-9a-f]+ acme$'
  # The last documented command counts the commits still missing.
  [ "$output" = "0" ]
  [ "$(git rev-list --count "HEAD..refs/remotes/$1/trunk")" -eq 0 ]
  [ "$(git rev-parse HEAD)" = "$(git -C remotes/me/tool.git rev-parse "$(git branch --show-current)")" ]
  [ ! -e acme ]
}

@test "catchup-upstream: the documented git commands never print a token held in a remote URL" {
  make_fork up

  run_documented up
  [ -z "$failed" ]
  no_marker
  assert_synced up
}

@test "catchup-upstream: a remote that refuses the login does not make the documented git commands print its token" {
  make_fork up
  # An earlier sync, so that each block gets as far as its remote.
  run_documented up

  export REFUSE=git-upload-pack
  run git ls-remote up
  contains "$output" "$CRED"
  run_documented up
  no_marker
  contains "$failed" "git ls-remote "
  contains "$failed" "git fetch "

  export REFUSE=git-receive-pack
  run_documented up
  no_marker
  contains "$failed" "git push "
}

@test "catchup-upstream: the documented cherry-pick of a change that the fork already has does not print a token" {
  make_fork up
  git fetch -q up 2>/dev/null
  # git prints a status for the empty pick, and with it a warning about the URL
  # of the tracked remote.
  git branch -q --set-upstream-to=origin/master 2>/dev/null
  git cherry-pick refs/remotes/up/trunk
  run git cherry-pick refs/remotes/up/trunk
  contains "$output" "$CRED"
  git cherry-pick --abort

  pick="$(sed -n 's/^1\. Try `\(git [^`]*\) <hash>`.*/\1/p' "$SKILL")"
  [ -n "$pick" ]
  run bash -c "$pick refs/remotes/up/trunk"
  # The pick itself ran and was empty; a usage error would leave no such head.
  [ "$status" -ne 0 ]
  [ "$(git rev-parse CHERRY_PICK_HEAD)" = "$(git rev-parse refs/remotes/up/trunk)" ]
  transcript="$output"
  no_marker
}

@test "catchup-upstream: a failed fetch fails its documented block, so an empty log is not taken for caught up" {
  make_fork up
  # An earlier sync leaves a merged up/trunk behind; then upstream moves on.
  run_documented up
  add_commit acme trunk
  export REFUSE=git-upload-pack

  run_documented up
  contains "$failed" "git fetch -- 'up'"
}

@test "catchup-upstream: a rejected push stays visible and the documented git commands leave origin as it is" {
  make_fork up
  add_commit me master
  origin_tip="$(git -C remotes/me/tool.git rev-parse master)"

  run_documented up
  contains "$transcript" "[rejected]"
  # Only the push block failed.
  contains "$failed" "git push "
  [ "$(printf '%s' "$failed" | grep -c '^git ')" -eq 1 ]
  [ "$(git -C remotes/me/tool.git rev-parse master)" = "$origin_tip" ]
  # The local sync merge is kept too.
  [ "$(git rev-parse 'HEAD^2')" = "$(git rev-parse refs/remotes/up/trunk)" ]
  no_marker

  # The next sync finds nothing new, but counts the merge and the upstream
  # commit as not pushed. The branch tracks no remote here.
  run_documented up
  contains "$transcript" "git rev-list --count 'refs/remotes/origin/master..HEAD'"$'\n2\n'
}

@test "catchup-upstream: an upstream tag named like the tracking branch does not hide new commits" {
  make_fork up
  git -C remotes/acme/tool.git update-ref refs/tags/up/trunk "$(git rev-parse HEAD)"

  run_documented up
  git rev-parse -q --verify refs/tags/up/trunk
  [ -z "$failed" ]
  assert_synced up
}

@test "catchup-upstream: the documented git commands quote the names of the remote and the current branch, and never read one as an option" {
  # The skill refuses a dollar sign before this; the quoting is the second guard.
  # Not "--all": without its "--", "git fetch --all" would call itself forever.
  make_fork '--no-tags$x'
  git checkout -q -b 'work$y'
  git push -q origin 'work$y' 2>/dev/null

  run_documented '--no-tags$x'
  [ -z "$failed" ]
  assert_synced '--no-tags$x'
  [ "$(git log -1 --format=%s)" = 'chore: merge --no-tags$x/trunk with -s ours strategy' ]
}
