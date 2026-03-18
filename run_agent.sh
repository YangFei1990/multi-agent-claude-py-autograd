#!/bin/bash
# Launches ONE Claude agent on a specific task.
#
# Usage:
#   ./run_agent.sh <task_name>              # e.g. ./run_agent.sh 000-foundation
#   ./run_agent.sh <task_name> <model>      # with specific model

set -e

export CLAUDE_CODE_MAX_OUTPUT_TOKENS=16384

TASK_NAME="${1:?Usage: ./run_agent.sh <task_name> [model]}"
MODEL="${2:-opus}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WORKSPACE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CODE_REPO="${WORKSPACE_ROOT}/py-autograd"
TASKS_DIR="${SCRIPT_DIR}/tasks"
TASK_FILE="${TASKS_DIR}/${TASK_NAME}.md"
BRANCH_NAME="agent-1"
WORKSPACE_DIR="${WORKSPACE_ROOT}/agent-1"
PROMPT_FILE="${SCRIPT_DIR}/AGENT_PROMPT.md"
LOG_DIR="${SCRIPT_DIR}/logs/$(date +%Y%m%d_%H%M%S)"
LOG_FILE="${LOG_DIR}/agent-1-${TASK_NAME}.log"

if [ ! -f "$TASK_FILE" ]; then echo "Error: Task file not found: $TASK_FILE"; exit 1; fi
if [ ! -d "$CODE_REPO/.git" ]; then echo "Error: py-autograd not found at $CODE_REPO"; exit 1; fi
if ! command -v claude &>/dev/null; then echo "Error: claude CLI not found."; exit 1; fi

# Get timeout
TIMEOUT=$(awk '/^## Timeout/{getline; print; exit}' "$TASK_FILE" | tr -d '[:space:]')
TIMEOUT="${TIMEOUT:-600}"

mkdir -p "$LOG_DIR"

echo "========================================"
echo "  Single Agent"
echo "========================================"
echo "Task:      ${TASK_NAME}"
echo "Timeout:   ${TIMEOUT}s"
echo "Model:     ${MODEL}"
echo "Log:       ${LOG_FILE}"
echo ""
echo "Watch:     ./watch_agent.sh ${LOG_FILE}"
echo "========================================"

# Setup worktree
git -C "$CODE_REPO" worktree remove "$WORKSPACE_DIR" --force 2>/dev/null || rm -rf "$WORKSPACE_DIR"
git -C "$CODE_REPO" branch -D "$BRANCH_NAME" 2>/dev/null || true
git -C "$CODE_REPO" worktree add "$WORKSPACE_DIR" -b "$BRANCH_NAME"
# Copy orchestration files (project files like run_tests.sh come from git)
cp -r "$SCRIPT_DIR"/tasks "$WORKSPACE_DIR"/
cp "$SCRIPT_DIR"/CLAUDE.md "$WORKSPACE_DIR"/
cp "$SCRIPT_DIR"/merge_to_main.sh "$WORKSPACE_DIR"/
cp "$SCRIPT_DIR"/PROJECT_SPEC.md "$WORKSPACE_DIR"/ 2>/dev/null || true

# Build prompt
FULL_PROMPT="$(cat "$PROMPT_FILE")

## YOUR ASSIGNED TASK
Your task is: ${TASK_NAME}
Read the file tasks/${TASK_NAME}.md for full details."

# Run with timeout
cd "$WORKSPACE_DIR"
CLAUDE_CODE_MAX_OUTPUT_TOKENS=16384 claude --dangerously-skip-permissions \
    -p "$FULL_PROMPT" \
    --model "$MODEL" \
    --output-format stream-json --verbose | tee "$LOG_FILE" &
CLAUDE_PID=$!

ELAPSED=0
while kill -0 $CLAUDE_PID 2>/dev/null && [ $ELAPSED -lt $TIMEOUT ]; do
    sleep 5; ELAPSED=$((ELAPSED + 5))
done

AGENT_EXIT=0
if kill -0 $CLAUDE_PID 2>/dev/null; then
    echo "TIMEOUT after ${TIMEOUT}s. Killing..."
    kill $CLAUDE_PID 2>/dev/null; wait $CLAUDE_PID 2>/dev/null
    AGENT_EXIT=124
else
    wait $CLAUDE_PID; AGENT_EXIT=$?
fi

echo "---"

# Merge
STATUS="" DETAIL=""
cd "$CODE_REPO"

if [ $AGENT_EXIT -eq 0 ]; then
    COMMITS=$(git rev-list main.."$BRANCH_NAME" --count 2>/dev/null || echo "0")
    if [ "$COMMITS" -gt 0 ]; then
        echo "Merging ${COMMITS} commit(s)..."
        git merge "$BRANCH_NAME" --no-edit
        cd "$WORKSPACE_DIR"
        if ./run_tests.sh; then
            STATUS="success"; DETAIL="Merged ${COMMITS} commit(s), tests passed."
        else
            STATUS="failed"; DETAIL="Tests failed after merge."
        fi
    else
        STATUS="idle"; DETAIL="No commits."
    fi
elif [ $AGENT_EXIT -eq 124 ]; then
    STATUS="timeout"; DETAIL="Timed out after ${TIMEOUT}s."
else
    STATUS="failed"; DETAIL="Agent exited with code ${AGENT_EXIT}."
fi

echo "{\"type\":\"agent_done\",\"agent_id\":\"1\",\"task\":\"${TASK_NAME}\",\"status\":\"${STATUS}\",\"detail\":\"${DETAIL}\"}" >> "$LOG_FILE"
echo "Result: ${STATUS} — ${DETAIL}"

# Cleanup
git -C "$CODE_REPO" worktree remove "$WORKSPACE_DIR" --force 2>/dev/null || rm -rf "$WORKSPACE_DIR"
git -C "$CODE_REPO" branch -D "$BRANCH_NAME" 2>/dev/null || true
