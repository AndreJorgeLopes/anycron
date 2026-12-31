#!/usr/bin/env bash
# lib/schedule.sh — cron field parsing, --every normalization, per-backend translators

# _cron_field_is_wildcard <field>
# True (exit 0) iff the field is exactly "*".
_cron_field_is_wildcard() {
  [[ "$1" == "*" ]]
}

# _cron_field_values <field> <min> <max>
# Prints the resolved list of concrete values for one cron field, space-separated.
# Supports: "*", "*/N", "a-b", "a-b/N", "a,b,c", "a".
_cron_field_values() {
  local field="$1" fmin="$2" fmax="$3"
  local range="$field" step=1

  if [[ "$field" == */* ]]; then
    step="${field#*/}"
    range="${field%/*}"
  fi

  if [[ "$range" == *,* ]]; then
    echo "$range" | tr ',' ' '
    return 0
  fi

  local base_min base_max
  if [[ "$range" == "*" ]]; then
    base_min="$fmin"; base_max="$fmax"
  elif [[ "$range" == *-* ]]; then
    base_min="${range%-*}"; base_max="${range#*-}"
  else
    base_min="$range"; base_max="$range"
  fi

  local v="$base_min"
  local -a values=()
  while (( v <= base_max )); do
    values+=("$v")
    v=$(( v + step ))
  done
  echo "${values[*]}"
}

# _cron_parse <"min hour dom month dow">
# Splits a 5-field cron expression into 5 lines (one field per line).
_cron_parse() {
  local expr="$1"
  local -a fields
  read -ra fields <<< "$expr"
  if [[ "${#fields[@]}" -ne 5 ]]; then
    echo "invalid cron expression: expected 5 fields, got ${#fields[@]}" >&2
    return 1
  fi
  printf '%s\n' "${fields[@]}"
}

# _every_to_cron <N><m|h>
# Normalizes --every into an equivalent 5-field cron expression.
_every_to_cron() {
  local spec="$1" n unit
  if [[ "$spec" =~ ^([0-9]+)(m|h)$ ]]; then
    n="${BASH_REMATCH[1]}"; unit="${BASH_REMATCH[2]}"
  else
    echo "invalid --every value: $spec (expected <N>m or <N>h)" >&2
    return 1
  fi

  if [[ "$unit" == "m" ]]; then
    if (( n < 1 || n > 59 )); then
      echo "--every minutes must be between 1 and 59" >&2
      return 1
    fi
    echo "*/${n} * * * *"
  else
    if (( n < 1 || n > 23 )); then
      echo "--every hours must be between 1 and 23" >&2
      return 1
    fi
    echo "0 */${n} * * *"
  fi
}

# _cartesian_dicts <key1> <key2> ... -- <"values1"> <"values2"> ...
# Emits one "<dict>...</dict>" per combination across the given key/value-set pairs.
_cartesian_dicts() {
  local -a keys=()
  while [[ "$1" != "--" ]]; do keys+=("$1"); shift; done
  shift
  local -a valuesets=("$@")

  local -a combos=("")
  local idx
  for idx in "${!keys[@]}"; do
    local key="${keys[$idx]}"
    local -a vals
    read -ra vals <<< "${valuesets[$idx]}"
    local -a new_combos=()
    local combo v
    for combo in "${combos[@]}"; do
      for v in "${vals[@]}"; do
        new_combos+=("${combo}<key>${key}</key><integer>${v}</integer>")
      done
    done
    combos=("${new_combos[@]}")
  done

  local c
  for c in "${combos[@]}"; do
    echo "<dict>${c}</dict>"
  done
}

# _launchd_calendar_dicts <minute> <hour> <dom> <month> <dow>
# Translates a 5-field cron expression into launchd StartCalendarInterval dict lines.
# ALL FIVE fields participate — a wildcard field is omitted (matches any), a concrete
# field expands into the cartesian product. Dropping any concrete field silently changes
# the schedule (e.g. dropping a weekday range turns "weekdays at 9am" into "every day at
# 9am"), so every non-wildcard field must contribute a key.
_launchd_calendar_dicts() {
  local minute="$1" hour="$2" dom="$3" month="$4" dow="$5"
  local -a keys=() valuesets=()

  if ! _cron_field_is_wildcard "$minute"; then
    keys+=("Minute"); valuesets+=("$(_cron_field_values "$minute" 0 59)")
  fi
  if ! _cron_field_is_wildcard "$hour"; then
    keys+=("Hour"); valuesets+=("$(_cron_field_values "$hour" 0 23)")
  fi
  if ! _cron_field_is_wildcard "$dom"; then
    keys+=("Day"); valuesets+=("$(_cron_field_values "$dom" 1 31)")
  fi
  if ! _cron_field_is_wildcard "$month"; then
    keys+=("Month"); valuesets+=("$(_cron_field_values "$month" 1 12)")
  fi
  if ! _cron_field_is_wildcard "$dow"; then
    keys+=("Weekday"); valuesets+=("$(_cron_field_values "$dow" 0 7)")
  fi

  if [[ "${#keys[@]}" -eq 0 ]]; then
    echo "<dict></dict>"
    return 0
  fi

  _cartesian_dicts "${keys[@]}" -- "${valuesets[@]}"
}

# _cron_field_to_systemd <field>
# Converts one cron field (minute/hour/dom/month) to systemd calendar syntax.
# Cron "-" ranges become systemd ".."; cron "*/N" becomes systemd "0/N" (v1 only
# translates "*/N", not "a-b/N").
_cron_field_to_systemd() {
  local field="$1"
  case "$field" in
    "*") echo "*" ;;
    "*"/*)
      local step="${field#*/}"
      echo "0/${step}"
      ;;
    *-*) echo "${field/-/..}" ;;
    *) echo "$field" ;;
  esac
}

# _cron_dow_to_systemd <dow-field>
# Converts cron's numeric 0-7 (0 and 7 both Sunday) day-of-week field into systemd's
# named-weekday syntax (Mon..Fri, Mon,Wed,Fri, etc) — systemd OnCalendar has no numeric
# weekday form.
_cron_dow_to_systemd() {
  local field="$1"
  if [[ "$field" == "*" ]]; then echo "*"; return 0; fi

  local -a names=(Sun Mon Tue Wed Thu Fri Sat Sun)
  local -a parts out=()
  IFS=',' read -ra parts <<< "$field"
  local part
  for part in "${parts[@]}"; do
    if [[ "$part" == *-* ]]; then
      local a="${part%-*}" b="${part#*-}"
      out+=("${names[$a]}..${names[$b]}")
    else
      out+=("${names[$part]}")
    fi
  done
  local IFS=','
  echo "${out[*]}"
}

# _systemd_oncalendar <minute> <hour> <dom> <month> <dow>
# Translates a 5-field cron expression into one systemd OnCalendar= value. systemd
# parses its own calendar syntax natively (unlike launchd, no cartesian expansion is
# needed here); Persistent=true is set separately in the unit file by the systemd
# backend, not here.
_systemd_oncalendar() {
  local minute="$1" hour="$2" dom="$3" month="$4" dow="$5"
  local sys_min sys_hour sys_dom sys_month sys_dow

  sys_min="$(_cron_field_to_systemd "$minute")"
  sys_hour="$(_cron_field_to_systemd "$hour")"
  sys_dom="$(_cron_field_to_systemd "$dom")"
  sys_month="$(_cron_field_to_systemd "$month")"
  sys_dow="$(_cron_dow_to_systemd "$dow")"

  if [[ "$sys_dow" == "*" ]]; then
    echo "*-${sys_month}-${sys_dom} ${sys_hour}:${sys_min}:00"
  else
    echo "${sys_dow} *-${sys_month}-${sys_dom} ${sys_hour}:${sys_min}:00"
  fi
}

# _cron_line <minute> <hour> <dom> <month> <dow>
# The 5-field cron expression IS crontab's native format — no translation.
_cron_line() {
  echo "$1 $2 $3 $4 $5"
}

# _schtasks_schedule_flags <minute> <hour> <dom> <month> <dow>
# Translates a 5-field cron expression into schtasks flags, restricted to the shapes
# schtasks can express natively: every-N-minutes, every-N-hours, daily HH:MM, and
# weekly-on-one-day HH:MM. Anything else is a translation error, not a silent
# approximation.
_schtasks_schedule_flags() {
  local minute="$1" hour="$2" dom="$3" month="$4" dow="$5"

  if [[ "$dom" == "*" && "$month" == "*" ]]; then
    if [[ "$minute" == \*/* && "$hour" == "*" && "$dow" == "*" ]]; then
      echo "/sc minute /mo ${minute#*/}"
      return 0
    fi
    if [[ "$minute" == "0" && "$hour" == \*/* && "$dow" == "*" ]]; then
      echo "/sc hourly /mo ${hour#*/}"
      return 0
    fi
    if [[ "$minute" =~ ^[0-9]+$ && "$hour" =~ ^[0-9]+$ ]]; then
      local hh mm
      hh="$(printf '%02d' "$hour")"
      mm="$(printf '%02d' "$minute")"
      if [[ "$dow" == "*" ]]; then
        echo "/sc daily /st ${hh}:${mm}"
        return 0
      fi
      if [[ "$dow" =~ ^[0-9]+$ ]]; then
        local -a names=(SUN MON TUE WED THU FRI SAT SUN)
        echo "/sc weekly /d ${names[$dow]} /st ${hh}:${mm}"
        return 0
      fi
    fi
  fi

  echo "cron expression not translatable to schtasks; supported: every-N-minutes, every-N-hours, daily HH:MM, weekly DOW HH:MM" >&2
  return 1
}
