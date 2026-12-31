#!/usr/bin/env bash
# lib/backend_launchd.sh — macOS launchd LaunchAgent backend

_backend_launchd_is_available() {
  [[ "$(uname -s)" == "Darwin" ]] && command -v launchctl >/dev/null 2>&1
}

_backend_launchd_plist_path() {
  echo "${HOME}/Library/LaunchAgents/$1.plist"
}

# _backend_launchd_install <name> <cron_expr> <launcher> <native_id>
_backend_launchd_install() {
  local name="$1" cron_expr="$2" launcher="$3" native_id="$4"

  local fields minute hour dom month dow
  fields="$(_cron_parse "$cron_expr")" || return 1
  { read -r minute; read -r hour; read -r dom; read -r month; read -r dow; } <<< "$fields"

  local dicts
  dicts="$(_launchd_calendar_dicts "$minute" "$hour" "$dom" "$month" "$dow")" || return 1

  local plist
  plist="$(_backend_launchd_plist_path "$native_id")"
  mkdir -p "$(dirname "$plist")"

  {
    printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>'
    printf '%s\n' '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">'
    printf '%s\n' '<plist version="1.0">'
    printf '%s\n' '<dict>'
    printf '  <key>Label</key><string>%s</string>\n' "$native_id"
    printf '%s\n' '  <key>ProgramArguments</key>'
    printf '%s\n' '  <array>'
    printf '    <string>%s</string>\n' "$launcher"
    printf '%s\n' '    <string>_run-job</string>'
    printf '    <string>%s</string>\n' "$name"
    printf '%s\n' '  </array>'
    printf '%s\n' '  <key>StartCalendarInterval</key>'
    printf '%s\n' '  <array>'
    local line
    while IFS= read -r line; do
      printf '    %s\n' "$line"
    done <<< "$dicts"
    printf '%s\n' '  </array>'
    printf '%s\n' '</dict>'
    printf '%s\n' '</plist>'
  } > "$plist"

  local uid
  uid="$(id -u)"

  # Unload any existing agent with this label so bootstrap is idempotent.
  launchctl bootout "gui/${uid}/${native_id}" >/dev/null 2>&1 || true

  if ! launchctl bootstrap "gui/${uid}" "$plist" >/dev/null 2>&1; then
    # Legacy load for older macOS releases where bootstrap is unavailable.
    launchctl unload "$plist" >/dev/null 2>&1 || true
    if ! launchctl load -w "$plist" >/dev/null 2>&1; then
      rm -f "$plist"
      echo "launchctl failed to load ${native_id}" >&2
      return 1
    fi
  fi
  return 0
}

# _backend_launchd_remove <name> <native_id>
_backend_launchd_remove() {
  local name="$1" native_id="$2"
  local plist
  plist="$(_backend_launchd_plist_path "$native_id")"
  local uid
  uid="$(id -u)"

  if ! launchctl bootout "gui/${uid}/${native_id}" >/dev/null 2>&1; then
    launchctl unload "$plist" >/dev/null 2>&1 || true
  fi
  rm -f "$plist"
  return 0
}

# _backend_launchd_status <name> <native_id>
_backend_launchd_status() {
  local name="$1" native_id="$2"
  local uid
  uid="$(id -u)"
  if launchctl print "gui/${uid}/${native_id}" >/dev/null 2>&1; then
    echo "loaded"
    return 0
  fi
  return 1
}
