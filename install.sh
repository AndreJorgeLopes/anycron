#!/usr/bin/env bash
# install.sh — copy anycron to ~/.local/{bin,share/anycron}
set -euo pipefail

PREFIX="${PREFIX:-$HOME/.local}"
SHARE_DIR="${PREFIX}/share/anycron"
BIN_DIR="${PREFIX}/bin"

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

mkdir -p "$SHARE_DIR" "$BIN_DIR"
# Preserve the bin/+lib/ layout under SHARE_DIR (don't flatten) — bin/anycron resolves
# its own lib/ directory as a sibling of its own bin/ dir via ANYCRON_ROOT, so the
# installed copy must keep the same relative shape as the repo checkout.
cp -R "${SRC_DIR}/lib" "$SHARE_DIR/"
mkdir -p "$SHARE_DIR/bin"
cp "${SRC_DIR}/bin/anycron" "$SHARE_DIR/bin/anycron"
chmod +x "$SHARE_DIR/bin/anycron"

ln -sf "${SHARE_DIR}/bin/anycron" "${BIN_DIR}/anycron"

echo "anycron installed to ${BIN_DIR}/anycron (make sure ${BIN_DIR} is on PATH)"
