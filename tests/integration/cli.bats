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
