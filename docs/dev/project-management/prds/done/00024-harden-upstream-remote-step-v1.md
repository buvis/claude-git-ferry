---
design: skip
default_model: sonnet
model_tier_rationale: one small script with exact inputs, outputs and exit codes; six named tests that fail loudly
---
# catchup-upstream prints a token held in a remote URL and runs shell syntax from its owner argument

Source: agoge run 2026-12-13, findings 5 and 6 of 8 (LOW verified and LOW mocked, lane trudy), `docs/dev/project-management/audit-results/agoge-2026-12-13.md`. Both live in the "Find or create git remote" block of Step 1.

## Problem

Step 1 of `skills/catchup-upstream/SKILL.md` tells the agent to run `git remote -v`. When a remote URL holds a token in its userinfo part (the text between the scheme and the `@` of the host), git prints the token, and it becomes part of the conversation that goes to the model provider. The same step builds `git remote add <owner> https://github.com/<owner>/<repo>.git` from the user's argument: an owner that holds `;` or `$(...)` runs as shell code when the agent pastes it. The second case needs a user who pastes an untrusted string, so it is close to self-inflicted; the first needs only a token in a remote URL.

## Solution

Move the block into a script, `skills/catchup-upstream/scripts/resolve-upstream-remote.sh`, and make the skill call it. The script takes zero or one argument and runs inside the fork.

1. Argument forms: `OWNER/REPO`, or `https://github.com/OWNER/REPO` with an optional `.git` and an optional final `/`. OWNER must match `^[A-Za-z0-9-]+$` and REPO (without `.git`) must match `^[A-Za-z0-9._-]+$`. Any other argument: print `ERROR: not a GitHub owner/repo: ARGUMENT` on stderr and exit 2. No git command runs before this check.
2. With a valid argument: look for a remote whose URL names the same owner and repo on github.com. Compare without the userinfo part, without a final `.git`, without case, and accept the `https://github.com/OWNER/REPO` form and the `git@github.com:OWNER/REPO` form. If one matches, use it. If none matches and a remote named OWNER exists, print `ERROR: remote OWNER exists and points elsewhere` on stderr and exit 1. Otherwise run `git remote add "$owner" "https://github.com/$owner/$repo.git"` and use it.
3. With no argument: if exactly one remote other than `origin` exists, use it. Otherwise print one line per remote, `NAME URL`, with the userinfo part removed, and exit 3.
4. On success print exactly three lines on stdout and exit 0: `REMOTE=NAME`, `URL=` followed by the URL with the userinfo part removed, and `REPO=OWNER/REPO` (empty after `=` when the remote is not on github.com).
5. The script never prints the userinfo part of a URL, on stdout or stderr.
6. `skills/catchup-upstream/SKILL.md`: under `### Find or create git remote`, replace the `git remote -v` sentence and the `git remote add` block with a call of `"${CLAUDE_SKILL_DIR}/scripts/resolve-upstream-remote.sh"` and the meaning of the three output lines and of the exit codes 2 (tell the user the argument is not a GitHub repo) and 3 (show the list and ask). Add this exact sentence before the call: `If the argument holds a character outside letters, digits, ".", "_", "-", "/" and ":", run no command with it and tell the user.` The script cannot see what the agent pastes into the shell, so this sentence is the first guard and the script is the second.
7. Add `skills/catchup-upstream/scripts/*.sh` to the first `shellcheck` command of the "Lint shell scripts" step in `.github/workflows/ci.yml`.

## Requirements

### Must have
- The argument `x;touch canary/y` gives exit 2, adds no remote and creates no file.
- The argument `acme/tool` in a repo with no matching remote adds a remote `acme` and prints `REMOTE=acme`, `URL=https://github.com/acme/tool.git`, `REPO=acme/tool`.
- With a remote `up` whose URL is the `git@github.com:acme/tool.git` form, the argument `https://github.com/acme/tool` prints `REMOTE=up` and adds no remote.
- With a remote whose URL holds a userinfo part that contains the marker `FAKE-CRED-MARKER`, no run of the script (with a matching argument, with another valid argument, with no argument) prints that marker.
- With no argument and the remotes `origin` and `up`, the script prints `REMOTE=up`. With `origin`, `up` and `other`, it exits 3 and prints the two non-origin remotes.
- `rg -n "git remote -v|git remote add" skills/catchup-upstream/SKILL.md` returns nothing, and `rg -n "resolve-upstream-remote.sh" skills/catchup-upstream/SKILL.md` returns one hit.
- `CHANGELOG.md` `[Unreleased]` `### Fixed` has an entry prefixed `**catchup-upstream**:` saying that a token in a remote URL is no longer printed and that an argument that is not a GitHub owner/repo is refused.

### Nice to have
- None.

## Implementation

### Module: upstream remote resolver
- **Location**: `skills/catchup-upstream/scripts/resolve-upstream-remote.sh`, `skills/catchup-upstream/SKILL.md`, `tests/resolve-upstream-remote.bats`, `tests/README.md`, `.github/workflows/ci.yml`, `CHANGELOG.md`
- **Responsibility**: turn the user's upstream argument into a remote name without printing a credential and without running anything from the argument.
- **Exports**: `resolve-upstream-remote.sh [OWNER/REPO | GitHub URL]`, stdout `REMOTE=`, `URL=`, `REPO=`, exit codes 0, 1, 2, 3.
- New symbols: `resolve-upstream-remote: an owner with shell syntax is refused and no remote is added`, `resolve-upstream-remote: a valid owner/repo adds a remote named after the owner`, `resolve-upstream-remote: a remote that already points at the repo is reused`, `resolve-upstream-remote: the userinfo part of a remote URL is never printed`, `resolve-upstream-remote: with no argument and one non-origin remote, that remote is used`, `resolve-upstream-remote: with no argument and two non-origin remotes, exit 3 lists both`
- **Risk**: PRD 00013 edits the next block of the same step ("Determine the default branch") and PRD 00014 edits Step 3; find this block by its heading. The repo's secret scanner refuses a literal URL with a userinfo part in a tracked file: in the test, build that URL from shell variables. The first guard is prose and no test holds it. A user whose upstream is not on github.com gets exit 2 for a URL argument; that matches the skill's stated argument forms.

### Dependencies
- upstream remote resolver: No dependencies (foundation)

## Test Strategy

Six bats cases in the new file `tests/resolve-upstream-remote.bats`. Each one makes a temp repo with `git init`, adds remotes with `git remote add` (no network: the script never fetches), and runs the script there. Use the helpers of `tests/helpers/common.bash` as the other suites do.

Finding 5 is verified (real git, the documented command, a fake credential). Finding 6 is mocked: the lane stood in for the model.

```
Finding 5. In a scratch fork the lane added a remote "tokrem". Its URL held the user x-access-token and the
password TRUDY-FAKE-CRED-MARKER before the host github.com/acme/upstream.git. The documented step-1 command
`git remote -v` printed that URL in full, marker included, on the "tokrem ... (fetch)" line and on the "(push)" line.
(The URL is not written here in one piece: the repo's secret scanner refuses that shape.)

Finding 6. bash -c "git remote add <owner> https://github.com/<owner>/repo.git" in the scratch fork (GIT_ALLOW_PROTOCOL=file):
x;touch${IFS}t7canary_semicolon -> rc 1, and t7canary_semicolon was created
$(touch${IFS}t7canary_dollar)   -> rc 129, and t7canary_dollar was created
git remote -v was unchanged afterwards.
--upload-pack=... and -f owners are rejected by git remote add (rc 129, error: unknown option 'upload-pack=touch'); no remote is created.
```

## Tasks

### Phase 0: Fix
- [x] Add `tests/resolve-upstream-remote.bats` with the six named tests; watch them fail - Acceptance: `tests/lib/bats-core/bin/bats tests/resolve-upstream-remote.bats` fails because the script does not exist.
- [x] Write `skills/catchup-upstream/scripts/resolve-upstream-remote.sh` (executable, `set -euo pipefail`) to rules 1 to 5 of the Solution (depends on: previous task) - Acceptance: `tests/lib/bats-core/bin/bats tests/resolve-upstream-remote.bats` passes; `shellcheck -S warning skills/catchup-upstream/scripts/resolve-upstream-remote.sh` exits 0.
- [x] Edit the `### Find or create git remote` block of `skills/catchup-upstream/SKILL.md` as rule 6 says (depends on: previous task) - Acceptance: `rg -n "git remote -v|git remote add" skills/catchup-upstream/SKILL.md` returns nothing; `rg -n "resolve-upstream-remote.sh" skills/catchup-upstream/SKILL.md` returns one hit; `rg -n "run no command with it and tell the user" skills/catchup-upstream/SKILL.md` returns one hit.
- [x] Add the script path to the lint step of `.github/workflows/ci.yml`, a section for the script to `tests/README.md`, and the `### Fixed` entry under `[Unreleased]` in `CHANGELOG.md` (depends on: previous task) - Acceptance: `rg -n "skills/catchup-upstream/scripts" .github/workflows/ci.yml` returns a hit; `rg -n "resolve-upstream-remote" tests/README.md` returns a hit; `rg -n "^- \*\*catchup-upstream\*\*: .*token" CHANGELOG.md` returns a hit in `[Unreleased]`.

Closed 2026-12-29: the open findings of review 2 (stubs 00049 and 00050, R1, R4, R5) are fixed in `f783ad5` to `9f0f99d`. Review: `reviews/00024-harden-upstream-remote-step-v1-review-3.md`.

## Success Criteria

- The named tests pass; `tests/lib/bats-core/bin/bats tests/` passes; the two `shellcheck` commands of the "Lint shell scripts" step in `.github/workflows/ci.yml` exit 0.
