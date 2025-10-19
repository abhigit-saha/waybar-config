#!/bin/bash

# Question counter script for waybar
COUNTER_FILE="$HOME/.cache/question_counter"
DEFAULT_TARGET=5

# Create cache dir if it doesn't exist
mkdir -p "$HOME/.cache" 2>/dev/null

# Initialize counter file if it doesn't exist or if it's a new day
TODAY=$(date +%Y-%m-%d)
if [ ! -f "$COUNTER_FILE" ] || [ "$TODAY" != "$(head -n1 "$COUNTER_FILE" 2>/dev/null)" ]; then
  {
    echo "$TODAY"
    echo "0"
    echo "$DEFAULT_TARGET"
  } >"$COUNTER_FILE"
fi

# Read current values
CURRENT=$(sed -n '2p' "$COUNTER_FILE" 2>/dev/null || echo "0")
TARGET=$(sed -n '3p' "$COUNTER_FILE" 2>/dev/null || echo "$DEFAULT_TARGET")

case "$1" in
"increment")
  NEW_COUNT=$((CURRENT + 1))
  {
    echo "$TODAY"
    echo "$NEW_COUNT"
    echo "$TARGET"
  } >"$COUNTER_FILE"
  # Signal waybar to update
  pkill -SIGRTMIN+8 waybar 2>/dev/null || true
  ;;
"reset")
  {
    echo "$TODAY"
    echo "0"
    echo "$TARGET"
  } >"$COUNTER_FILE"
  # Signal waybar to update
  pkill -SIGRTMIN+8 waybar 2>/dev/null || true
  ;;
*)
  # Default: just output current status
  if [ "$CURRENT" -ge "$TARGET" ]; then
    echo "$CURRENT/$TARGET ✅"
  else
    echo "$CURRENT/$TARGET"
  fi
  ;;
esac
