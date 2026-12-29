---
name: catchup-upstream
description: Use when syncing a fork with its upstream remote by reviewing and selectively applying new upstream commits. Triggers on "sync upstream", "catchup upstream", "sync fork", "check upstream".
argument-hint: "[owner/repo or GitHub URL]"
---

# Catchup Upstream

Review new upstream commits since last sync, selectively apply relevant changes, and **leave the fork no longer "behind" upstream on GitHub**.

The closing merge with `-s ours` is mandatory: it advances the merge graph without altering the tree, so `HEAD` contains every upstream commit afterward and GitHub stops counting the fork as behind. The merge graph itself records the reviewed point — no separate cursor file is needed.

## Step 1 — Resolve upstream repo

The argument can be:
- `owner/repo` (e.g. `banyudu/claude-warden`)
- A GitHub URL (e.g. `https://github.com/banyudu/claude-warden`)
- Omitted — infer from a non-`origin` remote if exactly one exists; otherwise list remotes and ask

### Find or create git remote

If the argument holds a character outside letters, digits, ".", "_", "-", "/" and ":", run no command with it and tell the user. Otherwise run this, leaving out the argument when it was omitted:

```bash
"${CLAUDE_SKILL_DIR}/scripts/resolve-upstream-remote.sh" "<argument>"
```

It prints three lines:
- `REMOTE=` the upstream remote, `<remote>` in the later steps
- `URL=` its URL, with userinfo removed
- `REPO=OWNER/REPO` its GitHub repo, empty when not on github.com

When it exits with an error instead:
- Exit 1: a remote named after the owner points elsewhere, or git failed. Show the user the printed error and stop.
- Exit 2: tell the user the argument is not a GitHub repo and stop.
- Exit 3 with a remote other than `origin` in the printed list: show the list and ask. Use the chosen remote's name as `<remote>` and treat `REPO=` as empty, because a listed URL does not prove the host. Do not run the script again for it.
- Exit 3 with no remote other than `origin`, or the user says that none of them is the upstream: say that no remote is the upstream, ask for the upstream `owner/repo` or GitHub URL, and start Step 1 again with it.
- The script does not run at all: tell the user and stop. Do not read the remote URLs in another way, because that can print a token.

A name can hold shell syntax too. If `<remote>`, or later `<branch>` or `<current-branch>`, holds a character outside letters, digits, ".", "_", "-" and "/", do not put it in a command. Tell the user and stop.

### Determine the default branch

```bash
gh repo view <owner>/<repo> --json defaultBranchRef -q .defaultBranchRef.name
```

`<owner>/<repo>` is the value of the `REPO=` line from Step 1. If it is empty (not on github.com, or a remote chosen after exit 3), skip this command. If you skipped it, or it exits non-zero or prints nothing (gh missing or unauthenticated), run, with no pipe:

```bash
git ls-remote --symref -- '<remote>' HEAD 2>/dev/null
```

and read the branch from the line `ref: refs/heads/<branch>` that ends in `HEAD`. If the command succeeds without such a line, ask the user for the branch.

Every git command that contacts a remote needs `2>/dev/null`, because git's error can print the token of the remote URL. When such a command exits non-zero, stop, and tell the user to run it without `2>/dev/null` in their own terminal to see why. For a push, see Step 5. A local command that prints a status (`git status`, `git cherry-pick`, `git commit`, `git checkout`) can warn about that URL and print the token too: run it as `git -c transfer.credentialsInUrl=allow <command>`, which stops the warning and keeps real errors.

Use whatever branch upstream considers default (usually `main` or `master`). The name printed is `<branch>` in the later steps.

## Step 2 — Fetch and find new commits

```bash
git fetch -- '<remote>' 2>/dev/null &&
  git log --oneline 'HEAD..refs/remotes/<remote>/<branch>'
```

If it exits 0 and prints nothing, there is nothing to review. An earlier sync can have stopped at the push, so check that first:

```bash
git rev-list --count 'refs/remotes/origin/<current-branch>..HEAD'
```

Then report "No new upstream commits — already caught up" and stop. If the count is not 0, or the command fails because origin has no such branch, say also that the local commits are not pushed.

**First-run fallback:** If the list is huge (>50 commits), no `-s ours` merge has ever happened. Ask the user for a starting point (specific hash, "last 20", or "merge-base") and use that as the lower bound for review. The closing merge in Step 5 will still cover everything up to `<remote>/<branch>` HEAD.

**Legacy cursor migration:** If `dev/local/meta/upstream-cursor` or `dev/local/upstream-cursor` exists, treat it as the starting point for this run, then delete it after Step 5 succeeds — the merge graph supersedes it.

## Step 3 — Review each commit

For each new commit (oldest first):

1. Show the diff: `git show <hash> --stat` then `git show <hash>` for the full diff
2. Assess relevance:
   - Does it touch files/areas we've modified? Check with `git log --oneline --all -- '<changed-file>'` on our side; leave out a path that holds a `'`
   - Bugfixes are usually worth taking; features depend on direction; refactors may conflict
   - Would it conflict with our changes? Look at overlap in modified files and logic
3. Classify as **take** (apply), **skip** (not relevant or conflicts with our direction), or **ask** (needs user judgment)

Present a summary table:

```
hash | subject | classification | reason
```

**STOP HERE.** The take/skip/ask table is the user's decision, not a routine step, and no standing instruction to proceed without asking covers it. Do not run `git cherry-pick`, `git merge` or `git push` until the user replies in a later message with the commits to take. In a non-interactive session, print the table and end the turn.

## Step 4 — Apply approved commits

For each approved commit, in order:

1. Try `git -c transfer.credentialsInUrl=allow cherry-pick <hash>`. If it applies cleanly, move on. If git says that the pick is empty, the fork already has the change: run `git cherry-pick --skip` and move on.
2. If conflicts arise, assess whether manual adaptation is simpler than resolving the cherry-pick:
   - `git cherry-pick --abort`
   - Read the upstream diff and manually adapt the changes
   - Commit, with the same `-c` option, with message: `feat/fix(...): <description> (from upstream <short-hash>)`
3. After each successful apply, run build and test commands if the project has them. If tests fail, assess whether the failure is from the upstream change or pre-existing.

## Step 5 — Mark upstream as merged (MANDATORY, only after the user's reply to Step 3)

Run this step only after the user has replied to the Step 3 table.

This step is required even if zero commits were taken. It is what makes the fork no longer "behind" on GitHub.

```bash
git merge -s ours -m 'chore: merge <remote>/<branch> with -s ours strategy' 'refs/remotes/<remote>/<branch>' &&
  git push --porcelain origin '<current-branch>' 2>/dev/null
```

If the push fails, stop and ask the user. Show its `[rejected]` or `[remote rejected]` line; if there is none, tell the user to run the push without `2>/dev/null` in their own terminal to see why. Do not pull, rebase or merge origin on your own: after an `-s ours` merge, a rebase brings the skipped changes into the fork, and a merge can undo changes that origin already took.

`-s ours` keeps our tree byte-identical (cherry-picks from Step 4 are preserved) while recording `<remote>/<branch>` as a parent. After the push, GitHub recognizes the fork as caught up.

If the merge fails (e.g., detached HEAD, dirty tree), surface the error and stop — do not skip this step silently.

## Step 6 — Verify caught up

```bash
git rev-list --count 'HEAD..refs/remotes/<remote>/<branch>'
```

Must print `0`. If not, the merge didn't take effect; investigate before declaring success.

Also delete `dev/local/meta/upstream-cursor` and `dev/local/upstream-cursor` if either existed (legacy artifact).

## Step 7 — Report

Summarize:
- Commits reviewed: N
- Applied: list with short descriptions
- Skipped: list with reasons
- Merge commit: `<sha>` (pushed to `origin/<current-branch>`)
- Confirmed caught up: the count of Step 6 is 0

## Edge cases

| Situation | Action |
|-----------|--------|
| Remote doesn't exist | Create it from owner/repo |
| Upstream rewrote history | Note it in the report; the `-s ours` merge still works |
| Cherry-pick conflicts | Abort, adapt manually, or ask user |
| Dirty working tree at Step 5 | Stop and ask user to commit/stash before merging |
| Detached HEAD at Step 5 | Stop and ask user to check out a branch |
| Push rejected (non-fast-forward on origin) | Stop and ask user, as Step 5 says; no pull, rebase or merge on your own |
| Not actually a fork (just tracking a repo) | Step 5 still works; the merge keeps history linked even without GitHub fork-tracking |
