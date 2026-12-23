#!/usr/bin/env bats
# Drives skills/catchup/scripts/related-context.sh: topic construction, engram
# calls, row parsing, self-filtering, the single widen and rendering.
# engram is always the stub in helpers/stubs; the real one is never reached.

load helpers/common

SCRIPT="$BATS_TEST_DIRNAME/../skills/catchup/scripts/related-context.sh"
WIP_DIR="docs/dev/project-management/prds/wip"
FIXTURES="$BATS_TEST_DIRNAME/fixtures/related-context"
NO_TOPIC_LINE="Related context: no topic (no feature branch and no single wip PRD)."
NOT_ON_PATH_LINE="Related context: engram unavailable (not on PATH)."
FAILED_LINE="Related context: engram unavailable (index or query failed)."
NO_PRIOR_ART_LINE="Related context: no prior art found."
PROBLEM_TOPIC="Catchup currently surfaces related PRDs by keyword match alone, which misses context that uses different wording for the same capability."

setup_file() {
  export REAL_STUB="$BATS_TEST_DIRNAME/helpers/stubs/engram"
  # expose engram only: the gh stub beside it would change branch detection.
  # A forwarder, not a symlink, because the stub finds fixtures from its own path.
  mkdir -p "$BATS_FILE_TMPDIR/bin"
  printf '#!/usr/bin/env bash\nexec "$REAL_STUB" "$@"\n' >"$BATS_FILE_TMPDIR/bin/engram"
  chmod +x "$BATS_FILE_TMPDIR/bin/engram"
  export PATH="$BATS_FILE_TMPDIR/bin:$PATH"
  # a non-self hit, so topic tests never trigger the widen pass
  export ENGRAM_STUB_ROWS="hit-portfolio.tsv"
}

# Runs the script from the resolved toplevel with a fresh engram log.
# Sets $output to stdout only.
run_script() {
  cd "$(pwd -P)" || return 1
  export ENGRAM_STUB_LOG="$TEST_TEMP_DIR/engram.log"
  rm -f "$ENGRAM_STUB_LOG" "$TEST_TEMP_DIR/.engram-query-pos"
  run bash -c 'bash "$@" 2>/dev/null' _ "$SCRIPT" "$@"
}

# Stub behind a wrapper that can print index noise and status text, and can
# fail the queries made for one topic ($FAIL_TOPIC).
wrap_engram() {
  make_stub_path
  cat >"$STUB_BIN/engram" <<'EOF'
#!/usr/bin/env bash
rc=0
"$REAL_STUB" "$@" || rc=$?
case "$1" in
  index) echo "indexed 7 documents" ;;
  status) [[ -n "${STATUS_TEXT:-}" ]] && printf '%s\n' "$STATUS_TEXT" ;;
  query) [[ -n "${FAIL_TOPIC:-}" && "$4" == "$FAIL_TOPIC" ]] && exit 1 ;;
esac
exit "$rc"
EOF
  chmod +x "$STUB_BIN/engram"
  export STATUS_TEXT="index fresh"
}

# Log lines of one query pass: topic, number of its first query call.
log_pass() {
  printf '%s\n' query --scope repo "$1" -k 5 repo "$2"
  printf '%s\n' query --scope portfolio "$1" -k 5 portfolio "$(($2 + 1))"
}

# Full log of index, one pass per topic argument, then status.
assert_calls() {
  diff <(
    echo index
    n=1
    for topic in "$@"; do
      log_pass "$topic" "$n"
      n=$((n + 2))
    done
    printf '%s\n' status --scope portfolio portfolio
  ) "$ENGRAM_STUB_LOG"
}

assert_topic() {
  [ "$status" -eq 0 ]
  assert_calls "$1"
}

assert_no_topic() {
  [ "$status" -eq 0 ]
  [ "$output" = "$NO_TOPIC_LINE" ]
  [ ! -e "$ENGRAM_STUB_LOG" ]
}

assert_line_only() {
  [ "$status" -eq 0 ]
  [ "$output" = "$1" ]
}

query_count() {
  grep -cx query "$ENGRAM_STUB_LOG"
}

# write_prd <file name> <heading line>...  (Problem Statement: "Narrow topic.")
write_prd() {
  local name="$1"
  shift
  mkdir -p "$WIP_DIR"
  {
    printf '# Widen PRD\n### Problem Statement\n\nNarrow topic.\n\n'
    printf '%s\n' "$@"
  } >"$WIP_DIR/$name"
}

@test "related-context: single wip PRD with Problem Statement yields its paragraph, not the title" {
  mkdir -p "$WIP_DIR"
  cp "$FIXTURES/prd-problem.md" "$WIP_DIR/prd-problem.md"

  run_script
  assert_topic "$PROBLEM_TOPIC"
}

@test "related-context: single wip PRD without Problem Statement yields its title" {
  mkdir -p "$WIP_DIR"
  cp "$FIXTURES/prd-no-problem.md" "$WIP_DIR/prd-no-problem.md"

  run_script
  assert_topic "Related Context Relevance v1 (no problem statement)"
}

@test "related-context: zero wip PRDs on base branch yields the no-topic line" {
  run_script
  assert_no_topic
}

@test "related-context: two or more wip PRDs yields the no-topic line" {
  mkdir -p "$WIP_DIR"
  cp "$FIXTURES/prd-problem.md" "$WIP_DIR/prd-problem.md"
  cp "$FIXTURES/prd-no-problem.md" "$WIP_DIR/prd-no-problem.md"

  run_script
  assert_no_topic
}

@test "related-context: feature branch prefix is stripped and dashes become spaces" {
  git checkout -q -b feature/my-topic

  run_script
  assert_topic "my topic"
}

@test "related-context: branch sharing a prefix word without the slash is not stripped" {
  git checkout -q -b bugfix-urgent

  run_script
  assert_topic "bugfix urgent"
}

@test "related-context: hotfix prefix is stripped and underscores become spaces" {
  git checkout -q -b hotfix/fix_bug

  run_script
  assert_topic "fix bug"
}

@test "related-context: branch and PRD fragments join with a single space when both present" {
  git checkout -q -b feature/my-topic
  mkdir -p "$WIP_DIR"
  cp "$FIXTURES/prd-problem.md" "$WIP_DIR/prd-problem.md"

  run_script
  assert_topic "my topic $PROBLEM_TOPIC"
}

@test "related-context: detached HEAD with zero wip PRDs yields the no-topic line" {
  sha="$(git rev-parse HEAD)"
  git checkout -q "$sha"

  run_script
  assert_no_topic
}

@test "related-context: Problem Statement paragraph longer than 300 characters is cut to 300" {
  mkdir -p "$WIP_DIR"
  long_line="$(printf 'x%.0s' {1..350})"
  {
    printf '# Long PRD\n'
    printf '### Problem Statement\n'
    printf '\n'
    printf '%s\n' "$long_line"
  } > "$WIP_DIR/prd-long.md"

  run_script
  assert_topic "$(printf 'x%.0s' {1..300})"
}

@test "related-context: Problem Statement lines are joined and internal whitespace runs collapse" {
  mkdir -p "$WIP_DIR"
  {
    printf '# Spacing PRD\n'
    printf '### Problem Statement\n'
    printf '\n'
    printf '  Foo   bar\n'
    printf 'baz   qux  \n'
  } > "$WIP_DIR/prd-spacing.md"

  run_script
  assert_topic "Foo bar baz qux"
}

@test "related-context: --base override changes which branch counts as the default branch" {
  git checkout -q -b develop

  run_script
  assert_topic "develop"

  run_script --base develop
  assert_no_topic
}

@test "related-context: every slash in a nested branch name becomes a space" {
  git checkout -q -b feature/area/thing

  run_script
  assert_topic "area thing"

  git checkout -q -b release/north/south-east/west_end

  run_script
  assert_topic "north south east west end"
}

@test "related-context: only the five git-flow prefixes are stripped from a branch name" {
  while read -r branch expected; do
    git checkout -q -b "$branch"

    run_script </dev/null
    assert_topic "$expected"
  done <<'CASES'
payments/retry payments retry
features/login features login
myhotfix/crash myhotfix crash
team/support/desk team support desk
feature/search search
bugfix/leak leak
release/v2 v2
hotfix/panic panic
support/legacy legacy
CASES
}

@test "related-context: PRD title fallback is trimmed of surrounding spaces and carriage return" {
  mkdir -p "$WIP_DIR"
  printf '# Alpha Title   \r\n\r\nBody text.\r\n' > "$WIP_DIR/prd-crlf.md"

  run_script
  assert_topic "Alpha Title"

  printf '#    Second Heading \t \r\n' > "$WIP_DIR/prd-crlf.md"

  run_script
  assert_topic "Second Heading"
}

@test "related-context: unreadable single wip PRD on the default branch yields the no-topic line" {
  mkdir -p "$WIP_DIR"
  ln -s "$TEST_TEMP_DIR/missing-prd.md" "$WIP_DIR/prd-dangling.md"

  run_script
  assert_no_topic

  # same link, now readable: its title is the topic
  printf '# Linked Title\n' > "$TEST_TEMP_DIR/missing-prd.md"

  run_script
  assert_topic "Linked Title"
}

@test "related-context: unreadable single wip PRD on a feature branch keeps the branch topic" {
  git checkout -q -b feature/my-topic
  mkdir -p "$WIP_DIR"
  ln -s "$TEST_TEMP_DIR/missing-prd.md" "$WIP_DIR/prd-dangling.md"

  run_script
  assert_topic "my topic"
}

@test "related-context: hits render repo rows before portfolio rows, then topic and raw staleness" {
  git checkout -q -b feature/my-topic
  wrap_engram
  export STATUS_TEXT=$'alpha: 2 files stale\nbeta: fresh'
  export ENGRAM_STUB_ROWS="hit-repo.tsv;hit-portfolio.tsv"

  run_script
  expected="$PWD/docs/design/search notes.md:3-9 — 0.8123
body text of the first hit
$PWD/docs/adr/0002-index.md:120-188 — 0.6007
/srv/portfolio/beta/README.md:40-55 — 1.0000
Topic queried: \"my topic\"
Staleness: alpha: 2 files stale
beta: fresh"
  assert_line_only "$expected"
  assert_calls "my topic"
}

@test "related-context: self rows and their body lines are dropped, lookalike paths and bodies survive in both scopes" {
  git checkout -q -b feature/my-topic
  write_prd 00010-widen.md "### Capability: Alpha search"
  wrap_engram
  export ENGRAM_STUB_ROWS="self-only.tsv;self-and-lookalikes.tsv"

  run_script
  wip="$WIP_DIR/00010-widen"
  expected="$PWD/docs/dev/project-management/prds/done/00010-widen.md:2-4 — 0.8000
9	0.5000	/srv/under-survivor.md	body line under a surviving row
$PWD/$wip.md.bak:5-6 — 0.7000
/srv/mirror$PWD/$wip.md:7-8 — 0.6000
$wip.md:9-10 — 0.5500
$PWD/$wip:11-12 — 0.5000
Topic queried: \"my topic Narrow topic.\"
Staleness: index fresh"
  assert_line_only "$expected"
  # something survived, so no widen
  assert_calls "my topic Narrow topic."
}

@test "related-context: when only self rows remain, one widened pass queries the Capability headings" {
  git checkout -q -b feature/my-topic
  write_prd 00010-widen.md "### Capability: Alpha search" \
    "## Capability: two hashes" "#### Capability: four hashes" \
    "### Capabilities: plural" "text ### Capability: inline" \
    "### Capability: Beta ranking"
  wrap_engram
  export ENGRAM_STUB_ROWS="self-only.tsv;self-only.tsv;hit-portfolio.tsv;self-only.tsv"

  run_script
  expected="/srv/portfolio/beta/README.md:40-55 — 1.0000
Topic queried: \"Alpha search Beta ranking\"
Staleness: index fresh"
  assert_line_only "$expected"
  assert_calls "my topic Narrow topic." "Alpha search Beta ranking"
}

@test "related-context: empty widened pass prints only no-prior-art, without cutting or widening again" {
  long="Gamma $(printf 'y%.0s' {1..320})"
  write_prd 00010-widen.md "### Capability: $long" "### Capability: Delta"
  export ENGRAM_STUB_ROWS="self-only.tsv"

  run_script
  assert_line_only "$NO_PRIOR_ART_LINE"
  [ "$(query_count)" -eq 4 ]
  # line 1 is index, lines 2-17 the first pass, lines 18-33 the widened pass
  diff <(log_pass "$long Delta" 3) <(sed -n '18,33p' "$ENGRAM_STUB_LOG")
}

@test "related-context: PRD without Capability headings makes no second pass" {
  write_prd 00010-widen.md "## Capability: two hashes"
  export ENGRAM_STUB_ROWS="self-only.tsv;self-only.tsv;hit-portfolio.tsv"

  run_script
  assert_line_only "$NO_PRIOR_ART_LINE"
  [ "$(query_count)" -eq 2 ]
}

@test "related-context: no results without a single wip PRD makes no second pass" {
  git checkout -q -b feature/my-topic
  export ENGRAM_STUB_ROWS=""

  run_script
  assert_line_only "$NO_PRIOR_ART_LINE"
  [ "$(query_count)" -eq 2 ]
}

@test "related-context: with two wip PRDs no row counts as self" {
  git checkout -q -b feature/my-topic
  write_prd 00010-widen.md "### Capability: Alpha search"
  write_prd 00011-other.md "### Capability: Beta ranking"
  wrap_engram
  # repo gets the rows, portfolio gets nothing
  export ENGRAM_STUB_ROWS="self-only.tsv;;"

  run_script
  expected="$PWD/$WIP_DIR/00010-widen.md:1-12 — 0.9900
$(sed -n '2,8p' "$FIXTURES/self-only.tsv")
$PWD/$WIP_DIR/00010-widen.md:40-60 — 0.4000
trailing body of the second self chunk
Topic queried: \"my topic\"
Staleness: index fresh"
  assert_line_only "$expected"
}

@test "related-context: engram absent from PATH yields the not-on-PATH line" {
  git checkout -q -b feature/my-topic
  run env PATH=/usr/bin:/bin "$BASH" -c 'command -v engram'
  [ "$status" -ne 0 ]

  run env PATH=/usr/bin:/bin "$BASH" -c '"$BASH" "$1" 2>/dev/null' _ "$SCRIPT"
  assert_line_only "$NOT_ON_PATH_LINE"
}

@test "related-context: failing index or either scope's query yields the failed line" {
  git checkout -q -b feature/my-topic
  export ENGRAM_STUB_ROWS="hit-repo.tsv"

  ENGRAM_STUB_FAIL_SUBCMD=index run_script
  assert_line_only "$FAILED_LINE"

  for scope in repo portfolio; do
    ENGRAM_STUB_FAIL_SUBCMD=query ENGRAM_STUB_FAIL_SCOPE="$scope" run_script
    assert_line_only "$FAILED_LINE"
  done
}

@test "related-context: a failing query in the widened pass yields the failed line" {
  write_prd 00010-widen.md "### Capability: Alpha search"
  wrap_engram
  export ENGRAM_STUB_ROWS="self-only.tsv;self-only.tsv;hit-portfolio.tsv"
  export FAIL_TOPIC="Alpha search"

  run_script
  assert_line_only "$FAILED_LINE"
}

@test "related-context: shell metacharacters in the topic reach engram query as one literal argument" {
  mkdir -p "$WIP_DIR"
  cp "$FIXTURES/prd-injection.md" "$WIP_DIR/prd-injection.md"
  # joins the fixture's paragraph; creates ./pwned if the topic is ever evaluated
  printf '%s\n' '$(touch pwned) `touch pwned`' >>"$WIP_DIR/prd-injection.md"

  run_script
  [ ! -e pwned ]
  assert_topic 'Users reported a weird error: "unexpected token" near a `backtick` while running $(whoami) in their shell, and want catchup to handle that text safely. $(touch pwned) `touch pwned`'
}

@test "related-context: failing status still reports the staleness text it printed to stdout" {
  git checkout -q -b feature/my-topic
  wrap_engram
  export STATUS_TEXT="partial status output"
  export ENGRAM_STUB_FAIL_SUBCMD=status
  export ENGRAM_STUB_ROWS="hit-repo.tsv;hit-portfolio.tsv"

  run_script
  expected="$PWD/docs/design/search notes.md:3-9 — 0.8123
body text of the first hit
$PWD/docs/adr/0002-index.md:120-188 — 0.6007
/srv/portfolio/beta/README.md:40-55 — 1.0000
Topic queried: \"my topic\"
Staleness: partial status output"
  assert_line_only "$expected"
}

@test "related-context: failing status with empty stdout reports staleness unavailable" {
  git checkout -q -b feature/my-topic
  wrap_engram
  export STATUS_TEXT=""
  export ENGRAM_STUB_FAIL_SUBCMD=status
  export ENGRAM_STUB_ROWS="hit-repo.tsv;hit-portfolio.tsv"

  run_script
  expected="$PWD/docs/design/search notes.md:3-9 — 0.8123
body text of the first hit
$PWD/docs/adr/0002-index.md:120-188 — 0.6007
/srv/portfolio/beta/README.md:40-55 — 1.0000
Topic queried: \"my topic\"
Staleness: unavailable"
  assert_line_only "$expected"
}

@test "related-context: outside a git repo exits 0 and prints exactly one non-empty line" {
  local orig_dir outside_dir
  orig_dir="$PWD"
  outside_dir="$(mktemp -d /tmp/related-context-outside.XXXXXX)"

  cd "$outside_dir" || return 1
  run bash -c 'bash "$@" 2>/dev/null' _ "$SCRIPT"
  cd "$orig_dir" || return 1
  rm -rf "$outside_dir"

  [ "$status" -eq 0 ]
  [ "$output" = "$NO_TOPIC_LINE" ]
}

@test "related-context: inside .git counts as no work tree and yields the no-topic line" {
  git checkout -q -b feature/my-topic
  cd .git || return 1
  run_script
  assert_line_only "$NO_TOPIC_LINE"
}

@test "related-context: every body line stays with its row and never crosses into the next scope" {
  git checkout -q -b feature/my-topic
  make_stub_path
  cat >"$STUB_BIN/engram" <<'EOS'
#!/usr/bin/env bash
case "$1 $3" in
  "query repo") printf '1\t0.9100\t/srv/a.md:1-2\tA\nfirst body\nsecond body\n' ;;
  "query portfolio") printf 'portfolio preamble\n1\t0.7000\t/srv/b.md:3-4\tB\n' ;;
  "status portfolio") echo "index fresh" ;;
esac
EOS
  chmod +x "$STUB_BIN/engram"

  run_script
  assert_line_only "/srv/a.md:1-2 — 0.9100
first body
second body
/srv/b.md:3-4 — 0.7000
Topic queried: \"my topic\"
Staleness: index fresh"
}

@test "related-context: a body line following a hit row is kept alongside that row, a row without one is unaffected" {
  git checkout -q -b feature/my-topic
  make_stub_path
  cat >"$STUB_BIN/engram" <<'EOF'
#!/usr/bin/env bash
case "$1" in
  index) exit 0 ;;
  status) exit 0 ;;
  query)
    if [ "$3" = "repo" ]; then
      printf '1\t0.9100\t%s/docs/notes.md:10-20\tNotes heading\n' "$PWD"
      printf 'This is the retrieved body text for notes.md.\n'
      printf '2\t0.8200\t%s/docs/other.md:1-5\tOther heading\n' "$PWD"
    elif [ "$3" = "portfolio" ]; then
      printf '1\t0.7000\t%s/docs/third.md:30-40\tThird heading\n' "$PWD"
      printf 'A different body text for third.md.\n'
    fi
    exit 0 ;;
esac
EOF
  chmod +x "$STUB_BIN/engram"

  run_script
  [ "$status" -eq 0 ]
  [[ "$output" == *"$PWD/docs/notes.md:10-20 — 0.9100"* ]]
  [[ "$output" == *"This is the retrieved body text for notes.md."* ]]
  [[ "$output" == *"$PWD/docs/other.md:1-5 — 0.8200"* ]]
  [[ "$output" == *"$PWD/docs/third.md:30-40 — 0.7000"* ]]
  [[ "$output" == *"A different body text for third.md."* ]]
}
