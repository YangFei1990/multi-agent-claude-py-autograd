#!/bin/bash
# Multi-round orchestrator: parses dependencies, pre-assigns tasks,
# launches parallel agents. Agents handle merging to main themselves.
#
# Usage:
#   ./run_agents.sh              # Auto-detect parallelism
#   ./run_agents.sh 4            # Max 4 parallel agents
#   ./run_agents.sh 3 <model>    # 3 agents with specific model

set -e

export CLAUDE_CODE_MAX_OUTPUT_TOKENS=16384

MAX_AGENTS="${1:-3}"
MODEL="${2:-opus}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WORKSPACE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CODE_REPO="${WORKSPACE_ROOT}/py-autograd"
TASKS_DIR="${SCRIPT_DIR}/tasks"
COMPLETED_FILE="${SCRIPT_DIR}/completed_tasks.txt"
LOG_DIR="${SCRIPT_DIR}/logs/$(date +%Y%m%d_%H%M%S)"
INDEX_FILE="$LOG_DIR/index.txt"

mkdir -p "$LOG_DIR"
touch "$COMPLETED_FILE"

# --- Pre-flight checks ---
if [ ! -d "$CODE_REPO/.git" ]; then echo "Error: py-autograd not found at $CODE_REPO"; exit 1; fi
if ! command -v claude &>/dev/null; then echo "Error: claude CLI not found."; exit 1; fi

# Ensure py-autograd is on detached HEAD so agents can update main ref
if git -C "$CODE_REPO" symbolic-ref HEAD 2>/dev/null | grep -q main; then
    git -C "$CODE_REPO" checkout --detach HEAD 2>/dev/null
fi

# --- Portable locking ---
acquire_lock() { while ! mkdir "$1" 2>/dev/null; do sleep 0.2; done; }
release_lock() { rmdir "$1" 2>/dev/null || true; }

# --- Task parsing ---
get_task_timeout() {
    local t=$(awk '/^## Timeout/{getline; print; exit}' "$1" | tr -d '[:space:]')
    echo "${t:-600}"
}

get_task_deps() {
    # Read all lines between ## Dependencies and the next ## section
    local block
    block=$(awk '/^## Dependencies/{found=1; next} /^## /{found=0} found{print}' "$1")
    if echo "$block" | grep -qi "none"; then return; fi
    # Extract all 3-digit task numbers and resolve to full task names
    echo "$block" | grep -oE '[0-9]{3}' | sort -u | while read -r num; do
        local match
        match=$(ls "$TASKS_DIR"/${num}-*.md 2>/dev/null | head -1)
        if [ -n "$match" ]; then
            basename "$match" .md
        fi
    done
}

is_completed() { grep -qx "$1" "$COMPLETED_FILE" 2>/dev/null; }

get_ready_tasks() {
    for tf in "$TASKS_DIR"/*.md; do
        [ "$(basename "$tf")" = "README.md" ] && continue
        local name=$(basename "$tf" .md)
        is_completed "$name" && continue
        local deps=$(get_task_deps "$tf")
        local ready=true
        for dep in $deps; do
            if ! is_completed "$dep"; then ready=false; break; fi
        done
        $ready && echo "$name"
    done
}

# --- Run one agent with timeout ---
run_one_agent() {
    local AGENT_ID="$1" TASK_NAME="$2" MODEL="$3" LOG_FILE="$4"
    local BRANCH_NAME="agent-${AGENT_ID}"
    local WORKSPACE_DIR="${WORKSPACE_ROOT}/agent-${AGENT_ID}"
    local PROMPT_FILE="${SCRIPT_DIR}/AGENT_PROMPT.md"
    local TASK_FILE="${TASKS_DIR}/${TASK_NAME}.md"
    local TIMEOUT=$(get_task_timeout "$TASK_FILE")

    echo "[Agent ${AGENT_ID}] Task: ${TASK_NAME}, Timeout: ${TIMEOUT}s" >> "$LOG_FILE"

    # --- Setup worktree (serialized) ---
    acquire_lock "${WORKSPACE_ROOT}/.setup.lock"
    git -C "$CODE_REPO" worktree remove "$WORKSPACE_DIR" --force 2>/dev/null || rm -rf "$WORKSPACE_DIR"
    git -C "$CODE_REPO" branch -D "$BRANCH_NAME" 2>/dev/null || true
    git -C "$CODE_REPO" worktree add "$WORKSPACE_DIR" -b "$BRANCH_NAME" main
    # Copy orchestration files (project files like run_tests.sh come from git)
    cp -r "$SCRIPT_DIR"/tasks "$WORKSPACE_DIR"/
    cp "$SCRIPT_DIR"/CLAUDE.md "$WORKSPACE_DIR"/
    cp "$SCRIPT_DIR"/merge_to_main.sh "$WORKSPACE_DIR"/
    cp "$SCRIPT_DIR"/PROJECT_SPEC.md "$WORKSPACE_DIR"/ 2>/dev/null || true
    release_lock "${WORKSPACE_ROOT}/.setup.lock"

    # --- Build prompt ---
    local FULL_PROMPT="$(cat "$PROMPT_FILE")

## YOUR ASSIGNED TASK
Your task is: ${TASK_NAME}
Read the file tasks/${TASK_NAME}.md for full details."

    # --- Run agent with timeout ---
    cd "$WORKSPACE_DIR"
    export CLAUDE_CODE_MAX_OUTPUT_TOKENS=16384
    claude --dangerously-skip-permissions \
        -p "$FULL_PROMPT" \
        --model "$MODEL" \
        --output-format stream-json --verbose >> "$LOG_FILE" 2>&1 &
    local CLAUDE_PID=$!

    local ELAPSED=0
    while kill -0 $CLAUDE_PID 2>/dev/null && [ $ELAPSED -lt $TIMEOUT ]; do
        sleep 5
        ELAPSED=$((ELAPSED + 5))
    done

    local AGENT_EXIT=0
    if kill -0 $CLAUDE_PID 2>/dev/null; then
        echo "[Agent ${AGENT_ID}] TIMEOUT after ${TIMEOUT}s. Killing..." >> "$LOG_FILE"
        kill $CLAUDE_PID 2>/dev/null || true
        wait $CLAUDE_PID 2>/dev/null || true
        AGENT_EXIT=124
    else
        wait $CLAUDE_PID || AGENT_EXIT=$?
    fi

    # --- Check if agent successfully merged to main ---
    set +e
    local STATUS="" DETAIL=""

    if [ $AGENT_EXIT -eq 124 ]; then
        STATUS="timeout"; DETAIL="Agent timed out after ${TIMEOUT}s."
    elif [ $AGENT_EXIT -ne 0 ]; then
        STATUS="failed"; DETAIL="Agent exited with code ${AGENT_EXIT}."
    else
        # Check if the agent's commits are on main
        local AGENT_HEAD=$(git -C "$CODE_REPO" rev-parse "$BRANCH_NAME" 2>/dev/null)
        local MAIN_HEAD=$(git -C "$CODE_REPO" rev-parse main 2>/dev/null)
        if [ -n "$AGENT_HEAD" ] && git -C "$CODE_REPO" merge-base --is-ancestor "$AGENT_HEAD" main 2>/dev/null; then
            STATUS="success"; DETAIL="Merged to main."
        else
            STATUS="failed"; DETAIL="Agent finished but did not merge to main."
        fi
    fi

    # Mark completed if success
    if [ "$STATUS" = "success" ]; then
        echo "$TASK_NAME" >> "$COMPLETED_FILE"
    fi

    # Write sentinel + index
    echo "{\"type\":\"agent_done\",\"agent_id\":\"${AGENT_ID}\",\"task\":\"${TASK_NAME}\",\"status\":\"${STATUS}\",\"detail\":\"${DETAIL}\"}" >> "$LOG_FILE"

    if [ ! -f "$INDEX_FILE" ]; then
        printf "%-7s %-25s %-9s %s\n" "Agent" "Task" "Status" "Detail" > "$INDEX_FILE"
        printf "%-7s %-25s %-9s %s\n" "-----" "-------------------------" "-------" "-------------------------------" >> "$INDEX_FILE"
    fi
    printf "%-7s %-25s %-9s %s\n" "$AGENT_ID" "$TASK_NAME" "$STATUS" "$DETAIL" >> "$INDEX_FILE"

    # Cleanup worktree
    git -C "$CODE_REPO" worktree remove "$WORKSPACE_DIR" --force 2>/dev/null || rm -rf "$WORKSPACE_DIR"
    git -C "$CODE_REPO" branch -D "$BRANCH_NAME" 2>/dev/null || true

    # Release merge lock if agent died holding it
    release_lock "${WORKSPACE_ROOT}/.merge.lock"

    set -e
}

# ===== MAIN =====
echo "========================================"
echo "  Multi-Agent Orchestrator"
echo "========================================"
echo "Max agents: $MAX_AGENTS"
echo "Model:      $MODEL"
echo "Code repo:  $CODE_REPO"
echo "Logs:       $LOG_DIR/"
echo "========================================"
echo ""

rm -rf "${WORKSPACE_ROOT}/.merge.lock" "${WORKSPACE_ROOT}/.setup.lock"

ROUND=0
while true; do
    ROUND=$((ROUND + 1))
    READY_TASKS=($(get_ready_tasks))

    if [ ${#READY_TASKS[@]} -eq 0 ]; then
        echo "No more ready tasks. Done."
        break
    fi

    NUM=${#READY_TASKS[@]}
    [ $NUM -gt $MAX_AGENTS ] && NUM=$MAX_AGENTS

    echo "========================================"
    echo "  Round $ROUND: ${NUM} task(s)"
    echo "========================================"
    for i in $(seq 0 $((NUM - 1))); do
        echo "  Agent $((i+1)) → ${READY_TASKS[$i]}"
    done
    echo ""

    # Launch agents
    PIDS=()
    for i in $(seq 0 $((NUM - 1))); do
        AGENT_ID=$((i + 1))
        TASK="${READY_TASKS[$i]}"
        LOG_FILE="$LOG_DIR/r${ROUND}-agent-${AGENT_ID}-${TASK}.log"
        echo "Launching agent $AGENT_ID → $TASK"

        run_one_agent "$AGENT_ID" "$TASK" "$MODEL" "$LOG_FILE" &
        PIDS+=($!)
        sleep 2
    done

    # Set up tmux viewer
    if command -v tmux &>/dev/null; then
        TMUX_SESSION="agents"
        tmux kill-session -t "$TMUX_SESSION" 2>/dev/null || true

        FIRST_LOG="$LOG_DIR/r${ROUND}-agent-1-${READY_TASKS[0]}.log"
        tmux new-session -d -s "$TMUX_SESSION" -n "round-${ROUND}" \
            "$SCRIPT_DIR/watch_agent.sh $FIRST_LOG"
        tmux select-pane -t "$TMUX_SESSION:0.0" -T "${READY_TASKS[0]}"

        for j in $(seq 1 $((NUM - 1))); do
            JLOG="$LOG_DIR/r${ROUND}-agent-$((j+1))-${READY_TASKS[$j]}.log"
            tmux split-window -t "$TMUX_SESSION" "$SCRIPT_DIR/watch_agent.sh $JLOG"
            tmux select-layout -t "$TMUX_SESSION" tiled
            tmux select-pane -t "$TMUX_SESSION:0.$j" -T "${READY_TASKS[$j]}"
        done

        tmux set-option -t "$TMUX_SESSION" pane-border-status top
        tmux set-option -t "$TMUX_SESSION" pane-border-format " #{pane_title} "
        echo ""
        echo "  tmux attach -t $TMUX_SESSION"
        echo ""
    fi

    echo "Waiting for round $ROUND agents..."

    for i in "${!PIDS[@]}"; do
        wait "${PIDS[$i]}" 2>/dev/null || true
    done

    # Check results
    echo ""
    ROUND_FAILED=0
    for i in $(seq 0 $((NUM - 1))); do
        TASK="${READY_TASKS[$i]}"
        if is_completed "$TASK"; then
            echo "  $TASK: SUCCESS"
        else
            echo "  $TASK: FAILED"
            ROUND_FAILED=$((ROUND_FAILED + 1))
        fi
    done
    echo ""

    if [ $ROUND_FAILED -gt 0 ]; then
        echo "========================================"
        echo "  STOPPED: $ROUND_FAILED task(s) failed in round $ROUND"
        echo "========================================"
        echo ""
        echo "Review logs:"
        for i in $(seq 0 $((NUM - 1))); do
            TASK="${READY_TASKS[$i]}"
            echo "  cat $LOG_DIR/r${ROUND}-agent-$((i+1))-${TASK}.log | ./watch_agent.sh"
        done
        echo ""
        echo "After fixing, re-run: ./run_agents.sh $MAX_AGENTS"
        echo "(completed_tasks.txt preserves progress)"
        break
    fi

    echo "Round $ROUND: All agents succeeded."
    echo ""
done

# Cleanup
rm -rf "${WORKSPACE_ROOT}/.merge.lock" "${WORKSPACE_ROOT}/.setup.lock"
tmux kill-session -t "agents" 2>/dev/null || true

echo ""
echo "========================================"
echo "  Summary"
echo "========================================"
[ -f "$INDEX_FILE" ] && cat "$INDEX_FILE" || echo "  (empty)"
echo ""
echo "Completed tasks:"
cat "$COMPLETED_FILE" 2>/dev/null | sort || echo "  (none)"
echo ""
TOTAL_TASKS=$(ls "$TASKS_DIR"/*.md 2>/dev/null | grep -v README | wc -l | tr -d ' ')
TOTAL_DONE=$(wc -l < "$COMPLETED_FILE" 2>/dev/null | tr -d ' ')
if [ "$TOTAL_DONE" -eq "$TOTAL_TASKS" ]; then
    echo "ALL TASKS COMPLETE!"
else
    echo "Progress: $TOTAL_DONE / $TOTAL_TASKS tasks done."
fi
echo "========================================"
