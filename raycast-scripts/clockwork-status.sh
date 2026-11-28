#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title ClockWork Status
# @raycast.mode fullOutput

# Optional parameters:
# @raycast.icon 🕒
# @raycast.packageName ClockWork
# @raycast.description Show current Date & Time, Time Zone, Region, 24h & NTP status

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

find_clockwork() {
  local candidates=(
    "/usr/local/bin/clockwork"
    "$HOME/.local/bin/clockwork"
    "/Applications/ClockWork.app/Contents/MacOS/clockwork-cli"
    "$HOME/Applications/ClockWork.app/Contents/MacOS/clockwork-cli"
    "$SCRIPT_DIR/../.build/release/clockwork"
    "./.build/release/clockwork"
  )
  for bin in "${candidates[@]}"; do
    if [[ -x "$bin" ]]; then
      echo "$bin"
      return 0
    fi
  done
  if command -v clockwork >/dev/null 2>&1; then
    command -v clockwork
    return 0
  fi
  return 1
}

if ! CLOCKWORK="$(find_clockwork)"; then
  echo "Error: clockwork CLI not found. Build or install ClockWork first (./scripts/build-app.sh --install)." >&2
  exit 1
fi

"$CLOCKWORK" status
