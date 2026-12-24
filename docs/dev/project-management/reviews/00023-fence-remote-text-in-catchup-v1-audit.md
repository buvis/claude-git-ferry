# Decision Audit Log: 00023-fence-remote-text-in-catchup-v1

PRD: `00023-fence-remote-text-in-catchup-v1.md`
Started: 2026-12-24T22:58:45Z
Completed: 2026-12-24T22:58:45Z
Autonomous: 4  |  Deferred: 2  |  Doubts: 0

### [autonomous] 2026-12-24T22:58:45Z

**Decision**: A workflow name starts its line in "Latest workflow runs", so a PR-controlled name such as `=== Releases === x` or `<<<UNTRUSTED` can pose as a report header or fence opener. The PRD only asks for one-line cleaning here. A fixed leading indent or dash would close it

**Choice**: auto-fixed

**Rationale**: fixed by review-close

### [autonomous] 2026-12-24T22:58:45Z

**Decision**: The README lists the stub knobs without explaining their behavior and says cases 28-33 use GH_STUB_FIXTURES and GH_STUB_RUN_LOG. Case 33 uses neither. Document each override and its actual use in the table.

**Choice**: auto-fixed

**Rationale**: fixed by review-close

### [autonomous] 2026-12-24T22:58:45Z

**Decision**: Medium and Low findings R4 (workflow name can pose as a header) and R5 (README knob text)

**Choice**: tail sweep

**Rationale**: two reviewers raised each; small fixes in files this PRD owns

### [autonomous] 2026-12-24T22:58:45Z

**Decision**: Findings R2 and R6 to R14

**Choice**: discarded, listed in the review ledger

**Rationale**: R2 is already deferred (SC2337 predates this PRD); R6 to R14 are single-voice Medium findings, which the gate discards by rule

### [deferred] 2026-12-24T22:58:45Z

**Decision**: Outside this PRD's scope: Phase 2 still loads raw issue and PR bodies, reviews and comments through direct `gh issue view` and `gh pr view`, with no cleaning, fence or data-not-instructions rule. Record it as a follow-up

**Choice**: deferred

**Rationale**: deferred by review-close

### [deferred] 2026-12-24T22:58:45Z

**Decision**: Log excerpts still carry UTF-8 U+0080-U+009F, including U+009B (CSI), because `tr` removes single bytes only. PRD rule 1 words the log case this way, so this is a residual gap, not a breach. Passing the excerpt through clean_refs would close it

**Choice**: deferred

**Rationale**: deferred by review-close
