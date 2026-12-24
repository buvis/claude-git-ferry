## 1: Add resolve-upstream-remote.sh with its six bats tests

- `URL=` and the exit 3 listing drop `git@` from scp-form remotes.
- Remote URL redaction cuts up to the last `@`, except for local paths.
- `ssh://` github.com URLs count as github.com (added after review).
- The exit 3 listing includes `origin`; with no remotes it prints nothing.
- The check for a remote named OWNER is case-sensitive; the first matching remote wins.
- `OWNER/REPO` also accepts a final `/`.

## 2: Call resolve-upstream-remote.sh from the catchup-upstream skill

- The argument is passed quoted; the `REMOTE=` line supplies `<remote>` for later steps.
- After exit 3, the skill runs the script again with the chosen remote's `OWNER/REPO`.

## 3: Wire the new script into CI lint, tests README and CHANGELOG

- The script's README section counts 16 branches, 13 covered.
- `dev/bin/release-checks` also lints the new script.
