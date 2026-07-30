#!/usr/bin/env bash
# install.sh — copy anycron to ~/.local/{bin,share/anycron}
set -euo pipefail

PREFIX="${PREFIX:-$HOME/.local}"
SHARE_DIR="${PREFIX}/share/anycron"
BIN_DIR="${PREFIX}/bin"

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

mkdir -p "$SHARE_DIR" "$BIN_DIR"
cp -R "${SRC_DIR}/lib" "$SHARE_DIR/"
cp "${SRC_DIR}/bin/anycron" "$SHARE_DIR/anycron"
chmod +x "$SHARE_DIR/anycron"

ln -sf "${SHARE_DIR}/anycron" "${BIN_DIR}/anycron"

echo "anycron installed to ${BIN_DIR}/anycron (make sure ${BIN_DIR} is on PATH)"
