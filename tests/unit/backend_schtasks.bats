#!/usr/bin/env bats
# tests/unit/backend_schtasks.bats

setup() {
  load '../helpers/common'
  _common_setup
  source_lib backend_schtasks.sh
}

teardown() {
  _common_teardown
}

@test "_backend_schtasks_install fails with a clear not-implemented message" {
  run _backend_schtasks_install "myjob" "*/5 * * * *" "/opt/anycron/bin/anycron" "anycron_myjob"
  [ "$status" -eq 1 ]
  [[ "$output" == *"schtasks backend is not implemented"* ]]
}
