#!/bin/bash
# Attach to the agents tmux session, or create one from a log directory.
#
# Usage:
#   ./watch_all.sh                          # attach to existing session
#   ./watch_all.sh logs/20260316_150000/    # create session from log dir

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

if ! command -v tmux &> /dev/null; then
    echo "Error: tmux not found. Install with: brew install tmux"
    exit 1
fi

# If no args, just try to attach to existing session
if [ -z "$1" ]; then
    if tmux has-session -t agents 2>/dev/null; then
        exec tmux attach -t agents
    fi

    # No session — find most recent log dir and create one
    LOG_DIR=$(ls -dt "$SCRIPT_DIR"/logs/*/ 2>/dev/null | head -1)
    if [ -z "$LOG_DIR" ]; then
        echo "Error: No log directory found and no tmux session running."
        echo "Run agents first with ./run_agents.sh"
        exit 1
    fi
    echo "No active session. Creating from most recent logs: $LOG_DIR"
else
    LOG_DIR="$1"
fi

# Find log files
FOUND_FILES=()
for f in "$LOG_DIR"/*.log; do
    [ -f "$f" ] && FOUND_FILES+=("$f")
done

if [ ${#FOUND_FILES[@]} -eq 0 ]; then
    echo "Error: No .log files found in $LOG_DIR"
    exit 1
fi

# Create tmux session
SESSION="agents"
tmux kill-session -t "$SESSION" 2>/dev/null || true

FIRST="${FOUND_FILES[0]}"
tmux new-session -d -s "$SESSION" -n "agents" "$SCRIPT_DIR/watch_agent.sh $FIRST"
tmux select-pane -t "$SESSION:0.0" -T "$(basename "$FIRST" .log)"

for ((i=1; i<${#FOUND_FILES[@]}; i++)); do
    tmux split-window -t "$SESSION" "$SCRIPT_DIR/watch_agent.sh ${FOUND_FILES[$i]}"
    tmux select-layout -t "$SESSION" tiled
    tmux select-pane -t "$SESSION:0.$i" -T "$(basename "${FOUND_FILES[$i]}" .log)"
done

tmux set-option -t "$SESSION" pane-border-status top
tmux set-option -t "$SESSION" pane-border-format " #{pane_title} "

exec tmux attach -t "$SESSION"
