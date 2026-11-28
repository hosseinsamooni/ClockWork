# ClockWork

![CI](https://github.com/hosseinsamooni/ClockWork/actions/workflows/ci.yml/badge.svg) ![macOS](https://img.shields.io/badge/macOS-14%2B-blue) ![Swift](https://img.shields.io/badge/Swift-6.0%2B-orange) ![License](https://img.shields.io/badge/license-MIT-green)

A lightweight macOS Menu Bar app, CLI (`clockwork`), and Raycast Script Commands suite to view and manage macOS **Date & Time**, **Time Zone**, **NTP Source**, **24-Hour Time**, and **System Region** from one place.

## Features

- **Menu Bar App (`ClockWork.app`)**:
  - Lives in the menu bar (`LSUIElement`) as an icon-only `clock` item with a live-updating clock inside the popover respecting your 12h/24h and time zone settings.
  - Toggle **Set time and date automatically** and configure the **NTP server** (presets like `time.apple.com`, `time.google.com`, `time.cloudflare.com`, `pool.ntp.org`, or any custom host).
  - Set **manual Date & Time** when automatic time is disabled.
  - Toggle **24-hour time**.
  - Toggle **Set time zone automatically using your current location**.
  - Search and select any **Time Zone City** (e.g. `America/New_York`, `Tokyo`, `London`).
  - Search and select **System Region** (e.g. `United Kingdom (GB)`, `United States (US)`) while preserving your primary Display Language.
  - Supports `clockwork://refresh` and `clockwork://open` URL schemes.
- **CLI (`clockwork`)**: Scriptable command-line interface for all settings, including `--json` status output.
- **Raycast Script Commands (`raycast-scripts/`)**: Ready-to-use Raycast scripts for instant keyboard-driven control.

## Requirements

- macOS 14.0 (Sonoma) or later
- Swift 6.0+ (Xcode 16+ or Swift toolchain)

## Building & Installing

Build the release `.app` bundle at `dist/ClockWork.app`:

```bash
./scripts/build-app.sh
```

Build and install `ClockWork.app` to `/Applications` (or `~/Applications`) and symlink the `clockwork` CLI to `~/.local/bin/clockwork`:

```bash
./scripts/build-app.sh --install
```

Launch the menu bar app:

```bash
open /Applications/ClockWork.app
```

## Using the `clockwork` CLI

```bash
# Show current Date & Time, Time Zone, Region, 24h & NTP status
clockwork status
clockwork status --json

# Toggle or set automatic date & time
clockwork auto-time on
clockwork auto-time off
clockwork auto-time toggle

# Set NTP time server
clockwork ntp time.apple.com
clockwork ntp time.cloudflare.com

# Set manual date & time (when auto-time is off)
clockwork datetime "2026-11-27 14:30:00"

# Toggle or set 24-hour time
clockwork 24h on
clockwork 24h off
clockwork 24h toggle

# Toggle or set automatic time zone
clockwork auto-tz on
clockwork auto-tz off
clockwork auto-tz toggle

# Set time zone by IANA identifier or city name
clockwork timezone America/New_York
clockwork timezone Tokyo

# Set system region by region code, country name, or locale identifier
clockwork region GB
clockwork region "United Kingdom"
clockwork region en_US
clockwork region fa_IR

# Search available time zones and regions
clockwork list-timezones [query]
clockwork list-regions [query]
```

> **Note on Permissions**: Reading system state requires no elevated privileges. Changing 24-hour time or system region writes to user preferences without sudo. Changing system-wide date/time, NTP source, or time zone prompts for administrator authorization (Touch ID / password) via macOS.

## Adding `raycast-scripts/` to Raycast

1. Build and install ClockWork (`./scripts/build-app.sh --install`), or ensure `clockwork` is built at `./.build/release/clockwork`.
2. Open **Raycast Settings** → **Extensions** → **Script Commands** (or click **+** → **Add Script Directory**).
3. Select the `raycast-scripts/` folder inside this repository.
4. Search for any of the ClockWork commands in Raycast:

| Script | Raycast Title | Description |
| --- | --- | --- |
| `clockwork-status.sh` | ClockWork Status | Show current Date & Time, Time Zone, Region, 24h & NTP status |
| `clockwork-set-timezone.sh` | Set Time Zone | Set time zone by IANA ID or city (e.g. `America/New_York`, `Tokyo`) |
| `clockwork-set-region.sh` | Set System Region | Set system region by code, country, or locale (e.g. `GB`, `United Kingdom`, `en_GB`) |
| `clockwork-toggle-24h.sh` | Toggle 24-Hour Time | Toggle, enable (`on`), or disable (`off`) 24-hour time |
| `clockwork-toggle-auto-time.sh` | Toggle Automatic Date & Time | Toggle, enable, or disable automatic date & time |
| `clockwork-toggle-auto-timezone.sh` | Toggle Automatic Time Zone | Toggle, enable, or disable automatic time zone |
| `clockwork-set-ntp.sh` | Set NTP Time Source | Set the NTP server host (e.g. `time.apple.com`) |
| `clockwork-set-datetime.sh` | Set Manual Date & Time | Set manual date & time (`YYYY-MM-DD HH:MM:SS`) |

## Development

```bash
swift build          # build all targets
swift test           # run the test suite
./scripts/setup-hooks.sh   # enable the repo's git hooks
```

Issues and specs are tracked as local markdown files under `.scratch/<feature>/`, as described in [`AGENTS.md`](AGENTS.md).

## License

ClockWork is released under the MIT License. See [`LICENSE`](LICENSE).
