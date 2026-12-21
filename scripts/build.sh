#!/usr/bin/env bash
# Builds the watch app. Pass --release for a release build (no debug info, no fake GPS),
# or --package for a Connect IQ Store package (bin/CtaArrivals.iq, always release).
# Default app settings: see scripts/build.ps1 (watch/local.env, RELAY_URL, APP_TOKEN, DEBUG_LAT/LON).
. "$(dirname "$0")/common.sh"
[ -f "$DEV_KEY" ] || { echo "Developer key not found at $DEV_KEY. Run scripts/genkey.sh first." >&2; exit 1; }
mkdir -p "$(dirname "$OUT_PRG")"

release=0; package=0
[ "${1:-}" = "--release" ] && release=1
[ "${1:-}" = "--package" ] && { release=1; package=1; }

env_get() { # env_get NAME FILE -> value from environment, else from FILE
  local v="${!1:-}"
  if [ -z "$v" ] && [ -f "$2" ]; then
    v="$(grep -E "^\s*$1\s*=" "$2" | tail -1 | sed -E "s/^\s*$1\s*=\s*//; s/\s*\r?$//")"
  fi
  printf '%s' "$v"
}
xml_escape() { sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g' -e "s/'/\&apos;/g"; }

LOCAL="$REPO_ROOT/watch/local.env"
relay_url="$(env_get RELAY_URL "$LOCAL")"; relay_url="${relay_url%/}"
app_token="$(env_get APP_TOKEN "$LOCAL")"
[ -n "$app_token" ] || app_token="$(env_get APP_TOKEN "$REPO_ROOT/relay/.dev.vars")"
dbg_lat="" ; dbg_lon=""
if [ $release -eq 0 ]; then dbg_lat="$(env_get DEBUG_LAT "$LOCAL")"; dbg_lon="$(env_get DEBUG_LON "$LOCAL")"; fi
if [ -z "$dbg_lat" ] || [ -z "$dbg_lon" ]; then dbg_lat=""; dbg_lon=""; fi

mkdir -p "$REPO_ROOT/watch/gen"
{
  echo '<properties>'
  echo "    <property id=\"RelayUrl\" type=\"string\">$(printf '%s' "$relay_url" | xml_escape)</property>"
  echo "    <property id=\"AppToken\" type=\"string\">$(printf '%s' "$app_token" | xml_escape)</property>"
  echo "    <property id=\"DebugLat\" type=\"string\">$(printf '%s' "$dbg_lat" | xml_escape)</property>"
  echo "    <property id=\"DebugLon\" type=\"string\">$(printf '%s' "$dbg_lon" | xml_escape)</property>"
  echo '</properties>'
} > "$REPO_ROOT/watch/gen/properties.xml"

[ -n "$relay_url" ] || echo "WARNING: RELAY_URL is not set: the app will ask for it in the Garmin Connect app settings." >&2
[ -n "$dbg_lat" ] && echo "Debug build: using fixed position $dbg_lat, $dbg_lon instead of GPS."

if [ $package -eq 1 ]; then
  OUT_IQ="$REPO_ROOT/bin/CtaArrivals.iq"
  monkeyc -f "$REPO_ROOT/watch/monkey.jungle" -e -o "$OUT_IQ" -y "$DEV_KEY" -w -r
  echo "Built store package $OUT_IQ"
  exit 0
fi
extra=()
[ $release -eq 1 ] && extra+=(-r)
monkeyc -f "$REPO_ROOT/watch/monkey.jungle" -d "$DEVICE" -o "$OUT_PRG" -y "$DEV_KEY" -w "${extra[@]+"${extra[@]}"}"
echo "Built $OUT_PRG for $DEVICE"
