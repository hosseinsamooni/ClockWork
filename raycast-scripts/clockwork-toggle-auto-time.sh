#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Toggle Automatic Date & Time
# @raycast.mode compact

# Optional parameters:
# @raycast.icon ⏱️
# @raycast.packageName ClockWork
# @raycast.description Toggle or set automatic date and time synchronization
# @raycast.argument1 { "type": "dropdown", "placeholder": "Action (optional)", "optional": true, "data": [{"title": "Toggle", "value": "toggle"}, {"title": "On", "value": "on"}, {"title": "Off", "value": "off"}] }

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
  echo "Error: clockwork CLI not found. Build or install ClockWork first." >&2
  exit 1
fi

ACTION="${1:-toggle}"
"$CLOCKWORK" auto-time "$ACTION"
(pgrep -x ClockWork >/dev/null 2>&1 || pgrep -x ClockWorkApp >/dev/null 2>&1) && open -g "clockwork://refresh" >/dev/null 2>&1 || true
