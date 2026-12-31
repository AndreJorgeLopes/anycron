#!/usr/bin/env bash
# lib/backend_cron.sh — crontab fallback backend (Linux without systemd, other POSIX)

_backend_cron_is_available() {
  command -v crontab >/dev/null 2>&1
}

# _backend_cron_dump <dest>
# Writes the current user crontab to <dest>. An absent crontab becomes an empty file;
# any other crontab error is printed and returned.
_backend_cron_dump() {
  local dest="$1"
  local err
  if err="$(crontab -l 2>&1 > "$dest")"; then
    return 0
  fi
  if printf '%s' "$err" | grep -qi "no crontab"; then
    : > "$dest"
    return 0
  fi
  [[ -n "$err" ]] && printf '%s\n' "$err" >&2
  return 1
}

# _backend_cron_install <name> <cron_expr> <launcher> <native_id>
_backend_cron_install() {
  local name="$1" cron_expr="$2" launcher="$3" native_id="$4"

  local fields minute hour dom month dow
  fields="$(_cron_parse "$cron_expr")" || return 1
  { read -r minute; read -r hour; read -r dom; read -r month; read -r dow; } <<< "$fields"

  local schedule
  schedule="$(_cron_line "$minute" "$hour" "$dom" "$month" "$dow")" || return 1

  local marker="# anycron:${name}"
  local command_line="${schedule} \"${launcher}\" _run-job \"${name}\" ${marker}"

  local existing new
  existing="$(mktemp "${TMPDIR:-/tmp}/anycron-current.XXXXXX")" || return 1
  if ! _backend_cron_dump "$existing"; then
    rm -f "$existing"
    return 1
  fi

  new="$(mktemp "${TMPDIR:-/tmp}/anycron-next.XXXXXX")" || { rm -f "$existing"; return 1; }
  if [[ -s "$existing" ]]; then
    grep -vE "# anycron:${name}\$" "$existing" > "$new" || true
  fi
  printf '%s\n' "$command_line" >> "$new"

  if ! crontab "$new"; then
    rm -f "$existing" "$new"
    echo "crontab update failed" >&2
    return 1
  fi
  rm -f "$existing" "$new"
  return 0
}

# _backend_cron_remove <name> <native_id>
_backend_cron_remove() {
  local name="$1" native_id="$2"

  local existing new
  existing="$(mktemp "${TMPDIR:-/tmp}/anycron-current.XXXXXX")" || return 1
  if ! _backend_cron_dump "$existing"; then
    rm -f "$existing"
    return 1
  fi

  if ! grep -qE "# anycron:${name}\$" "$existing"; then
    rm -f "$existing"
    return 0
  fi

  new="$(mktemp "${TMPDIR:-/tmp}/anycron-next.XXXXXX")" || { rm -f "$existing"; return 1; }
  grep -vE "# anycron:${name}\$" "$existing" > "$new" || true
  if ! crontab "$new"; then
    rm -f "$existing" "$new"
    echo "crontab update failed" >&2
    return 1
  fi
  rm -f "$existing" "$new"
  return 0
}

# _backend_cron_status <name> <native_id>
_backend_cron_status() {
  local name="$1" native_id="$2"
  if crontab -l 2>/dev/null | grep -qE "# anycron:${name}\$"; then
    echo "present"
    return 0
  fi
  return 1
}
