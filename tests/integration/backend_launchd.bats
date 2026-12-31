#!/usr/bin/env bats
# tests/integration/backend_launchd.bats — REAL launchctl calls (macOS only)

setup() {
  load '../helpers/common'
  _common_setup
  source_lib schedule.sh
  source_lib backend_launchd.sh
  TEST_NAME="test-$$"
  TEST_LABEL="com.anycron.test.$$"
}

teardown() {
  launchctl bootout "gui/$(id -u)/${TEST_LABEL}" 2>/dev/null || true
  rm -f "${HOME}/Library/LaunchAgents/${TEST_LABEL}.plist"
  _common_teardown
}

@test "_backend_launchd_install writes a plist and loads it" {
  [[ "$(uname -s)" == "Darwin" ]] || skip "launchd only exists on macOS"

  run _backend_launchd_install "$TEST_NAME" "*/5 * * * *" "/bin/echo" "$TEST_LABEL"
  [ "$status" -eq 0 ]

  [ -f "${HOME}/Library/LaunchAgents/${TEST_LABEL}.plist" ]
  grep -q "StartCalendarInterval" "${HOME}/Library/LaunchAgents/${TEST_LABEL}.plist"
  ! grep -q "StartInterval<" "${HOME}/Library/LaunchAgents/${TEST_LABEL}.plist"

  run launchctl print "gui/$(id -u)/${TEST_LABEL}"
  [ "$status" -eq 0 ]
}

@test "_backend_launchd_status succeeds while loaded, fails after remove" {
  [[ "$(uname -s)" == "Darwin" ]] || skip "launchd only exists on macOS"

  _backend_launchd_install "$TEST_NAME" "*/5 * * * *" "/bin/echo" "$TEST_LABEL"
  run _backend_launchd_status "$TEST_NAME" "$TEST_LABEL"
  [ "$status" -eq 0 ]

  _backend_launchd_remove "$TEST_NAME" "$TEST_LABEL"
  run _backend_launchd_status "$TEST_NAME" "$TEST_LABEL"
  [ "$status" -eq 1 ]
}

@test "_backend_launchd_remove unloads and deletes the plist" {
  [[ "$(uname -s)" == "Darwin" ]] || skip "launchd only exists on macOS"

  _backend_launchd_install "$TEST_NAME" "*/5 * * * *" "/bin/echo" "$TEST_LABEL"
  run _backend_launchd_remove "$TEST_NAME" "$TEST_LABEL"
  [ "$status" -eq 0 ]
  [ ! -f "${HOME}/Library/LaunchAgents/${TEST_LABEL}.plist" ]
}

@test "_backend_launchd_is_available true on Darwin" {
  [[ "$(uname -s)" == "Darwin" ]] || skip "launchd only exists on macOS"
  run _backend_launchd_is_available
  [ "$status" -eq 0 ]
}
