---
name: prune-worktrees
description: Use when cleaning up stale git worktrees safely - classifies each tree's lifecycle state and removes only provably-merged ones after confirmation. Triggers on "prune worktrees", "clean up worktrees", "remove old worktrees", "worktree cleanup".
---

# Prune Worktrees

Classify every worktree's lifecycle state, show the table, and remove only
what the user confirms AND the classification marks safe. Never remove
anything the classification marks unsafe, whatever the user says.

## Workflow

### 1. List states

Run the classification script:

```bash
${CLAUDE_SKILL_DIR}/scripts/list-worktree-states.sh
```

It prints one TSV header row plus one row per worktree:
`path  branch  state  ahead  behind  dirty  last_commit_date  gc_safe  reason`

`state` is one of `main`, `detached`, `dirty`, `merged`, `conflict`, `stale`,
`merge-ready`, `prunable`. Only `state=merged` carries `gc_safe=yes`; every
other row is `gc_safe=no`, with `reason` naming why.

Also run it with `--orphans` to list merged local branches that have no
worktree checked out anywhere:

```bash
${CLAUDE_SKILL_DIR}/scripts/list-worktree-states.sh --orphans
```

That prints `branch  last_commit_date`, one row per candidate branch,
excluding the base branch and any branch checked out in any worktree.

### 2. Present the table

Render both tables for the user in plain language: which worktrees are safe
to remove (`gc_safe=yes`), which are kept and why, and which orphan branches
have no worktree and are merged.

For every `state=stale` row, call it out separately as a **salvage
candidate** — unmerged commits exist, so offer to merge or cherry-pick them
before considering removal, never present it as a plain deletion target.

### 3. Confirm

Ask the user which `gc_safe=yes` worktrees and which `--orphans` branches to
remove. Never ask about, offer, or remove a `gc_safe=no` row — not even if
the user insists. If the user asks to remove a `gc_safe=no` row anyway, name
the blocking fact from its `reason` column (dirty, unmerged commits,
predicted conflict, directory-missing) and give the manual command they can
run themselves (e.g. `git worktree remove --force <path>` or
`git branch -D <branch>`) — never run it on their behalf.

### 4. Execute

The table in step 1 is a snapshot taken before confirmation. The wait for the
user's answer can let a checkout acquire unmerged commits or switch to a
detached commit, and `git worktree remove` does not re-check ancestry
itself. For each confirmed worktree, recheck the live checkout against the
same base used for classification immediately before removing it:

```bash
git merge-base --is-ancestor HEAD <base>
```

Run this inside the worktree's own checkout (not the main repo), using the
same `<base>` the classification run resolved. If it fails, treat the
worktree as no longer safe: report it as kept, with the new commits as the
reason, and do not remove it. Otherwise:

```bash
git worktree remove <path>
```

Never pass `--force`. Orphan candidates need the same recheck, because
`git branch -d` checks the branch's upstream or `HEAD`, which can differ
from the selected base: for each confirmed orphan branch, recheck ancestry
against the same base, then

```bash
git branch -d <branch>
```

Never pass `-D` — plain `-d` lets git re-verify merge status at deletion time
and refuse on its own (e.g. a worktree that was locked after classification
ran) rather than deleting on stale information.

### 5. Report

Close with what was removed, what was kept, and why. A confirmed
`gc_safe=yes` removal that git itself refuses (`git worktree remove` or
`git branch -d` exits non-zero — a locked worktree, a branch git now
considers unmerged) is reported as **kept**, with git's own refusal message
as the reason — never assume a confirmed removal always succeeds.

## Safety rules

- Never remove a `gc_safe=no` row, regardless of user insistence.
- Never pass `--force` to `git worktree remove`.
- Never pass `-D` to `git branch` — always `-d`.
- Never treat a `state=stale` row as a plain deletion target — surface it as
  a salvage candidate first.
