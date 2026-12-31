#!/usr/bin/env bats
# tests/integration/cli.bats

setup() {
  load '../helpers/common'
  _common_setup
}

teardown() {
  _common_teardown
}

@test "anycron add rejects invalid name" {
  run "${ANYCRON_ROOT}/bin/anycron" add "bad name!" --every 5m --command "echo hi"
  [ "$status" -eq 1 ]
  [[ "$output" == *"invalid job name"* ]]
}

@test "anycron add rejects both --every and --cron" {
  run "${ANYCRON_ROOT}/bin/anycron" add myjob --every 5m --cron "* * * * *" --command "echo hi"
  [ "$status" -eq 1 ]
  [[ "$output" == *"mutually exclusive"* ]]
}

@test "anycron add rejects neither --every nor --cron" {
  run "${ANYCRON_ROOT}/bin/anycron" add myjob --command "echo hi"
  [ "$status" -eq 1 ]
  [[ "$output" == *"requires --every or --cron"* ]]
}

@test "anycron _run-job executes the registered command and logs output" {
  source "${ANYCRON_ROOT}/lib/registry.sh"
  _registry_add "myjob" "echo hello-from-job" "${BATS_TEST_TMPDIR}" "every" "5m" "launchd" "com.anycron.myjob" "/usr/bin:/bin" "2026-07-30T00:00:00Z"

  run "${ANYCRON_ROOT}/bin/anycron" _run-job myjob
  [ "$status" -eq 0 ]

  run cat "${HOME}/.anycron/logs/myjob.log"
  [ "$status" -eq 0 ]
  [[ "$output" == *"hello-from-job"* ]]
}

@test "anycron status reports orphaned when registry entry has no backend job" {
  source "${ANYCRON_ROOT}/lib/registry.sh"
  _registry_add "myjob" "echo hi" "${BATS_TEST_TMPDIR}" "every" "5m" "cron" "anycron:myjob" "/usr/bin:/bin" "2026-07-30T00:00:00Z"

  run "${ANYCRON_ROOT}/bin/anycron" status myjob
  [ "$status" -eq 0 ]
  [[ "$output" == *"orphaned"* ]]
}

@test "anycron add/list/status/remove work end to end with the systemd backend" {
  cat > "${MOCK_DIR}/uname" <<'EOF'
#!/usr/bin/env bash
echo "Linux"
EOF
  chmod +x "${MOCK_DIR}/uname"

  cat > "${MOCK_DIR}/systemctl" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "${BATS_TEST_TMPDIR}/systemctl.args"
case "\$*" in
  *"is-system-running"*) echo "running" ;;
  *"is-active"*) echo "active" ;;
esac
exit 0
EOF
  chmod +x "${MOCK_DIR}/systemctl"

  run "${ANYCRON_ROOT}/bin/anycron" add clitest --every 5m --command "echo cli-flow"
  [ "$status" -eq 0 ]
  [[ "$output" == *"added clitest (systemd)"* ]]
  [ -f "${HOME}/.anycron/jobs/clitest/meta" ]
  [ -f "${HOME}/.config/systemd/user/anycron-clitest.timer" ]

  run "${ANYCRON_ROOT}/bin/anycron" list
  [ "$status" -eq 0 ]
  [[ "$output" == *"clitest"* ]]
  [[ "$output" == *"systemd"* ]]

  run "${ANYCRON_ROOT}/bin/anycron" status clitest
  [ "$status" -eq 0 ]
  [[ "$output" == *"backend_state: active"* ]]

  run "${ANYCRON_ROOT}/bin/anycron" remove clitest
  [ "$status" -eq 0 ]
  [ ! -d "${HOME}/.anycron/jobs/clitest" ]
  [ ! -f "${HOME}/.config/systemd/user/anycron-clitest.timer" ]
}

@test "anycron add fails clearly and does not register a job on Windows bash" {
  cat > "${MOCK_DIR}/uname" <<'EOF'
#!/usr/bin/env bash
echo "MINGW64_NT-10.0"
EOF
  chmod +x "${MOCK_DIR}/uname"

  run "${ANYCRON_ROOT}/bin/anycron" add winjob --every 5m --command "echo hi"
  [ "$status" -eq 1 ]
  [[ "$output" == *"schtasks backend is not implemented"* ]]
  [ ! -d "${HOME}/.anycron/jobs/winjob" ]
}

@test "anycron remove keeps the registry entry when backend removal fails" {
  source "${ANYCRON_ROOT}/lib/registry.sh"
  _registry_add "myjob" "echo hi" "${BATS_TEST_TMPDIR}" "every" "5m" "schtasks" "anycron_myjob" "/usr/bin:/bin" "2026-07-30T00:00:00Z"

  run "${ANYCRON_ROOT}/bin/anycron" remove myjob
  [ "$status" -eq 1 ]
  [ -d "${HOME}/.anycron/jobs/myjob" ]
}
