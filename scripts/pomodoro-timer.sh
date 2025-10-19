#!/bin/bash

# Pomodoro Timer for Waybar
# Save as ~/.config/waybar/scripts/pomodoro-timer.sh

CONFIG_FILE="$HOME/.config/waybar/pomodoro-config"
STATE_FILE="/tmp/waybar-pomodoro-state"
PID_FILE="/tmp/waybar-pomodoro-pid"

# Default timings (in minutes)
DEFAULT_WORK_TIME=25
DEFAULT_SHORT_BREAK=5
DEFAULT_LONG_BREAK=15
DEFAULT_SESSIONS_UNTIL_LONG=4

# Load or create config
load_config() {
  if [[ -f "$CONFIG_FILE" ]]; then
    source "$CONFIG_FILE"
  else
    cat >"$CONFIG_FILE" <<EOF
# Pomodoro Timer Configuration
WORK_TIME=$DEFAULT_WORK_TIME
SHORT_BREAK=$DEFAULT_SHORT_BREAK
LONG_BREAK=$DEFAULT_LONG_BREAK
SESSIONS_UNTIL_LONG=$DEFAULT_SESSIONS_UNTIL_LONG
EOF
  fi

  # Set defaults if not loaded
  WORK_TIME=${WORK_TIME:-$DEFAULT_WORK_TIME}
  SHORT_BREAK=${SHORT_BREAK:-$DEFAULT_SHORT_BREAK}
  LONG_BREAK=${LONG_BREAK:-$DEFAULT_LONG_BREAK}
  SESSIONS_UNTIL_LONG=${SESSIONS_UNTIL_LONG:-$DEFAULT_SESSIONS_UNTIL_LONG}
}

# Initialize state file
init_state() {
  if [[ ! -f "$STATE_FILE" ]]; then
    cat >"$STATE_FILE" <<EOF
status=stopped
mode=work
remaining=0
session_count=0
EOF
  fi
}

# Load current state
load_state() {
  if [[ -f "$STATE_FILE" ]]; then
    source "$STATE_FILE"
  fi
}

# Save state
save_state() {
  cat >"$STATE_FILE" <<EOF
status=$status
mode=$mode
remaining=$remaining
session_count=$session_count
EOF
}

# Send notification
send_notification() {
  if command -v notify-send &>/dev/null; then
    notify-send "Pomodoro Timer" "$1" -i clock -t 5000
  fi
}

# Update waybar
update_waybar() {
  pkill -SIGRTMIN+9 waybar
}

# Format time display
format_time() {
  local seconds=$1
  local minutes=$((seconds / 60))
  local secs=$((seconds % 60))
  printf "%02d:%02d" $minutes $secs
}

# Get appropriate emoji for mode
get_emoji() {
  case $mode in
  work) echo "🍅" ;;
  short_break) echo "☕" ;;
  long_break) echo "🎉" ;;
  *) echo "⏱️" ;;
  esac
}

# Start timer
start_timer() {
  if [[ "$status" == "running" ]]; then
    return
  fi

  status="running"

  case $mode in
  work)
    remaining=$((WORK_TIME * 60))
    ;;
  short_break)
    remaining=$((SHORT_BREAK * 60))
    ;;
  long_break)
    remaining=$((LONG_BREAK * 60))
    ;;
  esac

  save_state

  # Start countdown in background
  (
    while [[ $remaining -gt 0 ]]; do
      sleep 1
      remaining=$((remaining - 1))
      save_state
      update_waybar
    done

    # Timer finished
    status="finished"
    save_state

    # Send notification and handle mode transition
    case $mode in
    work)
      session_count=$((session_count + 1))
      send_notification "Work session completed! Time for a break."

      if [[ $((session_count % SESSIONS_UNTIL_LONG)) -eq 0 ]]; then
        mode="long_break"
        send_notification "Time for a long break! ($LONG_BREAK minutes)"
      else
        mode="short_break"
        send_notification "Time for a short break! ($SHORT_BREAK minutes)"
      fi
      ;;
    short_break | long_break)
      send_notification "Break finished! Ready for work?"
      mode="work"
      ;;
    esac

    save_state
    update_waybar

    # Auto-start next session (optional)
    # start_timer
  ) &

  echo $! >"$PID_FILE"
}

# Stop/pause timer
stop_timer() {
  if [[ -f "$PID_FILE" ]]; then
    kill $(cat "$PID_FILE") 2>/dev/null
    rm -f "$PID_FILE"
  fi
  status="stopped"
  save_state
}

# Reset timer
reset_timer() {
  stop_timer
  mode="work"
  remaining=0
  session_count=0
  status="stopped"
  save_state
}

# Skip current session
skip_session() {
  stop_timer

  case $mode in
  work)
    session_count=$((session_count + 1))
    if [[ $((session_count % SESSIONS_UNTIL_LONG)) -eq 0 ]]; then
      mode="long_break"
    else
      mode="short_break"
    fi
    ;;
  short_break | long_break)
    mode="work"
    ;;
  esac

  status="stopped"
  remaining=0
  save_state
}

# Configure timings
configure() {
  echo "Current Configuration:"
  echo "Work Time: $WORK_TIME minutes"
  echo "Short Break: $SHORT_BREAK minutes"
  echo "Long Break: $LONG_BREAK minutes"
  echo "Sessions until long break: $SESSIONS_UNTIL_LONG"
  echo ""
  echo "Edit $CONFIG_FILE to change these values"

  # Open config file in default editor
  ${EDITOR:-nano} "$CONFIG_FILE"
}

# Main output for waybar
display() {
  local emoji=$(get_emoji)

  case $status in
  running)
    local time_str=$(format_time $remaining)
    echo "{\"text\":\"$emoji $time_str\", \"class\":\"running\", \"tooltip\":\"Pomodoro: $mode session running\\nSessions completed: $session_count\"}"
    ;;
  finished)
    echo "{\"text\":\"$emoji Done!\", \"class\":\"finished\", \"tooltip\":\"Session finished! Click to start next.\"}"
    ;;
  stopped | *)
    local next_duration
    case $mode in
    work) next_duration="$WORK_TIME min" ;;
    short_break) next_duration="$SHORT_BREAK min" ;;
    long_break) next_duration="$LONG_BREAK min" ;;
    esac
    echo "{\"text\":\"$emoji $next_duration\", \"class\":\"stopped\", \"tooltip\":\"Pomodoro Timer\\nNext: $mode ($next_duration)\\nSessions completed: $session_count\"}"
    ;;
  esac
}

# Initialize
load_config
init_state
load_state

# Handle commands
case ${1:-display} in
start)
  start_timer
  display
  ;;
stop)
  stop_timer
  display
  ;;
reset)
  reset_timer
  display
  ;;
skip)
  skip_session
  display
  ;;
configure)
  configure
  ;;
display | *)
  display
  ;;
esac
