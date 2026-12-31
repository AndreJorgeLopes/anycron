#!/usr/bin/env bash
# lib/backend_systemd.sh — Linux systemd user timer backend

_backend_systemd_is_available() {
  command -v systemctl >/dev/null 2>&1 || return 1
  local state
  state="$(systemctl --user is-system-running 2>/dev/null || true)"
  [[ "$state" == "running" || "$state" == "degraded" ]]
}

# _backend_systemd_install <name> <cron_expr> <launcher> <native_id>
_backend_systemd_install() {
  local name="$1" cron_expr="$2" launcher="$3" native_id="$4"

  local fields minute hour dom month dow
  fields="$(_cron_parse "$cron_expr")" || return 1
  { read -r minute; read -r hour; read -r dom; read -r month; read -r dow; } <<< "$fields"

  local oncalendar
  oncalendar="$(_systemd_oncalendar "$minute" "$hour" "$dom" "$month" "$dow")" || return 1

  local unit_dir="${HOME}/.config/systemd/user"
  mkdir -p "$unit_dir"
  local service="${unit_dir}/${native_id}.service"
  local timer="${unit_dir}/${native_id}.timer"

  cat > "$service" <<EOF
[Unit]
Description=anycron job ${name}

[Service]
Type=oneshot
ExecStart=${launcher} _run-job ${name}
EOF

  cat > "$timer" <<EOF
[Unit]
Description=anycron timer for job ${name}

[Timer]
OnCalendar=${oncalendar}
Persistent=true
Unit=${native_id}.service

[Install]
WantedBy=timers.target
EOF

  if ! systemctl --user daemon-reload >/dev/null 2>&1; then
    rm -f "$service" "$timer"
    echo "systemctl --user daemon-reload failed" >&2
    return 1
  fi
  if ! systemctl --user enable "${native_id}.timer" >/dev/null 2>&1; then
    rm -f "$service" "$timer"
    systemctl --user daemon-reload >/dev/null 2>&1 || true
    echo "systemctl --user enable failed for ${native_id}.timer" >&2
    return 1
  fi
  if ! systemctl --user restart "${native_id}.timer" >/dev/null 2>&1; then
    systemctl --user disable "${native_id}.timer" >/dev/null 2>&1 || true
    rm -f "$service" "$timer"
    systemctl --user daemon-reload >/dev/null 2>&1 || true
    echo "systemctl --user restart failed for ${native_id}.timer" >&2
    return 1
  fi
  return 0
}

# _backend_systemd_remove <name> <native_id>
_backend_systemd_remove() {
  local name="$1" native_id="$2"
  local unit_dir="${HOME}/.config/systemd/user"
  local service="${unit_dir}/${native_id}.service"
  local timer="${unit_dir}/${native_id}.timer"

  if command -v systemctl >/dev/null 2>&1; then
    systemctl --user disable --now "${native_id}.timer" >/dev/null 2>&1 || true
  fi
  rm -f "$service" "$timer"
  if command -v systemctl >/dev/null 2>&1; then
    if ! systemctl --user daemon-reload >/dev/null 2>&1; then
      echo "systemctl --user daemon-reload failed" >&2
      return 1
    fi
  fi
  return 0
}

# _backend_systemd_status <name> <native_id>
_backend_systemd_status() {
  local name="$1" native_id="$2"
  local state
  state="$(systemctl --user is-active "${native_id}.timer" 2>/dev/null || true)"
  if [[ "$state" == "active" ]]; then
    echo "active"
    return 0
  fi
  return 1
}
