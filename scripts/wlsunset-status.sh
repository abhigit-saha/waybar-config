#!/usr/bin/env bash
set -euo pipefail

# Print a simple status for wlsunset to show in Waybar.
# If wlsunset is running, try to show the configured temperature, else "On".
# If not running, print "Off".

if ! pgrep -x wlsunset >/dev/null 2>&1; then
  echo "Off"
  exit 0
fi

# Try to parse the command line for -t (night temp) and -T (day temp)
# If both are present and equal, print that value. Otherwise prefer -t.
args=$(ps -C wlsunset -o args= | head -n1)
night=$(awk 'BEGIN{RS=" "} /^-t$/{getline; print; exit}' <<<"$args" 2>/dev/null || true)
day=$(awk 'BEGIN{RS=" "} /^-T$/{getline; print; exit}' <<<"$args" 2>/dev/null || true)

val=""
if [[ -n "${night:-}" ]]; then
  val="$night"
elif [[ -n "${day:-}" ]]; then
  val="$day"
fi

if [[ -n "$val" && "$val" =~ ^[0-9]+$ ]]; then
  echo "${val}K"
else
  echo "On"
fi
