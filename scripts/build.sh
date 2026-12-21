#!/usr/bin/env bash
# Builds the watch app. Pass --release for a release build.
. "$(dirname "$0")/common.sh"
[ -f "$DEV_KEY" ] || { echo "Developer key not found at $DEV_KEY. Run scripts/genkey.sh first." >&2; exit 1; }
mkdir -p "$(dirname "$OUT_PRG")"
extra=()
[ "${1:-}" = "--release" ] && extra+=(-r)
monkeyc -f "$REPO_ROOT/watch/monkey.jungle" -d "$DEVICE" -o "$OUT_PRG" -y "$DEV_KEY" -w "${extra[@]+"${extra[@]}"}"
echo "Built $OUT_PRG for $DEVICE"
