#!/usr/bin/env bats
# tests/unit/backend_systemd.bats

setup() {
  load '../helpers/common'
  load '../helpers/mocks'
  _common_setup
  source_lib schedule.sh
  source_lib backend_systemd.sh
  _mock_systemctl "running" "active" 0
}

teardown() {
  _common_teardown
}

_mock_systemctl() {
  local running_state="$1" active_state="$2" active_exit="$3"
  cat > "${MOCK_DIR}/systemctl" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "${BATS_TEST_TMPDIR}/systemctl.args"
case "\$*" in
  *"is-system-running"*) echo "${running_state}"; exit 0 ;;
  *"is-active"*) echo "${active_state}"; exit ${active_exit} ;;
esac
exit 0
EOF
  chmod +x "${MOCK_DIR}/systemctl"
}

@test "_backend_systemd_install writes service and timer units and enables the timer" {
  run _backend_systemd_install "myjob" "*/5 * * * *" "/opt/anycron/bin/anycron" "anycron-myjob"
  [ "$status" -eq 0 ]

  local unit_dir="${HOME}/.config/systemd/user"
  [ -f "${unit_dir}/anycron-myjob.service" ]
  [ -f "${unit_dir}/anycron-myjob.timer" ]
  grep -qF "ExecStart=/opt/anycron/bin/anycron _run-job myjob" "${unit_dir}/anycron-myjob.service"
  grep -qF "OnCalendar=*-*-* *:0/5:00" "${unit_dir}/anycron-myjob.timer"
  grep -qF "Persistent=true" "${unit_dir}/anycron-myjob.timer"
  grep -qF "Unit=anycron-myjob.service" "${unit_dir}/anycron-myjob.timer"
  assert_mock_called_with systemctl "--user daemon-reload"
  assert_mock_called_with systemctl "--user enable anycron-myjob.timer"
  assert_mock_called_with systemctl "--user restart anycron-myjob.timer"
}

@test "_backend_systemd_install translates weekday cron into OnCalendar" {
  run _backend_systemd_install "myjob" "0 9 * * 1-5" "/opt/anycron/bin/anycron" "anycron-myjob"
  [ "$status" -eq 0 ]
  grep -qF "OnCalendar=Mon..Fri *-*-* 9:0:00" "${HOME}/.config/systemd/user/anycron-myjob.timer"
}

@test "_backend_systemd_install rejects a malformed cron expression before writing units" {
  run _backend_systemd_install "myjob" "*/5 * *" "/opt/anycron/bin/anycron" "anycron-myjob"
  [ "$status" -eq 1 ]
  [ ! -f "${HOME}/.config/systemd/user/anycron-myjob.service" ]
  [ ! -f "${HOME}/.config/systemd/user/anycron-myjob.timer" ]
}

@test "_backend_systemd_install fails when systemctl daemon-reload fails" {
  cat > "${MOCK_DIR}/systemctl" <<EOF
#!/usr/bin/env bash
exit 1
EOF
  chmod +x "${MOCK_DIR}/systemctl"

  run _backend_systemd_install "myjob" "*/5 * * * *" "/opt/anycron/bin/anycron" "anycron-myjob"
  [ "$status" -eq 1 ]
  [ ! -f "${HOME}/.config/systemd/user/anycron-myjob.service" ]
  [ ! -f "${HOME}/.config/systemd/user/anycron-myjob.timer" ]
}

@test "_backend_systemd_status reports active" {
  run _backend_systemd_status "myjob" "anycron-myjob"
  [ "$status" -eq 0 ]
  [ "$output" = "active" ]
}

@test "_backend_systemd_status fails when the timer is inactive" {
  _mock_systemctl "running" "inactive" 3
  run _backend_systemd_status "myjob" "anycron-myjob"
  [ "$status" -ne 0 ]
}

@test "_backend_systemd_remove deletes unit files and disables the timer" {
  mkdir -p "${HOME}/.config/systemd/user"
  printf '[Unit]\n' > "${HOME}/.config/systemd/user/anycron-myjob.service"
  printf '[Timer]\n' > "${HOME}/.config/systemd/user/anycron-myjob.timer"

  run _backend_systemd_remove "myjob" "anycron-myjob"
  [ "$status" -eq 0 ]
  [ ! -f "${HOME}/.config/systemd/user/anycron-myjob.service" ]
  [ ! -f "${HOME}/.config/systemd/user/anycron-myjob.timer" ]
  assert_mock_called_with systemctl "--user disable --now anycron-myjob.timer"
  assert_mock_called_with systemctl "--user daemon-reload"
}

@test "_backend_systemd_remove succeeds when the job is already gone" {
  run _backend_systemd_remove "myjob" "anycron-myjob"
  [ "$status" -eq 0 ]
}

@test "_backend_systemd_is_available accepts running and degraded, rejects offline" {
  run _backend_systemd_is_available
  [ "$status" -eq 0 ]

  _mock_systemctl "degraded" "active" 0
  run _backend_systemd_is_available
  [ "$status" -eq 0 ]

  _mock_systemctl "offline" "inactive" 3
  run _backend_systemd_is_available
  [ "$status" -ne 0 ]
}
