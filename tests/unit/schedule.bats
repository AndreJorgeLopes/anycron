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

@test "_launchd_calendar_dicts every-5-minutes produces 12 minute-only dicts" {
  run _launchd_calendar_dicts "*/5" "*" "*" "*" "*"
  [ "$status" -eq 0 ]
  [ "${#lines[@]}" -eq 12 ]
  [ "${lines[0]}" = "<dict><key>Minute</key><integer>0</integer></dict>" ]
  [ "${lines[1]}" = "<dict><key>Minute</key><integer>5</integer></dict>" ]
  [ "${lines[11]}" = "<dict><key>Minute</key><integer>55</integer></dict>" ]
}

@test "_launchd_calendar_dicts weekdays-at-9am keeps Weekday key (regression for silent-drop bug)" {
  run _launchd_calendar_dicts "0" "9" "*" "*" "1-5"
  [ "$status" -eq 0 ]
  [ "${#lines[@]}" -eq 5 ]
  [[ "${lines[0]}" == *"<key>Minute</key><integer>0</integer>"* ]]
  [[ "${lines[0]}" == *"<key>Hour</key><integer>9</integer>"* ]]
  [[ "${lines[0]}" == *"<key>Weekday</key><integer>1</integer>"* ]]
  [[ "${lines[4]}" == *"<key>Weekday</key><integer>5</integer>"* ]]
}

@test "_launchd_calendar_dicts all-wildcard produces one empty dict" {
  run _launchd_calendar_dicts "*" "*" "*" "*" "*"
  [ "$status" -eq 0 ]
  [ "${#lines[@]}" -eq 1 ]
  [ "${lines[0]}" = "<dict></dict>" ]
}

@test "_systemd_oncalendar every-5-minutes" {
  run _systemd_oncalendar "*/5" "*" "*" "*" "*"
  [ "$status" -eq 0 ]
  [ "$output" = "*-*-* *:0/5:00" ]
}

@test "_systemd_oncalendar weekdays at 9am" {
  run _systemd_oncalendar "0" "9" "*" "*" "1-5"
  [ "$status" -eq 0 ]
  [ "$output" = "Mon..Fri *-*-* 9:0:00" ]
}

@test "_systemd_oncalendar daily at fixed time, no weekday" {
  run _systemd_oncalendar "30" "14" "*" "*" "*"
  [ "$status" -eq 0 ]
  [ "$output" = "*-*-* 14:30:00" ]
}

@test "_cron_line passes fields through unchanged (crontab native format)" {
  run _cron_line "*/5" "*" "*" "*" "*"
  [ "$status" -eq 0 ]
  [ "$output" = "*/5 * * * *" ]
}

@test "_schtasks_schedule_flags every-N-minutes" {
  run _schtasks_schedule_flags "*/5" "*" "*" "*" "*"
  [ "$status" -eq 0 ]
  [ "$output" = "/sc minute /mo 5" ]
}

@test "_schtasks_schedule_flags every-N-hours" {
  run _schtasks_schedule_flags "0" "*/3" "*" "*" "*"
  [ "$status" -eq 0 ]
  [ "$output" = "/sc hourly /mo 3" ]
}

@test "_schtasks_schedule_flags daily HH:MM" {
  run _schtasks_schedule_flags "30" "14" "*" "*" "*"
  [ "$status" -eq 0 ]
  [ "$output" = "/sc daily /st 14:30" ]
}

@test "_schtasks_schedule_flags weekly DOW HH:MM" {
  run _schtasks_schedule_flags "0" "9" "*" "*" "1"
  [ "$status" -eq 0 ]
  [ "$output" = "/sc weekly /d MON /st 09:00" ]
}

@test "_schtasks_schedule_flags rejects untranslatable weekday range" {
  run _schtasks_schedule_flags "0" "9" "*" "*" "1-5"
  [ "$status" -eq 1 ]
  [[ "$output" == *"not translatable to schtasks"* ]]
}
