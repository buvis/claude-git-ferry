---
name: sync-plan-issue
description: Use after planning is complete to push the plan summary to a new or existing GitHub issue. Triggers on "sync plan to github", "update issue with plan", "share plan", "create issue from plan".
---

# Sync Plan to GitHub Issue

Update or create a GitHub issue with a structured plan summary based on Linear Method + Shape Up best practices.

## Prerequisites

- Active plan in conversation OR plan file in `docs/dev/project-management/plans/` OR PRD in `docs/dev/project-management/prds/wip/`
- GitHub CLI authenticated (`gh auth status`)
- Git repo with GitHub remote

## Workflow

### 1. Verify GitHub access

```bash
gh auth status
gh repo view --json nameWithOwner -q '.nameWithOwner'
```

If auth fails, stop and inform user.

### 2. Extract plan from context

Find the plan from (in order):

1. **Current conversation**: Look for recent output with plan structure (Problem/Solution/Tasks), explicit "Plan:" headers, or plan mode output
2. **Plan files**: Check `docs/dev/project-management/plans/`. `next-<branch>.md` is a worktree plan: a step list, read-only here. `node ~/.config/herdr-app/bin/plan.mjs show` gives its current step; do not change its marks.
3. **PRD files**: Check `docs/dev/project-management/prds/wip/`

If ambiguous, ask user to confirm which plan to sync.

Extract these elements:
- **Problem**: What's broken/missing and why it matters
- **Appetite**: Time/scope constraint
- **Solution**: High-level approach
- **Scope**: Files/components affected
- **Tasks**: Ordered steps
- **Rabbit holes**: Known risks (optional)
- **No-gos**: Explicit exclusions (optional)

### 3. List open issues

```bash
gh issue list --state open --limit 20 --json number,title,labels
```

Parse output and present as options using `AskUserQuestion`:
- `#123: Issue title`
- `#456: Another issue`
- `Create new issue`

### 4. Get user selection

Use `AskUserQuestion`:
- Header: "Target issue"
- Options: parsed issues + "Create new"
- If "Create new", ask for title in follow-up question

### 5. Format plan summary

Apply template from `references/plan-template.md`. Required sections:
- Problem, Appetite, Solution
- Scope table, Tasks checklist
- Synced timestamp footer

Optional sections (include when relevant):
- Rabbit Holes, No-Gos

### 6. Update or create issue

Run `mktemp` (no arguments) and use the path it prints, written out in full, in every later command of this step. `<body-file>` below is that path.

**Update existing** (file-based; shell variables do not survive between tool calls, and a variable assignment before `gh` breaks permission-prefix matching):

1. Dump the current body to a temp file (substitute the real issue number):

```bash
gh issue view <issue-number> --json body -q .body > <body-file>
```

If this command exits non-zero, stop and report the error: `<body-file>` does not hold the issue body, and pushing it would overwrite the issue.

2. Read `<body-file>`, then edit it with the Edit/Write tool: if it contains "## Plan Summary", replace that section; otherwise append the new summary after a `---` separator.

3. Push the edited file back:

```bash
gh issue edit <issue-number> --body-file <body-file>
```

**Create new** (Read the empty `<body-file>` and write the formatted plan to it with the Write tool, then):

```bash
gh issue create --title "<title>" --body-file <body-file>
```

### 7. Confirm

Output:
- Issue URL
- What was updated/created

## Template Rules (from Linear + Shape Up)

**Problem first**: Without a problem, can't judge if solution is good. State what's broken/painful, not just what you're building.

**Appetite constrains scope**: How much time is this worth? Prevents gold-plating.

**Plain language tasks**: No user stories. Verb + object. Concrete deliverables.

**Explicit no-gos**: What you're NOT doing. Prevents scope creep.

**Rabbit holes**: Known risks, temptations that could derail. Call them out.

## Error Handling

| Error | Action |
|-------|--------|
| No plan found | Ask user to describe plan or point to file |
| Auth failed | `gh auth login` instructions |
| Issue not found | Re-list issues, ask again |
| Body too long | Truncate tasks, summarize scope |

## Reference Files

- `references/plan-template.md` - Full template with guidelines, good/bad examples
