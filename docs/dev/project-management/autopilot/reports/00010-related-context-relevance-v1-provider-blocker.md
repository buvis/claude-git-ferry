# Implementation provider blocker

Task 2 remains in progress. Existing commits: tests ba5a17c, implementation 5cbf1b6, cleanup 9601e00.

Observed implementation model: unsloth/Qwen4-35B-A3B-GGUF:UD-Q4_K_XL, provider llamacpp8002. Raw source: /Users/bob/.pi/agent/sessions/--Users-bob-git-src-github.com-buvis-claude-git-ferry--/2026-12-14T07-03-50-907Z_01a2735d-6779-7496-9b9d-b5c8751f56ec.jsonl:2.

Claude test author and cleanup model: claude-sonnet-5. Sources under /Users/bob/.claude/projects/-Users-bob-git-src-github-com-buvis-claude-git-ferry/27ae382f-f24c-4824-bc8e-6a4f8defa0e7/subagents/: agent-ae8144a07f0e41f9d.jsonl:16 and agent-acf183b76bbd97f8f.jsonl:16.

The host defines review routes for OpenAI and Anthropic implementations only. An explicit verified mapping for the observed Qwen model is required. Do not relabel or replace existing provenance. No repo-relative raw evidence audit exists yet.

Prior task review output reports a session ID collision. Review must finish after recovery. No tests were run in this recovery session.

## Resume check

The current Autocodex resolver rejects the exact Qwen model above. Its review route command also reports that the implementation evidence audit is missing. The proposed route is the full OpenAI reviewer roster for this exact Qwen model. That roster is independent of both Qwen and the Claude contributors. The operator must select the route before the host mapping changes.

All 12 Related context tests passed. ShellCheck and the scoped Git whitespace check passed. The old review retry notes refer to `print-release-notes`, so rebuild the Task 2 review prompt from its own commits and use a fresh session after the routing decision.

## Task 2 review recovery

The [Task 2 evidence](00010-task-2-implementation-evidence.jsonl) records the exact
models, source log lines and SHA-256 values for the test, implementation and
cleanup commits. The Qwen model selection and served assistant metadata agree.
The evidence contains model metadata and source references only. The canonical
PRD-wide audit still needs the validated host mapping and full task coverage.

Rebuilt the Pat prompt from the installed template using `ba5a17c^..9601e00`
and the Task 2 description and acceptance criteria. The local prompt is
`docs/dev/tmp/prd-00010-task-2-review-recovery/pat.md`. Its SHA-256 is
`53e13a77bab010a2dca2c1c34fa6f249a1e5a62aafe35d173da2419f3bbb6f30`.

The tests-only snapshot `ba5a17c` failed all 12 tests before the script
existed. The reviewed snapshot `9601e00` passed all 12 tests. ShellCheck and
`git diff --check ba5a17c^ 9601e00` passed. The installed resolver still has
no Qwen mapping. The review was not dispatched pending the operator's route
selection.

## Resolved 2026-12-22 (Claude Code host)

The missing mapping is an Autocodex restriction. The run resumed in Claude Code,
whose per-task review does not depend on the implementor's provider. No mapping
was changed and no provenance was relabeled. Review route: `autopilot:pat`
subagent, `claude-sonnet-5-6` (the `sonnet-run.sh` helper failed to
authenticate inside the sandbox). It raised 4 MEDIUM findings, fixed in
`43c5a82` (tests) and `85412f4` (fix); the delta re-review returned
`NO FINDINGS`. 17 of 17 tests pass and ShellCheck is clean.
