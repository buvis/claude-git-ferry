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
  add_commit acme trunk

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

# Give branch $2 of the repo of owner $1 a commit that the fork does not have.
add_commit() {
  git push -q "remotes/$1/tool.git" \
    "$(git commit-tree -p HEAD -m "$1" 'HEAD^{tree}'):refs/heads/$2"
}

# Print the git commands in the skill's bash blocks for the upstream remote $1.
documented_commands() {
  awk '/^```bash$/ { on = 1; next } /^```$/ { on = 0 } on && /^git /' "$SKILL" |
    sed "s/<remote>/$1/g; s/<branch>/trunk/g; s/<current-branch>/master/g"
}

# Run them all; $transcript holds what an agent would see, $failed the commands
# that failed.
run_documented() {
  transcript=""
  failed=""
  while IFS= read -r cmd; do
    run bash -c "$cmd" </dev/null
    transcript+="\$ $cmd"$'\n'"$output"$'\n'
    [ "$status" -eq 0 ] || failed+="$cmd"$'\n'
  done < <(documented_commands "$1")
  printf '%s' "$transcript"
}

no_marker() {
  case "$transcript" in
    *"$CRED"*) return 1 ;;
  esac
}

assert_caught_up() {
  [ -z "$failed" ]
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

@test "catchup-upstream: a remote that refuses the login does not make the documented git commands print its token" {
  make_fork up
  # Stands in for git's "could not read Password for 'https://TOKEN@HOST'".
  printf '#!/bin/sh\necho "$1: Permission denied" >&2\nexit 255\n' >ssh-stub
  run git ls-remote up
  [[ "$output" == *"$CRED"* ]]

  run_documented up
  no_marker
  [ "$(printf '%s' "$failed" | grep -cE '^git (ls-remote|fetch|push) ')" -eq 3 ]
}

@test "catchup-upstream: the documented git push still shows that origin rejected it" {
  make_fork up
  add_commit me master

  run_documented up
  [ "$(printf '%s' "$failed" | grep -c '')" -eq 1 ]
  [[ "$failed" == "git push "* ]]
  [[ "$transcript" == *"[rejected]"* ]]
  no_marker
}

@test "catchup-upstream: the documented git commands take a remote name with a leading hyphen and a dollar sign as a name" {
  # Not "--all": without its "--", "git fetch --all" would call itself forever.
  make_fork '--no-tags$x'

  run_documented '--no-tags$x'
  assert_caught_up '--no-tags$x'
  # "git fetch --no-tags" as an option would fetch origin.
  [ "$(grep -cF "upload-pack '/me/tool.git'" contacted)" -eq 0 ]
}
