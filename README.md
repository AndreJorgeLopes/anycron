# anycron

Cross-platform native scheduler CLI for one user's recurring jobs. anycron is not a daemon. Each job becomes a native OS schedule entry: a launchd LaunchAgent on macOS, a systemd user timer on Linux, or a crontab line when systemd is not available.

The design is in [`docs/design/2026-07-30-anycron.md`](docs/design/2026-07-30-anycron.md).

## Install

Requirements: bash and one of the native schedulers listed under [Backends](#backends).

```sh
./install.sh
```

`install.sh` copies anycron to `~/.local/share/anycron`, links `~/.local/bin/anycron`, and prints a PATH reminder. Set `PREFIX` to change the install prefix:

```sh
PREFIX="$HOME/.local" ./install.sh
```

For development, `make link` links the repository checkout into `~/.local/bin/anycron`.

### Linux systemd user timers

A systemd user timer stops at logout unless lingering is enabled for the user. On an interactive terminal, `install.sh` asks before enabling it. You can also run:

```sh
loginctl enable-linger "$USER"
```

`install.sh` never uses sudo.

## Usage

```text
anycron add <name> --every <N><m|h> --command "<command>"
anycron add <name> --cron "<min> <hour> <dom> <month> <dow>" --command "<command>"
anycron list
anycron status <name>
anycron remove <name>
```

- `<name>` matches `[a-zA-Z0-9_-]+`.
- `--every` accepts minutes (`1` to `59`, for example `5m`) and hours (`1` to `23`, for example `3h`).
- `--cron` accepts 5 fields: minute, hour, day of month, month, day of week (`0` or `7` is Sunday).
- `--every` and `--cron` are mutually exclusive. Exactly one is required.
- `--command` is one shell string. At trigger time, anycron runs it with `eval` from bash, appends stdout and stderr to `~/.anycron/logs/<name>.log`, and changes to the directory where `anycron add` ran.
- anycron captures the current `PATH` at add time and restores it at trigger time. A job can then find tools that are missing from the scheduler's minimal `PATH`.

Examples:

```sh
anycron add backup --every 1h --command "scripts/backup.sh"
anycron add weekday-check --cron "0 9 * * 1-5" --command "echo check"
anycron list
anycron status weekday-check
tail -f ~/.anycron/logs/weekday-check.log
anycron remove weekday-check
```

## How a job runs

Each native schedule entry runs:

```text
<installed-anycron-path> _run-job <name>
```

`_run-job` reads the job registry, sets `PATH`, changes directory, runs the command, and appends output to `~/.anycron/logs/<name>.log`. The scheduler entry is only a trigger, so every backend uses the same execution and logging path.

## Backends

anycron picks the backend on each `add`, `remove`, and `status` call:

| OS | Condition | Backend | Native entry |
|---|---|---|---|
| macOS | always | launchd | `~/Library/LaunchAgents/com.anycron.<name>.plist` |
| Linux | `systemctl --user is-system-running` prints `running` or `degraded` | systemd | `~/.config/systemd/user/anycron-<name>.service` and `.timer` |
| Linux | no usable systemd user manager | cron | crontab line with `# anycron:<name>` marker |
| Windows bash / WSL | always | schtasks | not implemented in this MVP; `anycron add` fails with a clear error |

Details:

- **launchd** uses `StartCalendarInterval`, not `StartInterval`. `StartCalendarInterval` fires on wake when a run was missed during sleep; `StartInterval` can miss that run.
- **systemd** uses `OnCalendar` and `Persistent=true`. A missed run fires once at the next boot.
- **cron** keeps existing crontab lines and uses the `# anycron:<name>` marker for idempotent add and remove. The cron daemon must be running.
- **schtasks** is out of scope for this MVP. `anycron add` prints a clear error and writes no registry entry.

## Job registry and logs

- `~/.anycron/jobs/<name>/meta`: `key=value` metadata (working directory, schedule, backend, native id, PATH fallback, creation time).
- `~/.anycron/jobs/<name>/command`: raw command string.
- `~/.anycron/logs/<name>.log`: command stdout and stderr, appended on every run.

`anycron status <name>` prints the registry fields and the live backend state. If the registry entry exists but the OS-side job is missing, it reports the job as orphaned and tells you to run `anycron remove <name>`.

## Limits

- Not a daemon. anycron installs a native OS scheduler entry and exits.
- Not a full cron engine. `--cron` supports the common 5-field syntax that the selected backend can express. There are no seconds fields, `@reboot`, `@daily` aliases, or environment setup inside the cron string.
- `--every` accepts only minutes (`1` to `59`) and hours (`1` to `23`). Use `--cron` for fixed times or weekday schedules.
- All schedules are user-level. anycron never uses sudo and never installs system-level units or LaunchDaemons.
- Windows schtasks is not implemented in this MVP. `anycron add` on Windows bash or WSL fails with a clear message and does not write a registry entry.
- Log files are appended without rotation.
- Linux systemd user timers need `loginctl enable-linger "$USER"` to keep running after logout.
- systemd, launchd, and cron fire on wall-clock boundaries (for example, every 5 minutes at `:00`, `:05`, `:10`). A future schtasks backend would count intervals from task registration, so its phase would differ on Windows.
- anycron does not detect that a command failed. It records the command output in the log. Have the command report errors or write a status file if you need alerts.
- Re-adding the same job name replaces its schedule and command on the same backend. If the selected backend changes between `add` calls (for example, systemd becomes available after an earlier cron fallback install), remove the old job first with `anycron remove <name>`.

## Tests

Tests use [bats-core](https://github.com/bats-core/bats-core) (bats 1.14 or later).

```sh
make test              # unit and integration tests
make test-unit         # unit tests with mocked systemctl and crontab
make test-integration  # CLI tests, plus real launchd/systemd tests on the matching OS
```

Real launchd tests run only on macOS. Real systemd tests run only on Linux with a user systemd manager. Tests for the other OS skip.

## Layout

```text
bin/anycron                          CLI, backend selection, _run-job
lib/util.sh                          path resolution, PATH fallback, log path
lib/registry.sh                      ~/.anycron/jobs/<name>/{meta,command} read/write
lib/schedule.sh                      --every/--cron parsing and per-backend translators
lib/backend_launchd.sh               macOS LaunchAgent backend
lib/backend_systemd.sh               Linux systemd user timer backend
lib/backend_cron.sh                  crontab fallback backend
lib/backend_schtasks.sh              Windows stub (not implemented in MVP)
tests/unit/                          pure-function and mocked-backend tests
tests/integration/                   CLI tests and real-scheduler tests
install.sh                           install to ~/.local/{bin,share/anycron}
```
