#!/usr/bin/env bats
# Runs the git commands of skills/catchup-upstream/SKILL.md as documented, in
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
  new="$(git commit-tree -p HEAD -m upstream 'HEAD^{tree}')"
  git push -q remotes/acme/tool.git "$new:refs/heads/trunk"

  # git calls it as: ssh-stub HOST "git-upload-pack '/OWNER/REPO.git'"
  cat >ssh-stub <<STUB
#!/bin/sh
echo "\$2" >>"$TEST_TEMP_DIR/contacted"
eval "set -- \$2"
exec git "\${1#git-}" "$TEST_TEMP_DIR/remotes\$2"
STUB
  chmod +x ssh-stub
  export GIT_SSH_COMMAND="$TEST_TEMP_DIR/ssh-stub" GIT_SSH_VARIANT=simple

  git remote add origin "ssh://someone:${CRED}${AT}github.com/me/tool.git"
  git remote add -- "$1" "ssh://someone:${CRED}${AT}github.com/acme/tool.git"
}

# Print the git commands in the skill's bash blocks for the upstream remote $1.
documented_commands() {
  awk '/^```bash$/ { on = 1; next } /^```$/ { on = 0 } on && /^git /' "$SKILL" |
    sed "s/<remote>/$1/g; s/<branch>/trunk/g; s/<current-branch>/master/g"
}

# Run them all; $transcript holds what an agent would see. Fails on the first
# command that fails.
run_documented() {
  transcript=""
  while IFS= read -r cmd; do
    run bash -c "$cmd" </dev/null
    transcript+="\$ $cmd"$'\n'"$output"$'\n'
    if [ "$status" -ne 0 ]; then
      printf '%s' "$transcript"
      return 1
    fi
  done < <(documented_commands "$1")
}

no_marker() {
  case "$transcript" in
    *"$CRED"*) return 1 ;;
  esac
}

assert_caught_up() {
  # The default branch can be read from the output.
  printf '%s\n' "$transcript" | grep -qxF $'ref: refs/heads/trunk\tHEAD'
  [ "$(git rev-list --count "HEAD..refs/remotes/$1/trunk")" -eq 0 ]
  [ "$(git rev-parse HEAD)" = "$(git -C remotes/me/tool.git rev-parse master)" ]
}

@test "catchup-upstream: the documented git commands never print a token held in a remote URL" {
  make_fork up

  run_documented up
  no_marker
  assert_caught_up up
}

@test "catchup-upstream: the documented git commands take a remote name that starts with a hyphen as a name" {
  make_fork --all

  run_documented --all
  assert_caught_up --all
  # "git fetch --all" as an option would fetch origin too.
  [ "$(grep -cF "upload-pack '/me/tool.git'" contacted)" -eq 0 ]
}
