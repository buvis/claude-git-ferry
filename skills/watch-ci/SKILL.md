---
name: watch-ci
description: Use when polling GitHub Actions after a push or PR creation until completion, with failure summary and optional debugging. Triggers on "watch CI", "wait for CI", "check CI", "CI status", "are checks passing", "monitor build".
---

# Watch CI

Poll GitHub Actions after push/PR creation until completion. Summarize results.

## Workflow

Run the watcher script, which blocks until CI completes, times out, or finds
no run:

```bash
${CLAUDE_SKILL_DIR}/scripts/watch-run.sh
```

Pass an explicit Bash tool timeout above `WATCH_CI_TIMEOUT_SECONDS` (default
900s) when invoking it — the Bash tool's own default (120s) is far below the
watch ceiling.

Branch on the script's last stdout line:

| `RESULT:` | Action |
|---|---|
| `success` | Report "CI passed". |
| `failure` | The script already printed failed-job names and `--log-failed` output above the RESULT line. Summarize them. Offer to debug the failure from the collected logs. |
| `cancelled` | Report it. |
| `timeout` | Report the last-seen status line printed just above RESULT. |
| `no_runs` | Report "no CI run found for this commit". |

After every `RESULT:` line, continue with "PR checks" before ending the turn; on `failure`, make the debugging offer after the PR checks lines.

## PR checks

1. Run `gh pr view --json number,state -q 'select(.state == "OPEN") | .number'`. A non-zero exit or empty output means the branch has no open PR: skip this section and print nothing.
2. Run `gh pr checks <number> --json name,bucket,link` once. No polling; polling is the watcher's job.
3. Exit 0 or exit 8 (checks pending, per `gh pr checks --help`) is a result. Any other non-zero exit: print `(unavailable: gh pr checks failed)`.
4. On a result, print one line per check whose `bucket` is `fail`, `cancel` or `pending`: name, bucket, link. When there are none, print `PR checks: none failing or pending`.

## Error Handling

| Situation | Action |
|-----------|--------|
| `gh` not authenticated | Stop with message |
| No GitHub remote | Stop with message |
