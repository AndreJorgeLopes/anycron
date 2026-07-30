#!/usr/bin/env bash
# tests/helpers/common.bash — shared setup/teardown for all bats tests

_ANYCRON_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

_common_setup() {
  ANYCRON_ROOT="$_ANYCRON_ROOT"
  export ANYCRON_ROOT

  # Isolate HOME so registry/log tests never touch the real ~/.anycron
  export _ORIGINAL_HOME="$HOME"
  export HOME="${BATS_TEST_TMPDIR}/home"
  mkdir -p "$HOME"

  # Mocks directory, prepended to PATH for backend unit tests
  MOCK_DIR="${BATS_TEST_TMPDIR}/mocks"
  mkdir -p "$MOCK_DIR"
  _ORIGINAL_PATH="$PATH"
  export PATH="${MOCK_DIR}:${PATH}"
}

_common_teardown() {
  HOME="$_ORIGINAL_HOME"
  PATH="$_ORIGINAL_PATH"
  export HOME PATH
}

source_lib() {
  local lib_name="$1"
  source "${ANYCRON_ROOT}/lib/${lib_name}"
}
