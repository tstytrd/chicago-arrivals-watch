#!/usr/bin/env bash
# Shared setup for the Mac/Linux scripts. Source it: . "$(dirname "$0")/common.sh"
# Overrides: CIQ_SDK, JAVA_HOME, CIQ_DEV_KEY, CIQ_DEVICE (see common.ps1)
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEVICE="${CIQ_DEVICE:-fr970}"
DEV_KEY="${CIQ_DEV_KEY:-$HOME/.connectiq/developer_key.der}"
OUT_PRG="$REPO_ROOT/bin/CtaArrivals.prg"

if [ -z "${CIQ_SDK:-}" ]; then
  for cfg in "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg" \
             "$HOME/.Garmin/ConnectIQ/current-sdk.cfg"; do
    if [ -f "$cfg" ]; then CIQ_SDK="$(tr -d '\r\n' < "$cfg")"; break; fi
  done
fi
if [ -z "${CIQ_SDK:-}" ] || [ ! -x "$CIQ_SDK/bin/monkeyc" ]; then
  echo "Connect IQ SDK not found. Install one with the SDK Manager or set CIQ_SDK." >&2; exit 1
fi
SDK_BIN="$CIQ_SDK/bin"

if [ -z "${JAVA_HOME:-}" ]; then
  for c in "/Applications/Android Studio.app/Contents/jbr/Contents/Home" \
           "$HOME/android-studio/jbr" "/opt/android-studio/jbr"; do
    if [ -x "$c/bin/java" ]; then export JAVA_HOME="$c"; break; fi
  done
fi
if [ -n "${JAVA_HOME:-}" ]; then export PATH="$JAVA_HOME/bin:$PATH"; fi
JAVA="$(command -v java || true)"
[ -n "$JAVA" ] || { echo "Java 11+ not found. Install Android Studio or set JAVA_HOME." >&2; exit 1; }
export PATH="$SDK_BIN:$PATH"
