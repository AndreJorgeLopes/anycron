#!/usr/bin/env bats
# tests/unit/util.bats

setup() {
  load '../helpers/common'
  _common_setup
  source_lib util.sh
}

teardown() {
  _common_teardown
}

@test "_anycron_launcher_path resolves to an absolute path" {
  run _anycron_launcher_path
  [ "$status" -eq 0 ]
  [[ "$output" == /* ]]
}

@test "_anycron_path_fallback includes the current PATH plus common bin dirs" {
  PATH="/custom/bin:${PATH}" run _anycron_path_fallback
  [ "$status" -eq 0 ]
  [[ "$output" == *"/custom/bin"* ]]
  [[ "$output" == *"/usr/bin"* ]]
  [[ "$output" == *"/bin"* ]]
}

@test "_anycron_log_path returns a path under ~/.anycron/logs" {
  run _anycron_log_path "myjob"
  [ "$status" -eq 0 ]
  [ "$output" = "${HOME}/.anycron/logs/myjob.log" ]
}
