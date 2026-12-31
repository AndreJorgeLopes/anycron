#!/usr/bin/env bash
# install.sh — copy anycron to ~/.local/{bin,share/anycron}
set -euo pipefail

PREFIX="${PREFIX:-$HOME/.local}"
SHARE_DIR="${PREFIX}/share/anycron"
BIN_DIR="${PREFIX}/bin"

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Preserve the bin/+lib/ layout under SHARE_DIR (don't flatten) — bin/anycron resolves
# its own lib/ directory as a sibling of its own bin/ dir via ANYCRON_ROOT, so the
# installed copy must keep the same relative shape as the repo checkout.
rm -rf "${SHARE_DIR}/lib"
mkdir -p "${SHARE_DIR}/lib" "${SHARE_DIR}/bin" "${BIN_DIR}"
cp "${SRC_DIR}"/lib/*.sh "${SHARE_DIR}/lib/"
cp "${SRC_DIR}/bin/anycron" "${SHARE_DIR}/bin/anycron"
chmod +x "${SHARE_DIR}/bin/anycron"

ln -sf "${SHARE_DIR}/bin/anycron" "${BIN_DIR}/anycron"

if [[ "$(uname -s)" == "Linux" ]] && command -v loginctl >/dev/null 2>&1; then
  _user="${USER:-$(id -un)}"
  _linger="$(loginctl show-user "$_user" -p Linger 2>/dev/null || true)"
  if [[ "$_linger" != "Linger=yes" ]]; then
    if [[ -t 0 ]]; then
      printf "Enable linger so systemd user timers run without an active login? [y/N] "
      read -r _answer || _answer=""
      if [[ "$_answer" == "y" || "$_answer" == "Y" ]]; then
        loginctl enable-linger "$_user" || echo "warning: loginctl enable-linger failed; run manually: loginctl enable-linger ${_user}" >&2
      fi
    else
      echo "note: systemd user timers stop at logout until linger is enabled: loginctl enable-linger ${_user}"
    fi
  fi
fi

echo "anycron installed to ${BIN_DIR}/anycron (make sure ${BIN_DIR} is on PATH)"
