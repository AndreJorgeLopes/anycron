#!/usr/bin/env bats
# tests/unit/registry.bats

setup() {
  load '../helpers/common'
  _common_setup
  source_lib registry.sh
}

teardown() {
  _common_teardown
}

@test "_registry_add writes command and meta files" {
  _registry_add "myjob" "echo hi" "/tmp" "every" "5m" "launchd" "com.anycron.myjob" "/usr/bin:/bin" "2026-07-30T00:00:00Z"
  [ -f "${HOME}/.anycron/jobs/myjob/command" ]
  [ -f "${HOME}/.anycron/jobs/myjob/meta" ]
  [ "$(cat "${HOME}/.anycron/jobs/myjob/command")" = "echo hi" ]
  grep -q "^backend=launchd$" "${HOME}/.anycron/jobs/myjob/meta"
}

@test "_registry_exists true after add, false before" {
  run _registry_exists "myjob"
  [ "$status" -eq 1 ]
  _registry_add "myjob" "echo hi" "/tmp" "every" "5m" "launchd" "com.anycron.myjob" "/usr/bin:/bin" "2026-07-30T00:00:00Z"
  run _registry_exists "myjob"
  [ "$status" -eq 0 ]
}

@test "_registry_get_field reads a meta value" {
  _registry_add "myjob" "echo hi" "/tmp" "every" "5m" "launchd" "com.anycron.myjob" "/usr/bin:/bin" "2026-07-30T00:00:00Z"
  run _registry_get_field "myjob" "backend"
  [ "$status" -eq 0 ]
  [ "$output" = "launchd" ]
}

@test "_registry_get_command reads the raw command" {
  _registry_add "myjob" "echo 'hi there' | wc -l" "/tmp" "every" "5m" "launchd" "com.anycron.myjob" "/usr/bin:/bin" "2026-07-30T00:00:00Z"
  run _registry_get_command "myjob"
  [ "$status" -eq 0 ]
  [ "$output" = "echo 'hi there' | wc -l" ]
}

@test "_registry_remove deletes the job directory" {
  _registry_add "myjob" "echo hi" "/tmp" "every" "5m" "launchd" "com.anycron.myjob" "/usr/bin:/bin" "2026-07-30T00:00:00Z"
  _registry_remove "myjob"
  run _registry_exists "myjob"
  [ "$status" -eq 1 ]
}

@test "_registry_list prints one name per line" {
  _registry_add "job-a" "echo a" "/tmp" "every" "5m" "launchd" "com.anycron.job-a" "/usr/bin:/bin" "2026-07-30T00:00:00Z"
  _registry_add "job-b" "echo b" "/tmp" "every" "1h" "launchd" "com.anycron.job-b" "/usr/bin:/bin" "2026-07-30T00:00:00Z"
  run _registry_list
  [ "$status" -eq 0 ]
  [ "${#lines[@]}" -eq 2 ]
  [[ "$output" == *"job-a"* ]]
  [[ "$output" == *"job-b"* ]]
}
