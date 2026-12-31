#!/usr/bin/env bats
# tests/unit/backend_cron.bats

setup() {
  load '../helpers/common'
  _common_setup
  source_lib schedule.sh
  source_lib backend_cron.sh
  _mock_crontab
}

teardown() {
  _common_teardown
}

_mock_crontab() {
  cat > "${MOCK_DIR}/crontab" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "${BATS_TEST_TMPDIR}/crontab.args"
if [[ "\$1" == "-l" ]]; then
  if [[ -f "${BATS_TEST_TMPDIR}/crontab.txt" ]]; then
    cat "${BATS_TEST_TMPDIR}/crontab.txt"
    exit 0
  fi
  echo "no crontab for user" >&2
  exit 1
fi
if [[ "\$1" == "-" ]]; then
  cat > "${BATS_TEST_TMPDIR}/crontab.txt"
  exit 0
fi
if [[ -n "\$1" && -f "\$1" ]]; then
  cp "\$1" "${BATS_TEST_TMPDIR}/crontab.txt"
  exit 0
fi
echo "unexpected crontab invocation: \$*" >&2
exit 1
EOF
  chmod +x "${MOCK_DIR}/crontab"
}

@test "_backend_cron_install adds a marked crontab line and preserves existing entries" {
  printf '0 1 * * * /bin/true\n' > "${BATS_TEST_TMPDIR}/crontab.txt"

  run _backend_cron_install "myjob" "*/5 * * * *" "/opt/anycron/bin/anycron" "anycron-myjob"
  [ "$status" -eq 0 ]

  grep -qF '0 1 * * * /bin/true' "${BATS_TEST_TMPDIR}/crontab.txt"
  grep -qF '*/5 * * * * "/opt/anycron/bin/anycron" _run-job "myjob" # anycron:myjob' "${BATS_TEST_TMPDIR}/crontab.txt"
}

@test "_backend_cron_install works when the user has no crontab" {
  run _backend_cron_install "myjob" "0 */3 * * *" "/opt/anycron/bin/anycron" "anycron-myjob"
  [ "$status" -eq 0 ]
  grep -qF '0 */3 * * * "/opt/anycron/bin/anycron" _run-job "myjob" # anycron:myjob' "${BATS_TEST_TMPDIR}/crontab.txt"
}

@test "_backend_cron_install is idempotent for the same job name" {
  run _backend_cron_install "myjob" "*/5 * * * *" "/opt/anycron/bin/anycron" "anycron-myjob"
  [ "$status" -eq 0 ]
  run _backend_cron_install "myjob" "*/5 * * * *" "/opt/anycron/bin/anycron" "anycron-myjob"
  [ "$status" -eq 0 ]

  local count
  count="$(grep -cE '# anycron:myjob$' "${BATS_TEST_TMPDIR}/crontab.txt")"
  [ "$count" -eq 1 ]
}

@test "_backend_cron_remove deletes only the matching job marker" {
  {
    echo '0 1 * * * /bin/true'
    echo '*/5 * * * * "/opt/anycron/bin/anycron" _run-job "myjob" # anycron:myjob'
    echo '*/5 * * * * "/opt/anycron/bin/anycron" _run-job "myjob2" # anycron:myjob2'
  } > "${BATS_TEST_TMPDIR}/crontab.txt"

  run _backend_cron_remove "myjob" "anycron-myjob"
  [ "$status" -eq 0 ]

  run grep -qE '# anycron:myjob$' "${BATS_TEST_TMPDIR}/crontab.txt"
  [ "$status" -ne 0 ]
  grep -qF '0 1 * * * /bin/true' "${BATS_TEST_TMPDIR}/crontab.txt"
  grep -qF '# anycron:myjob2' "${BATS_TEST_TMPDIR}/crontab.txt"
}

@test "_backend_cron_remove succeeds when the job or crontab is absent" {
  run _backend_cron_remove "myjob" "anycron-myjob"
  [ "$status" -eq 0 ]

  printf '0 1 * * * /bin/true\n' > "${BATS_TEST_TMPDIR}/crontab.txt"
  run _backend_cron_remove "myjob" "anycron-myjob"
  [ "$status" -eq 0 ]
}

@test "_backend_cron_status reports present only when the marker exists" {
  run _backend_cron_status "myjob" "anycron-myjob"
  [ "$status" -ne 0 ]

  printf '*/5 * * * * "/opt/anycron/bin/anycron" _run-job "myjob" # anycron:myjob\n' > "${BATS_TEST_TMPDIR}/crontab.txt"
  run _backend_cron_status "myjob" "anycron-myjob"
  [ "$status" -eq 0 ]
  [ "$output" = "present" ]
}

@test "_backend_cron_is_available is true when crontab exists" {
  run _backend_cron_is_available
  [ "$status" -eq 0 ]
}
