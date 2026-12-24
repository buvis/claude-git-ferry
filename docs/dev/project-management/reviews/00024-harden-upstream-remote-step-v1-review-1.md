---
prd: docs/dev/project-management/prds/wip/00024-harden-upstream-remote-step-v1.md
review: 1
date: 2026-12-25
head_sha: 7731733ef6d2e0ea3f638483231026131934edfa
codex_thread_id: 01a2aa59-fd29-7433-a252-76e9249c2c68
reviewers: alice,blake,bob
agents:
  alice: available
  blake: available
  bob: available
  carl: unavailable
dispatch_rows:
  bob: 23948752
  carl: 07d4a1b1
---

# Review: 00024-harden-upstream-remote-step-v1

Diff range: `ef29c6055e23b116cb12a17bc6d811e69183cb7a..7731733ef6d2e0ea3f638483231026131934edfa`

codex_rung_guard: not fired

## Review Summary

Reviewed: 3 completed tasks. PRD checked: 00024-harden-upstream-remote-step-v1. No Critical finding, two High findings (R1, R4).

- Alice: available (Claude, consensus lens)
- Blake: available (Claude, blind lens, PRD only)
- Bob: available (codex, doubt and de-slop lens, inlined prompt)
- Carl: unavailable, `gemini-run` exit 1 twice, `backend=copilot model=gemini-3.8-flash`, stderr `Model "gemini-3.8-flash" is not available`. Not exit 4, so no batch latch was written.

Notes:

- The consolidator printed six points as two or more rows each. They were merged by hand, which raises their consensus: R3, R4, R6, R7, R8 and R9. Refs were renumbered after the merge. R9 counts Blake because the changelog point is part of Blake's finding on the default-branch fallback.
- Warden refused Alice's and Blake's direct runs of the script. Their findings on script behavior come from reading the code, plus plain `git` probes in temp repos where the row says so. The bats suite does run the script.
- R4 was already recorded as out of scope in the batch deferred file during the build.
- Bob's one VERIFY item (R14) names no exact command, so it was not queued.
- The fail-first replay was skipped: the suite is bats, not pytest. The tautology check covers Python only.
- `shellcheck -S warning` on the new script and on `dev/bin/release-checks`, and `shellcheck --shell=bash -S warning tests/resolve-upstream-remote.bats`, exit 0. `dev/bin/lint-plugin` exits 1 (R15), as before this PRD.

## Consolidated Findings

| Ref | Consensus | Severity | Issue | File | Task | Found By |
|-----|-----------|----------|-------|------|------|----------|
| R1 | [3/3] | 🟠 | After exit 3 the skill reruns the script with the chosen remote's `OWNER/REPO` instead of using the chosen remote. For a non-GitHub remote such as `https://gitlab.com/x/y.git`, the rerun with `x/y` finds no match and adds a new remote `x` pointing at unrelated `https://github.com/x/y.git`, which later steps then fetch. A deeper path or local path cannot be passed at all. Fix: use the chosen remote's NAME as `<remote>`, and take `OWNER/REPO` from its listed URL only when the host is github.com (otherwise treat it as empty) | skills/catchup-upstream/SKILL.md:33 | 2 | ALICE, BLAKE, BOB |
| R2 | [3/3] | 🟡 | The owner pattern accepts a leading hyphen. `--all/x` passes, and `git remote add --` creates a remote named `--all` (git accepts it, checked in a temp repo). Later `git fetch <remote>` becomes `git fetch --all`, and the script's own `git remote get-url "$1"` treats the name as an option (exit 129). GitHub owners cannot start with a hyphen, so require `[A-Za-z0-9][A-Za-z0-9-]*`; this is stricter than the PRD's stated regex. Call `git remote get-url -- "$1"` as well | skills/catchup-upstream/scripts/resolve-upstream-remote.sh:22 | 1 | ALICE, BLAKE, BOB |
| R3 | [3/3] | 🟡 | A failing `git remote get-url` is ignored because errexit is not inherited inside `$(remote_url ...)` and `$(remote_slug ...)`, so the script carries on with an empty URL and slug, and the no-argument path can report success with an empty `URL=`. Read the URL in the main shell and propagate the failure before reporting success | skills/catchup-upstream/scripts/resolve-upstream-remote.sh:33 | 1 | ALICE, BLAKE, BOB |
| R4 | [2/3] | 🟠 | The default-branch fallback still prints a token. When `REPO=` is empty (non-GitHub host) or `gh` fails, the skill runs `git remote show <remote>`, which prints `Fetch URL:` and `Push  URL:` with the userinfo part (reproduced with a fake token and `git remote show -n`). It is outside the PRD's remote-selection block and already recorded as deferred | skills/catchup-upstream/SKILL.md:44 | general | BLAKE, BOB |
| R5 | [2/3] | 🟡 | Simplification: `remote_url` and `remote_slug` each call `git remote get-url` for the same remote, and the no-argument path fetches the picked remote again after the loop. Read it once per iteration (`raw="$(git remote get-url -- "$name")"`, then `redact "$raw"` and `slug_of "$raw" ...`), keep the picked URL and slug from the loop, and drop both wrappers | skills/catchup-upstream/scripts/resolve-upstream-remote.sh:31 | 1 | ALICE, BOB |
| R6 | [2/3] | 🟡 | `redact` cuts to the last `@` even when the `@` is in the path. `https://other.host/x@github.com/trap/tool` is shown as `https://github.com/trap/tool`, a false host. The `trap` test checks only the exit code, not the printed URL | skills/catchup-upstream/scripts/resolve-upstream-remote.sh:13 | 1 | BLAKE, BOB |
| R7 | [2/3] | 🟡 | The resolver silently ignores additional arguments and can add a remote despite invalid invocation. Reject more than one argument with exit 2 before calling Git. Add a regression test | skills/catchup-upstream/scripts/resolve-upstream-remote.sh:48 | 1 | BLAKE, BOB |
| R8 | [2/3] | 🟡 | The documented uncovered branches include local-path preservation, an empty repo after suffix removal, and creation in a repository without remotes. Exercise all three within the six existing tests and update the coverage table | tests/README.md:193 | 1 | ALICE, BOB |
| R9 | [2/3] | ⚪ | The changelog promises token suppression across the skill despite the documented default-branch fallback limitation. Scope the statement to upstream remote selection | CHANGELOG.md:23 | 3 | BLAKE, BOB |
| R10 | [1/3] | 🟡 | The SCP URL assertion accepts both retained and removed userinfo despite the documented decision to remove it. Replace the optional `git@` expression with an exact sanitized URL assertion | tests/resolve-upstream-remote.bats:119 | 1 | BOB |
| R11 | [1/3] | 🟡 | The test helper invokes Bash explicitly, so removing the executable bit would leave the suite green while breaking the skill call. Execute the script directly inside the existing stderr capture | tests/resolve-upstream-remote.bats:19 | 1 | BOB |
| R12 | [1/3] | ⚪ | The local-path exemption prints remote URLs starting with `/` or `~` unchanged, so `//user:TOKEN@host/repo` or `~user:TOKEN@host:repo` would print the token, against rule 5. The tests try these shapes only as arguments, never as remote URLs. Found by reading the code | skills/catchup-upstream/scripts/resolve-upstream-remote.sh:15 | 1 | BLAKE |
| R13 | [1/3] | ⚪ | Remote matching also accepts `ssh://` URLs and scp forms with no user or any user. Rule 2 names only the `https://github.com/` and `git@github.com:` forms | skills/catchup-upstream/scripts/resolve-upstream-remote.sh:41 | 1 | BLAKE |
| R14 | [1/3] | ⚪ | Check the task 1 pre-implementation Bats log for six failures caused by the absent resolver. The supplied 271 passing results establish the final state only | tests/resolve-upstream-remote.bats:1 | 1 | BOB |
| R15 | [1/3] | ⚪ | Existing SC2337 warnings at lines 178 and 181 prevent the complete lint gate from passing. The affected file is unchanged and the issue predates this PRD | dev/bin/lint-plugin:178 | 3 | BOB |

## Alice

Five findings (R1, R2, R3, R5, R8).

```
R1: fail
R2: pass
R3: pass
R4: fail
R6: pass
R7: fail
R8: pass
R9: pass
R10: fail
R11: pass
R12: pass
R13: pass
```

## Blake

Eight findings (R1, R2, R3, R4 with R9, R6, R7, R12, R13). The PRD has only a Phase 0, so B15 to B17 pass with nothing to check.

```
B1: fail
B2: pass
B3: pass
B4: pass
B5: pass
B6: fail
B7: pass
B8: pass
B9: pass
B10: pass
B11: pass
B12: pass
B13: pass
B14: pass
B15: pass
B16: pass
B17: pass
B18: pass
B19: pass
```

## Bob

FIX (10): R1, R2, R3, R5, R6, R7, R8, R9, R10, R11.
VERIFY (1): R14.
KNOWN (2): R4, R15.

```
R1: fail
R2: fail
R3: pass
R4: fail
R6: pass
R7: fail
R8: fail
R9: fail
R10: fail
R11: pass
R12: pass
R13: pass
```

D1: pass
D2: pass
D3: pass
D4: pass
D5: pass

## Carl

Did not run. See Review Summary.

## Test evidence

`tests/lib/bats-core/bin/bats tests/` at HEAD `7731733`: plan 1..271, 271 ok, 0 not ok, 0 skipped, exit 0. `autopilot review-stage` ran the suite but cannot parse TAP counts, so the counts come from its log, `docs/dev/tmp/gate-00024c1.log`. `autopilot verify` was not run again, because it reads the same output with the same parser.

Verdict: 15 findings
Tests: 271 passed, 0 failed, 0 skipped (suite run this cycle)
