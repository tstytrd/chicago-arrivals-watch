#!/usr/bin/env bash
# Builds the app, starts the Connect IQ simulator if needed, and loads the app into it.
. "$(dirname "$0")/common.sh"
[ "${1:-}" = "--no-build" ] || "$(dirname "$0")/build.sh"
if ! pgrep -f "simulator" >/dev/null 2>&1; then
  echo "Starting simulator..."
  connectiq &
  sleep 5
fi
monkeydo "$OUT_PRG" "$DEVICE"
