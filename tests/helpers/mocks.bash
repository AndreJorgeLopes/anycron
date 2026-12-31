#!/usr/bin/env bash
# tests/helpers/mocks.bash — fake-binary generator for backend unit tests

# mock_cmd_with_args <cmd> [exit_code] [stdout]
# Creates a stub executable in MOCK_DIR that appends its argv to
# <BATS_TEST_TMPDIR>/<cmd>.args (one call per line), captures anything piped to its
# stdin into <BATS_TEST_TMPDIR>/<cmd>.stdin, prints stdout, exits with exit_code.
mock_cmd_with_args() {
  local cmd="$1" exit_code="${2:-0}" stdout="${3:-}"
  cat > "${MOCK_DIR}/${cmd}" <<EOF
#!/usr/bin/env bash
echo "\$@" >> "${BATS_TEST_TMPDIR}/${cmd}.args"
cat > "${BATS_TEST_TMPDIR}/${cmd}.stdin" 2>/dev/null || true
echo "${stdout}"
exit ${exit_code}
EOF
  chmod +x "${MOCK_DIR}/${cmd}"
}

# assert_mock_called_with <cmd> <expected_substring>
assert_mock_called_with() {
  local cmd="$1" expected="$2"
  local args_file="${BATS_TEST_TMPDIR}/${cmd}.args"
  [ -f "$args_file" ]
  grep -qF -- "$expected" "$args_file"
}
