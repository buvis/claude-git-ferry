# Make catchup's Related context section return prior art, not the topic it was built from

Source: finding 1 of engram PRD 00002's close-out
(`engram/dev/local/reviews/00002-code-retrieval-investigation.md`, 2026-08-06). Observed
on the feature's first real run, in `doogat/ddb`.

## Overview

### Problem Statement

The `## Related context` capsule section shipped in git-ferry v0.3.0 is correct and
useless at the same time. On its maiden run it returned five hits, at both repo and
portfolio scope, and **every one of them was the wip PRD the topic had been built from**.

The mechanism is circular by construction. Catchup builds the topic from the single wip
PRD's title (on master the branch name contributes nothing), then queries an index that
contains that very PRD. The PRD's own title block is the single best lexical and semantic
match for its own title, so it and its neighbouring chunks occupy the whole top-5 and
crowd out anything else. Portfolio scope returned the identical five rows - the wider
query surfaced nothing at all.

The capsule said so in its own words: "the results are thin", "no external context to
carry in". The reader is shown five pointers into a file they already have open, which is
worse than showing nothing, because it reads as "engram searched and there is no prior
art" when engram was never given a chance to look for any.

Cost per catchup today: one `engram index` refresh plus three `engram query`/`status`
calls, for zero prior art on the case the feature was built for.

This is not an engram retrieval defect. Retrieval did exactly what it was asked. The
defect is in how catchup forms the question and what it accepts as an answer.

### Target Users

Any agent starting work via `/catchup` - the section exists to put prior work on the page
before the first edit, and today it does not.

### Success Metrics

- On a repo with exactly one PRD in `docs/dev/project-management/prds/wip/` (link-ok: the
  directory exists only while a PRD is in progress), the section either contains at least one hit that
  is **not** the topic-source PRD, or states explicitly that a widened query still found
  no external prior art. Never five rows of the topic source presented as results.
- Topic construction and hit filtering are exercised by `bats` tests rather than living
  only as SKILL.md prose a model may or may not follow.
- The section is still always written, and still degrades to a one-line gap note when
  engram is absent, the repo is unregistered, or there is no topic. No regression to the
  never-silently-absent rule.

## Functional Decomposition

### Capability: Ask a question worth answering

#### Feature: Topic built from substance, not title

- **Description**: Derive the query text from what the PRD is *about*, not from the
  string that names it.
- **Inputs**: Branch name; the single PRD in the wip directory (the path named in Success
  Metrics), when exactly one is present.
- **Outputs**: One topic string.
- **Behavior**: The PRD part of the topic is the first paragraph under the PRD's
  `### Problem Statement` heading: the lines after the heading, skipping blank lines, up to
  the next blank line or heading, joined with single spaces and cut at 300 characters.
  When the PRD has no `### Problem Statement` heading, or no text under it, the PRD part is
  the PRD title (its first `# ` heading). A title is a label optimised for uniqueness, which
  is precisely what makes it retrieve only itself, while the problem statement describes
  the domain and matches other work in that domain. Keep the branch-name contribution for
  feature branches. On master with no single wip PRD there is still no topic, unchanged.

#### Feature: Exclude the topic's own source

- **Description**: A hit that is the document the question came from is not prior art.
- **Inputs**: Query results; the topic-source path(s).
- **Outputs**: Results with the topic source removed.
- **Behavior**: Filter the topic-source PRD path out of both scopes' results before
  rendering. Filtering after the query (rather than trying to scope it away) keeps engram's
  interface unchanged and keeps the rule visible where a reader of the section can check
  it.

#### Feature: Widen once when everything was self

- **Description**: Distinguish "no prior art exists" from "we only asked about ourselves".
- **Inputs**: The filtered result set.
- **Outputs**: Either a widened result set, or an explicit no-prior-art statement.
- **Behavior**: If the filtered results are empty, re-query once with the widened topic:
  the text of every `### Capability:` heading in the topic-source PRD, prefix removed,
  joined with single spaces. Filter the widened results the same way. If they are also
  empty, print the no-prior-art line (below) - that is a real and useful finding, but it
  must be earned by a query that could have succeeded. With no topic-source PRD, or a PRD
  with no `### Capability:` heading, there is no second query: print the no-prior-art line.

#### Feature: Fixed output lines

- **Description**: Every non-result outcome prints one exact line, so tests and the capsule
  reader can tell the cases apart.
- **Inputs**: The outcome of the steps above.
- **Outputs**: Exactly one of these lines, exit 0 in every case:
  - Gap note, engram missing: `Related context: engram unavailable (not on PATH).`
  - Gap note, engram failed: `Related context: engram unavailable (index or query failed).`
    (any non-zero exit of `engram index` or `engram query`, for example an unregistered repo)
  - Gap note, no topic: `Related context: no topic (no feature branch and no single wip PRD).`
  - No prior art: `Related context: no prior art found.`
- **Behavior**: Print the line instead of a result list; never an empty section.

#### Feature: Parse engram query rows

- **Description**: Read `engram query` stdout with one pinned row pattern.
- **Inputs**: `engram query` stdout.
- **Outputs**: Rows of rank, score, path, line range and heading.
- **Behavior**: A result row matches `^[0-9]+\t[0-9]+\.[0-9]{4}\t(.+):([0-9]+)-([0-9]+)\t(.*)$`
  (tab-separated: rank, score with four decimals, absolute path, `:start-end`, heading;
  the heading may be empty). Any other line is a body line of the row above it and is kept
  or dropped with that row. A row is self when its path equals the absolute path of the
  topic-source PRD. Real output, one read-only run on 2026-12-10
  (`engram query --scope portfolio "default branch detection in catchup" -k 3`, the
  buvis-gems engram on PATH; the block keeps the real tabs):

Carry the observed evidence verbatim from that run:

```text
1	0.0328	/Users/bob/git/src/github.com/buvis/claude-git-ferry/docs/dev/project-management/prds/backlog/00002-dynamic-default-branch-v1.md:1-2	Dynamic Default-Branch Detection in Catchup
2	0.0161	/Users/bob/git/src/github.com/buvis/cellar/.claude/projects/-Users-bob-git-src-github-com-buvis-claude-git-ferry/memory/distributed-plugin-supports-main.md:1-14	
3	0.0161	/Users/bob/git/src/github.com/buvis/claude-git-ferry/docs/dev/project-management/prds/backlog/00002-dynamic-default-branch-v1.md:5-7	Problem Statement
```

  Body lines did not occur in that run. The engram source prints a chunk body after its
  row for findings-corpus hits (buvis-gems format_pointer_lines) (unverified library claim).

### Capability: Testable extraction

#### Feature: related-context.sh

- **Description**: Move topic construction, filtering, and the widen decision out of
  SKILL.md prose into a script the repo can test.
- **Inputs**: Repo root; optional `--base`; the engram binary on PATH.
- **Outputs**: The rendered section body on stdout, or a gap-note line.
- **Behavior**: Follows the repo's existing convention of `skills/<name>/scripts/*.sh`
  driven from SKILL.md with `bats` coverage, the same shape as `branch-diff.sh` and
  `list-task-sessions.sh`. The topic remains untrusted input and is passed as a quoted
  variable, never interpolated - v0.3.0's `2131a62` fix must survive the move.

## Structural Decomposition

### Repository Structure

```
skills/catchup/
├── SKILL.md                              # EDIT: call the script, drop the inline recipe
└── scripts/
    └── related-context.sh                # NEW: topic, query, filter, widen, render
tests/
├── related-context.bats                  # NEW
├── helpers/
│   └── stubs/
│       └── engram                        # NEW: fake engram; `query` prints the rows file named by ENGRAM_STUB_ROWS with `@REPO@` replaced by its working directory (nothing when unset), logs each argv entry on its own line, exits 1 on ENGRAM_STUB_FAIL
└── fixtures/
    └── related-context/
        ├── prd-problem.md                # NEW: wip PRD with a title, a `### Problem Statement` paragraph and two `### Capability:` headings
        ├── prd-no-problem.md             # NEW: wip PRD with a title only (title fallback)
        ├── prd-injection.md              # NEW: wip PRD whose Problem Statement holds `"`, a backtick and `$(...)`
        ├── rows-self.tsv                 # NEW: rows that all point at the topic-source PRD
        └── rows-mixed.tsv                # NEW: self rows, one body line under a self row, and one row for another file
CHANGELOG.md                              # EDIT: Fixed entry
```

### Module: skills/catchup/scripts/related-context.sh

- **Maps to capability**: Ask a question worth answering; Testable extraction
- **Responsibility**: Every decision that today lives as prose - which PRD is "the single
  wip PRD", what the topic is, which hits are self, whether to widen, what the gap note
  says. Read-only apart from stdout.
- **Exports**: CLI: `related-context.sh [--base <branch>]`; section body on stdout;
  gap-note line and exit 0 when engram is unavailable or unusable, so catchup can never
  be blocked by it.

### Module: skills/catchup/SKILL.md

- **Maps to capability**: Ask a question worth answering (consumer)
- **Responsibility**: Invoke the script via `${CLAUDE_SKILL_DIR}`, paste its output into
  the capsule section, and keep the never-silently-absent rule.
- **Exports**: Skill entry; no code.

## Dependency Graph

### Foundation Layer (Phase 0)

- **Fixtures + fake engram**: a stub `engram` on PATH returning canned rows, so tests
  never depend on a real index or an embedding server.

### Core Layer (Phase 1)

- **related-context.sh**: Depends on [fixtures].

### Integration Layer (Phase 2)

- **SKILL.md rewrite + CHANGELOG + release**: Depends on [Phase 1].

## Implementation Phases

### Phase 0: Foundation

**Goal**: The behaviour can be tested without an index.

**Tasks**:

- [ ] Write the stub `tests/helpers/stubs/engram` and the six files under
      `tests/fixtures/related-context/` listed in the tree; a bats setup copies one
      fixture PRD into the test repo's wip directory (no deps) - Acceptance: a test can make
      engram return all-self rows, mixed rows, or nothing, and can assert the stub was
      called with the topic as a single argv entry.

**Exit Criteria**: Fixture harness green and callable from bats.

### Phase 1: Core

**Goal**: The script asks a better question and refuses to pass off self-hits as answers.

**Tasks**:

- [ ] TDD topic construction (depends on: Phase 0) - Acceptance: master + one wip PRD
      (`prd-problem.md`) yields the first Problem Statement paragraph, cut at 300
      characters, not the title; `prd-no-problem.md` yields its title; feature branch
      contributes its cleaned branch name; master + zero or multiple wip PRDs yields no
      topic and the no-topic line.
- [ ] TDD self-filtering and the single widen (depends on: previous) - Acceptance: rows
      pointing at the topic-source PRD are removed; when that empties the set the stub is
      queried a second time with the `### Capability:` headings as the topic; when the
      widened query is also empty the output is the no-prior-art line, not an empty section;
      a body line under a self row is dropped with it.
- [ ] TDD injection safety (depends on: Phase 0) - Acceptance: a Problem Statement
      (`prd-injection.md`) containing `"`, a backtick and `$(...)` reaches the stub as one
      literal argument and executes nothing.

**Exit Criteria**: `bats tests/` green.

### Phase 2: Integration

**Goal**: Catchup uses it and the plugin ships.

**Tasks**:

- [ ] Rewrite SKILL.md's Related context step to call the script (depends on: Phase 1) -
      Acceptance: the inline command recipe is gone; the never-silently-absent rule and
      the capsule template section survive; create-skill validator passes.
- [ ] CHANGELOG `### Fixed` entry prefixed `**catchup**:` (depends on:
      previous) - Acceptance: entry states the circularity and what changed.

**Exit Criteria**: `bats tests/` green; CHANGELOG entry present.

## Test Strategy

### Critical Scenarios

- **Happy path**: repo with a wip PRD and genuine related work elsewhere → Expected:
  at least one non-self hit rendered.
- **Edge case**: the only matches are the topic source → Expected: widened re-query, then
  an explicit no-prior-art line.
- **Edge case**: Problem Statement with shell metacharacters → Expected: one literal argv
  entry, nothing executed.
- **Error case**: `engram` absent, or present but the repo is not gita-registered (its
  `index` exits nonzero) → Expected: section still written, one-line gap note, exit 0.

## Risks

- **Problem-statement topics may be too broad** and return loosely-related noise instead
  of nothing. Mitigation: the topic is one paragraph cut at 300 characters, and the
  section prints each hit's score, so noisy hits are visible to the reader.
- **Moving logic out of SKILL.md changes who is in control.** A script cannot use judgment
  the way the model could. Mitigation: the script only gathers and filters; the model
  still writes the prose "why it is relevant" half-line per hit.
- **Self-filtering could hide a legitimately relevant PRD** when the topic source really
  is the best answer for a different reason. Mitigation: filter only the exact
  topic-source path, never the whole `prds/` tree.
