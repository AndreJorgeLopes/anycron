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
