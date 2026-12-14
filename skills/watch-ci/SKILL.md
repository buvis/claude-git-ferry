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
| `failure` | The script already printed failed-job names and `--log-failed` output above the RESULT line. Summarize them; offer `superpowers:systematic-debugging` if available. |
| `cancelled` | Report and stop. |
| `timeout` | Report the last-seen status line printed just above RESULT, and stop. |
| `no_runs` | Report "no CI run found for this commit". |

## Error Handling

| Situation | Action |
|-----------|--------|
| `gh` not authenticated | Stop with message |
| No GitHub remote | Stop with message |
