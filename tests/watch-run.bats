#!/usr/bin/env bats
# Characterizes skills/watch-ci/scripts/watch-run.sh — a deterministic,
# blocking CI-watch script. Never calls real gh/curl/notify.py: PATH-shadowing
# stubs (tests/helpers/stubs/gh, a per-test curl stub, a fake notify.py).

load helpers/common

SCRIPT="$BATS_TEST_DIRNAME/../skills/watch-ci/scripts/watch-run.sh"
STUBS="$BATS_TEST_DIRNAME/helpers/stubs"

make_curl_stub() {
  # A curl-shadow that logs its args (the ntfy payload) to a file.
  cat >"$STUB_BIN/curl" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$CURL_LOG"
exit 0
EOF
  chmod +x "$STUB_BIN/curl"
}

@test "watch-run: success path reports RESULT success and exit 0" {
  make_stub_path
  PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_RUN_SEQUENCE="in_progress:;completed:success" \
    WATCH_CI_POLL_SECONDS=0 WATCH_CI_TIMEOUT_SECONDS=5 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"RESULT: success"* ]]
}

@test "watch-run: failure path shows failed-job and log-failed sections, RESULT failure, exit 1" {
  make_stub_path
  PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_RUN_SEQUENCE="completed:failure" \
    WATCH_CI_POLL_SECONDS=0 WATCH_CI_TIMEOUT_SECONDS=5 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"--- Failed jobs ---"* ]]
  [[ "$output" == *"test: failure"* ]]
  [[ "$output" == *"--- Failure logs ---"* ]]
  [[ "$output" == *"##[error] test failed: assertion mismatch"* ]]
  [[ "$output" == *"RESULT: failure"* ]]
}

@test "watch-run: no run on either query reports RESULT no_runs" {
  make_stub_path
  PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_NO_RUNS=1 \
    WATCH_CI_POLL_SECONDS=0 WATCH_CI_TIMEOUT_SECONDS=5 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"RESULT: no_runs"* ]]
}

@test "watch-run: no run on first query, present on retry, watches normally to success" {
  make_stub_path
  PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_NO_RUNS_ONCE=1 GH_STUB_RUN_SEQUENCE="completed:success" \
    WATCH_CI_POLL_SECONDS=0 WATCH_CI_TIMEOUT_SECONDS=5 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"RESULT: success"* ]]
}

@test "watch-run: timeout reached while in_progress reports last-seen status and RESULT timeout" {
  make_stub_path
  PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_RUN_SEQUENCE="in_progress:" \
    WATCH_CI_POLL_SECONDS=0 WATCH_CI_TIMEOUT_SECONDS=1 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"last status: in_progress"* ]]
  [[ "$output" == *"RESULT: timeout"* ]]
}

@test "watch-run: rate-limited run still respects the timeout and honors the doubled sleep" {
  make_stub_path
  PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_RUN_SEQUENCE="in_progress:" GH_STUB_RATE_LIMIT_ON_CALL=1 \
    WATCH_CI_POLL_SECONDS=1 WATCH_CI_TIMEOUT_SECONDS=2 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"RESULT: timeout"* ]]
}

@test "watch-run: ntfy not fired and not reported sent when neither notify.py nor NTFY vars are set" {
  make_stub_path
  make_curl_stub
  CURL_LOG="$TEST_TEMP_DIR/curl.log"
  HOME="$TEST_TEMP_DIR/home-empty" \
    PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_RUN_SEQUENCE="completed:success" CURL_LOG="$CURL_LOG" \
    WATCH_CI_POLL_SECONDS=0 WATCH_CI_TIMEOUT_SECONDS=5 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"(notification not sent:"* ]]
  [ ! -f "$CURL_LOG" ]
}

@test "watch-run: ntfy fires with both vars set and receives the expected payload" {
  make_stub_path
  make_curl_stub
  CURL_LOG="$TEST_TEMP_DIR/curl.log"
  HOME="$TEST_TEMP_DIR/home-empty" \
    PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_RUN_SEQUENCE="completed:success" CURL_LOG="$CURL_LOG" \
    NTFY_URL="https://ntfy.example.com" NTFY_TOPIC="watch-ci" \
    WATCH_CI_POLL_SECONDS=0 WATCH_CI_TIMEOUT_SECONDS=5 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ -f "$CURL_LOG" ]
  grep -q -- "-d CI success for master" "$CURL_LOG"
  grep -q -- "https://ntfy.example.com/watch-ci" "$CURL_LOG"
}

@test "watch-run: detached HEAD resolves the run by commit and notifies with the short hash" {
  make_stub_path
  make_curl_stub
  CURL_LOG="$TEST_TEMP_DIR/curl.log"
  git checkout -q --detach HEAD
  short_sha="$(git rev-parse --short HEAD)"
  HOME="$TEST_TEMP_DIR/home-empty" \
    PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_RUN_SEQUENCE="completed:success" CURL_LOG="$CURL_LOG" \
    NTFY_URL="https://ntfy.example.com" NTFY_TOPIC="watch-ci" \
    WATCH_CI_POLL_SECONDS=0 WATCH_CI_TIMEOUT_SECONDS=5 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"RESULT: success"* ]]
  grep -q -- "$short_sha" "$CURL_LOG"
}

@test "watch-run: a fake notify.py in the temp HOME is called when it exists" {
  make_stub_path
  home_dir="$TEST_TEMP_DIR/home"
  mkdir -p "$home_dir/.claude/hooks"
  log_file="$TEST_TEMP_DIR/notify.log"
  cat >"$home_dir/.claude/hooks/notify.py" <<EOF
#!/usr/bin/env python3
import sys
with open("$log_file", "a") as f:
    f.write(" ".join(sys.argv[1:]) + "\\n")
EOF
  chmod +x "$home_dir/.claude/hooks/notify.py"
  HOME="$home_dir" PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_RUN_SEQUENCE="completed:success" \
    WATCH_CI_POLL_SECONDS=0 WATCH_CI_TIMEOUT_SECONDS=5 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ -f "$log_file" ]
  grep -q -- "CI success" "$log_file"
}

@test "watch-run: notify.py exiting 1 falls through to ntfy" {
  make_stub_path
  make_curl_stub
  CURL_LOG="$TEST_TEMP_DIR/curl.log"
  home_dir="$TEST_TEMP_DIR/home"
  mkdir -p "$home_dir/.claude/hooks"
  cat >"$home_dir/.claude/hooks/notify.py" <<'EOF'
#!/usr/bin/env python3
import sys
sys.exit(1)
EOF
  chmod +x "$home_dir/.claude/hooks/notify.py"
  HOME="$home_dir" PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_RUN_SEQUENCE="completed:success" CURL_LOG="$CURL_LOG" \
    NTFY_URL="https://ntfy.example.com" NTFY_TOPIC="watch-ci" \
    WATCH_CI_POLL_SECONDS=0 WATCH_CI_TIMEOUT_SECONDS=5 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ -f "$CURL_LOG" ]
  grep -q -- "https://ntfy.example.com/watch-ci" "$CURL_LOG"
}

@test "watch-run: a branch named with shell syntax reaches the notification as text and runs nothing" {
  make_stub_path
  make_curl_stub
  CURL_LOG="$TEST_TEMP_DIR/curl.log"
  git checkout -q -b 'feat/$(touch;canary)'
  HOME="$TEST_TEMP_DIR/home-empty" \
    PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_RUN_SEQUENCE="completed:success" CURL_LOG="$CURL_LOG" \
    NTFY_URL="https://ntfy.example.com" NTFY_TOPIC="watch-ci" \
    WATCH_CI_POLL_SECONDS=0 WATCH_CI_TIMEOUT_SECONDS=5 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  grep -qF -- 'feat/$(touch;canary)' "$CURL_LOG"
  [ ! -f "$TEST_TEMP_DIR/canary" ]
}

@test "watch-run: gh unauthenticated exits 1 with the auth message and no RESULT line" {
  make_stub_path
  PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_EXIT=1 \
    WATCH_CI_POLL_SECONDS=0 WATCH_CI_TIMEOUT_SECONDS=5 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"ERROR: gh not authenticated (run 'gh auth login')"* ]]
  [[ "$output" != *"RESULT:"* ]]
}

@test "watch-run: a run that stays rate-limited every poll still reaches RESULT timeout" {
  make_stub_path
  PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_RUN_SEQUENCE="in_progress:" GH_STUB_RATE_LIMIT_ALWAYS=1 \
    WATCH_CI_POLL_SECONDS=1 WATCH_CI_TIMEOUT_SECONDS=2 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"RESULT: timeout"* ]]
}

@test "watch-run: a gh run-view transport failure is reported, not swallowed" {
  make_stub_path
  PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_RUN_SEQUENCE="in_progress:" GH_STUB_VIEW_FAIL_ON_CALL=1 \
    WATCH_CI_POLL_SECONDS=0 WATCH_CI_TIMEOUT_SECONDS=2 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [[ "$output" == *"ERROR: gh run view failed:"* ]]
  [[ "$output" == *"network error"* ]]
}

@test "watch-run: a gh run-list transport failure on both attempts is reported, not swallowed" {
  make_stub_path
  PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_RUN_LIST_FAIL=1 \
    WATCH_CI_POLL_SECONDS=0 WATCH_CI_TIMEOUT_SECONDS=2 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"ERROR: gh run list failed:"* ]]
  [[ "$output" == *"RESULT: no_runs"* ]]
}

@test "watch-run: a transient run-view failure retains the last seen status across the timeout" {
  make_stub_path
  PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_RUN_SEQUENCE="in_progress:" GH_STUB_VIEW_FAIL_ON_CALL=2 \
    WATCH_CI_POLL_SECONDS=0 WATCH_CI_TIMEOUT_SECONDS=1 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"last status: in_progress"* ]]
  [[ "$output" == *"RESULT: timeout"* ]]
}

@test "watch-run: timeout sends a timeout notification" {
  make_stub_path
  make_curl_stub
  CURL_LOG="$TEST_TEMP_DIR/curl.log"
  HOME="$TEST_TEMP_DIR/home-empty" \
    PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_RUN_SEQUENCE="in_progress:" CURL_LOG="$CURL_LOG" \
    NTFY_URL="https://ntfy.example.com" NTFY_TOPIC="watch-ci" \
    WATCH_CI_POLL_SECONDS=0 WATCH_CI_TIMEOUT_SECONDS=1 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"RESULT: timeout"* ]]
  [ -f "$CURL_LOG" ]
  grep -q -- "-d CI timeout for" "$CURL_LOG"
}

@test "watch-run: an unrecognized conclusion reports it verbatim in both notify and RESULT, with failure detail" {
  make_stub_path
  make_curl_stub
  CURL_LOG="$TEST_TEMP_DIR/curl.log"
  HOME="$TEST_TEMP_DIR/home-empty" \
    PATH="$STUBS:$STUB_BIN:$PATH" GH_STUB_RUN_SEQUENCE="completed:skipped" CURL_LOG="$CURL_LOG" \
    NTFY_URL="https://ntfy.example.com" NTFY_TOPIC="watch-ci" \
    WATCH_CI_POLL_SECONDS=0 WATCH_CI_TIMEOUT_SECONDS=5 WATCH_CI_RETRY_SECONDS=0 \
    run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"RESULT: skipped"* ]]
  [[ "$output" == *"--- Failed jobs ---"* ]]
  [ -f "$CURL_LOG" ]
  grep -q -- "-d CI skipped for" "$CURL_LOG"
}
