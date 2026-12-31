#!/usr/bin/env bats
# tests/integration/backend_systemd.bats — REAL systemd user timers (Linux only)

setup() {
  load '../helpers/common'
  ANYCRON_ROOT="$_ANYCRON_ROOT"
  export ANYCRON_ROOT
  source_lib schedule.sh
  source_lib backend_systemd.sh
  TEST_NAME="test-$$"
  NATIVE_ID="anycron-test-$$"

  [[ "$(uname -s)" == "Linux" ]] || skip "systemd backend is Linux only"
  _backend_systemd_is_available || skip "systemd user manager not available"
}

teardown() {
  systemctl --user disable --now "${NATIVE_ID}.timer" >/dev/null 2>&1 || true
  rm -f "${HOME}/.config/systemd/user/${NATIVE_ID}.service" \
        "${HOME}/.config/systemd/user/${NATIVE_ID}.timer"
  systemctl --user daemon-reload >/dev/null 2>&1 || true
}

@test "_backend_systemd_install writes units and activates the timer on real systemd" {
  run _backend_systemd_install "$TEST_NAME" "*/5 * * * *" "/bin/echo" "$NATIVE_ID"
  [ "$status" -eq 0 ]

  [ -f "${HOME}/.config/systemd/user/${NATIVE_ID}.service" ]
  [ -f "${HOME}/.config/systemd/user/${NATIVE_ID}.timer" ]
  systemctl --user is-active --quiet "${NATIVE_ID}.timer"
}

@test "_backend_systemd_status succeeds while the timer is active and fails after remove" {
  run _backend_systemd_install "$TEST_NAME" "*/5 * * * *" "/bin/echo" "$NATIVE_ID"
  [ "$status" -eq 0 ]

  run _backend_systemd_status "$TEST_NAME" "$NATIVE_ID"
  [ "$status" -eq 0 ]
  [ "$output" = "active" ]

  run _backend_systemd_remove "$TEST_NAME" "$NATIVE_ID"
  [ "$status" -eq 0 ]

  run _backend_systemd_status "$TEST_NAME" "$NATIVE_ID"
  [ "$status" -ne 0 ]
}

@test "_backend_systemd_remove deletes the unit files" {
  run _backend_systemd_install "$TEST_NAME" "*/5 * * * *" "/bin/echo" "$NATIVE_ID"
  [ "$status" -eq 0 ]

  run _backend_systemd_remove "$TEST_NAME" "$NATIVE_ID"
  [ "$status" -eq 0 ]

  [ ! -f "${HOME}/.config/systemd/user/${NATIVE_ID}.service" ]
  [ ! -f "${HOME}/.config/systemd/user/${NATIVE_ID}.timer" ]
}
