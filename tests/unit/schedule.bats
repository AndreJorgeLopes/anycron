#!/usr/bin/env bats
# tests/unit/schedule.bats

setup() {
  load '../helpers/common'
  _common_setup
  source_lib schedule.sh
}

teardown() {
  _common_teardown
}

@test "_cron_field_is_wildcard true for *" {
  run _cron_field_is_wildcard "*"
  [ "$status" -eq 0 ]
}

@test "_cron_field_is_wildcard false for concrete value" {
  run _cron_field_is_wildcard "5"
  [ "$status" -eq 1 ]
}

@test "_cron_field_values expands */N step" {
  run _cron_field_values "*/5" 0 59
  [ "$status" -eq 0 ]
  [ "$output" = "0 5 10 15 20 25 30 35 40 45 50 55" ]
}

@test "_cron_field_values expands a-b range" {
  run _cron_field_values "1-5" 0 7
  [ "$status" -eq 0 ]
  [ "$output" = "1 2 3 4 5" ]
}

@test "_cron_field_values expands comma list" {
  run _cron_field_values "1,3,5" 0 7
  [ "$status" -eq 0 ]
  [ "$output" = "1 3 5" ]
}

@test "_cron_field_values single value" {
  run _cron_field_values "9" 0 23
  [ "$status" -eq 0 ]
  [ "$output" = "9" ]
}

@test "_cron_field_values full wildcard expands whole range" {
  run _cron_field_values "*" 0 3
  [ "$status" -eq 0 ]
  [ "$output" = "0 1 2 3" ]
}

@test "_cron_parse splits a 5-field expression" {
  run _cron_parse "*/5 * * * *"
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "*/5" ]
  [ "${lines[1]}" = "*" ]
  [ "${lines[2]}" = "*" ]
  [ "${lines[3]}" = "*" ]
  [ "${lines[4]}" = "*" ]
}

@test "_cron_parse rejects wrong field count" {
  run _cron_parse "*/5 * *"
  [ "$status" -eq 1 ]
  [[ "$output" == *"expected 5 fields"* ]]
}

@test "_every_to_cron converts minutes" {
  run _every_to_cron "5m"
  [ "$status" -eq 0 ]
  [ "$output" = "*/5 * * * *" ]
}

@test "_every_to_cron converts hours" {
  run _every_to_cron "3h"
  [ "$status" -eq 0 ]
  [ "$output" = "0 */3 * * *" ]
}

@test "_every_to_cron rejects bad unit" {
  run _every_to_cron "5d"
  [ "$status" -eq 1 ]
  [[ "$output" == *"invalid --every value"* ]]
}

@test "_every_to_cron rejects out-of-range minutes" {
  run _every_to_cron "90m"
  [ "$status" -eq 1 ]
}

@test "_every_to_cron rejects out-of-range hours" {
  run _every_to_cron "30h"
  [ "$status" -eq 1 ]
}
