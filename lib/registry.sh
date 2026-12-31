#!/usr/bin/env bash
# lib/registry.sh — flat-file job registry, ~/.anycron/jobs/<name>/{meta,command}
#
# No JSON: jq/python3 are not guaranteed present on stock macOS or a Windows Git Bash
# host, and this tool has to run cleanly on both. One directory per job, two files —
# `command` holds the raw command bytes with NO escaping (so it can be `eval`'d
# directly by _run-job), `meta` holds simple key=value metadata.

_registry_dir() { echo "${HOME}/.anycron/jobs/$1"; }

# _registry_exists <name>
_registry_exists() {
  [[ -d "$(_registry_dir "$1")" ]]
}

# _registry_add <name> <command> <working_dir> <schedule_type> <schedule_raw> <backend> <native_id> <path_fallback> <created_at>
_registry_add() {
  local name="$1" command="$2" working_dir="$3" schedule_type="$4" schedule_raw="$5"
  local backend="$6" native_id="$7" path_fallback="$8" created_at="$9"
  local dir; dir="$(_registry_dir "$name")"
  mkdir -p "$dir"

  printf '%s' "$command" > "${dir}/command"

  cat > "${dir}/meta" <<EOF
working_directory=${working_dir}
schedule_type=${schedule_type}
schedule_raw=${schedule_raw}
backend=${backend}
native_id=${native_id}
path_fallback=${path_fallback}
created_at=${created_at}
EOF
}

# _registry_remove <name>
_registry_remove() {
  rm -rf "$(_registry_dir "$1")"
}

# _registry_get_field <name> <field>
_registry_get_field() {
  local name="$1" field="$2"
  local meta; meta="$(_registry_dir "$name")/meta"
  [[ -f "$meta" ]] || return 1
  local line
  line="$(grep "^${field}=" "$meta" | head -1)"
  [[ -n "$line" ]] || return 1
  echo "${line#*=}"
}

# _registry_get_command <name>
_registry_get_command() {
  local cmd_file; cmd_file="$(_registry_dir "$1")/command"
  [[ -f "$cmd_file" ]] || return 1
  cat "$cmd_file"
}

# _registry_list
# Prints one job name per line.
_registry_list() {
  local jobs_dir="${HOME}/.anycron/jobs"
  [[ -d "$jobs_dir" ]] || return 0
  local d
  for d in "$jobs_dir"/*/; do
    [[ -d "$d" ]] || continue
    basename "$d"
  done
}
