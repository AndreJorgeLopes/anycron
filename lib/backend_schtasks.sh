#!/usr/bin/env bash
# lib/backend_schtasks.sh — Windows Scheduled Tasks backend (not implemented in MVP)

_backend_schtasks_is_available() {
  case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*) return 0 ;;
  esac
  grep -qi microsoft /proc/version 2>/dev/null
}

# _backend_schtasks_install <name> <cron_expr> <launcher> <native_id>
_backend_schtasks_install() {
  echo "anycron: Windows schtasks backend is not implemented in this MVP; use Linux (systemd or cron) or macOS (launchd)" >&2
  return 1
}

# _backend_schtasks_remove <name> <native_id>
_backend_schtasks_remove() {
  echo "anycron: Windows schtasks backend is not implemented in this MVP" >&2
  return 1
}

# _backend_schtasks_status <name> <native_id>
_backend_schtasks_status() {
  return 1
}
