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
