#!/usr/bin/env bash
set -euo pipefail

# Waybar hyprsunset helper
# - print               -> prints current status text for the module
# - toggle [TEMP]       -> toggle Night Light at TEMP (default 3000K) on/off
# - step [+N|-N]        -> increase/decrease temperature by N kelvin (clamped 1000..10000)
# - off                 -> set neutral 6500K and mark disabled

SIGNAL_NUM=7  # must match the module's "signal" value
STATE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}"
STATE_FILE="$STATE_DIR/hyprsunset_state"
DEFAULT_TEMP=3000
NEUTRAL=6500
MIN_K=1000
MAX_K=10000

mkdir -p "$STATE_DIR"

# Load state if present
ENABLED=0
TEMP=$DEFAULT_TEMP
if [[ -f "$STATE_FILE" ]]; then
  # shellcheck source=/dev/null
  source "$STATE_FILE" || true
fi

have_hyprsunset() {
  command -v hyprsunset >/dev/null 2>&1
}

refresh_waybar() {
  # Refresh module immediately
  pkill -x -RTMIN+${SIGNAL_NUM} waybar 2>/dev/null || true
}

save_state() {
  printf 'ENABLED=%s\nTEMP=%s\n' "$ENABLED" "$TEMP" >"$STATE_FILE"
}

apply_temp() {
  local t="$1"
  if ! have_hyprsunset; then
    return 0
  fi
  hyprsunset -t "$t" || true
}

print_status() {
  if [[ "$ENABLED" -eq 1 ]]; then
    printf '%sK\n' "$TEMP"
  else
    printf 'Off\n'
  fi
}

cmd="${1:-print}"
case "$cmd" in
  print)
    print_status
    ;;

  toggle)
    # Usage: toggle [TEMP]
    local target="${2:-$TEMP}"
    if [[ "$ENABLED" -eq 1 ]]; then
      ENABLED=0
      apply_temp "$NEUTRAL"
    else
      TEMP=${target}
      # Clamp
      if (( TEMP < MIN_K )); then TEMP=$MIN_K; fi
      if (( TEMP > MAX_K )); then TEMP=$MAX_K; fi
      ENABLED=1
      apply_temp "$TEMP"
    fi
    save_state
    refresh_waybar
    ;;

  step)
    # Usage: step [+N|-N]
    local delta="${2:-+100}"
    # Normalize delta to signed integer
    if [[ "$delta" =~ ^[+-]?[0-9]+$ ]]; then
      :
    else
      # Strip trailing non-digits like +100K
      delta="${delta%%[!0-9+-]*}"
    fi
    if [[ "$ENABLED" -ne 1 ]]; then
      ENABLED=1
      if [[ -z "${TEMP:-}" ]]; then TEMP=$DEFAULT_TEMP; fi
    fi
    TEMP=$(( TEMP + delta ))
    if (( TEMP < MIN_K )); then TEMP=$MIN_K; fi
    if (( TEMP > MAX_K )); then TEMP=$MAX_K; fi
    apply_temp "$TEMP"
    save_state
    refresh_waybar
    ;;

  off)
    ENABLED=0
    apply_temp "$NEUTRAL"
    save_state
    refresh_waybar
    ;;

  *)
    # Fallback: treat as print
    print_status
    ;;

esac
