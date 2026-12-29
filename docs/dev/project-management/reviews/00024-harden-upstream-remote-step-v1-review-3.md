---
prd: docs/dev/project-management/prds/done/00024-harden-upstream-remote-step-v1.md
review: 3
date: 2026-12-29
head_sha: 9f0f99d
reviewers: alice,blake,bob
---

# Closing review: 00024-harden-upstream-remote-step-v1

Diff range: `f880e85..9f0f99d`. This is closing work outside autopilot: it fixes stubs 00049 and 00050
and findings R1, R4 and R5 of review 2. Each round had new reviewers that did not write the fix: Alice
(reads the diff), Blake (knows only the spec) and Bob (codex, doubt lens, static, files inline).

Verdict: PASS. In the last round Alice and Blake passed all requirements with no findings. Bob failed C1
and C6 with no CRITICAL or HIGH; the C1 finding was checked and refuted (see Rejected).

## Rounds

| Round | Commit | Alice | Blake | Bob | Real defects, fixed in the next commit |
|---|---|---|---|---|---|
| 1 | `f783ad5` | pass | fail | fail | git's own errors print the token; a quote in a name breaks the quoting |
| 2 | `c067ff0` | fail | fail | fail | a hidden fetch failure reads as caught up; the rebase after a rejected push publishes skipped commits |
| 3 | `fc1949a` | fail | fail | fail | a merge of origin can undo a change; an upstream tag hides new commits; the current branch is not quoted |
| 4 | `c42da58` | fail | fail | fail | the advised way out of a rejected push is not safe; an unpushed sync reads as done |
| 5 | `44a23e3` | pass | pass | fail | git's warning about credentials in a URL prints a token that is the user name |
| 6 | `48218fb` | not finished | fail | fail | an empty cherry-pick prints the same warning |
| 7 | `9f0f99d` | pass | pass | fail | the cherry-pick test also passed on a usage error (test only, fixed with this record) |

Round 6: the machine restarted before Alice gave a verdict. Round 7 ran all three lenses again.

## Requirements, last round

- Stub 00049, R4, R5, stub 00050: pass for all three, but for C1 (the token) of Bob.
- R1 (exit status of a failing `get-url`): pass for all three.

## Rejected, with reasons

- Bob, round 7: git can write a password prompt with the token to `/dev/tty`. The shell that Claude Code
  gives an agent has no terminal: opening `/dev/tty` fails with "Device not configured". A token-only URL
  against a local server that answers 401 printed nothing there with `2>/dev/null`.
- Bob, round 7 (LOW): the command tests skip a fenced block that does not start with `git`. The skill has none.
- The userinfo of an SSH URL is a login name, not a token.
- A remote URL that no server answers, set by hand (a line break, or an `@` after a `?`).
- A lazy fetch in a partial clone with a refused token. Nobody has seen that chain.
- Output of the user's own git hooks. A translated `[rejected]` word: git does not translate it (checked in German).
- A test of the prose of the skill: only a model can run it.

## Not in this fix

R2, R6 and R7 to R13 of review 2. No CI run and no headless run with a model covers this fix.
