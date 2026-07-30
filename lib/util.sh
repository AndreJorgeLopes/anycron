#!/usr/bin/env bash
# lib/util.sh — absolute path resolution, PATH capture, log path helper
#
# `command -v <tool>` can return a RELATIVE path when PATH has a relative entry, and
# any code invoked from cron/launchd/systemd/schtasks needs an ABSOLUTE, stable target.
# This is gotcha #2/#3 from the parent devflow research, solved once here.

# _anycron_launcher_path
# Absolute path to the running anycron script. ANYCRON_ROOT is set by bin/anycron
# itself (from its own BASH_SOURCE[0]) before this lib is sourced, so this always
# reflects wherever anycron is actually running from — the repo checkout in dev, or
# the installed location under ~/.local/share/anycron after install.sh.
_anycron_launcher_path() {
  echo "${ANYCRON_ROOT}/bin/anycron"
}

# _anycron_path_fallback
# Captures the invoking shell's current PATH, prefixed onto a sane platform fallback
# chain, so a job invoked under cron/launchd's minimal PATH can still find user tools.
_anycron_path_fallback() {
  echo "${PATH}:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
}

# _anycron_log_path <name>
_anycron_log_path() {
  echo "${HOME}/.anycron/logs/$1.log"
}
