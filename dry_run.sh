#!/bin/bash
# Dry run: validates the full agent pipeline with a trivial hello-world task.
# Does NOT touch any real tasks, prompts, or py-autograd history.
#
# Usage:
#   ./dry_run.sh                    # Use default model
#   ./dry_run.sh <model>            # Use specific model

set -e

export CLAUDE_CODE_MAX_OUTPUT_TOKENS=16384

MODEL="${1:-opus}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WORKSPACE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CODE_REPO="${WORKSPACE_ROOT}/py-autograd"
BRANCH_NAME="dry-run"
WORKSPACE_DIR="${WORKSPACE_ROOT}/dry-run-agent"
DRY_RUN_DIR="${SCRIPT_DIR}/dry_run"
LOG_DIR="${SCRIPT_DIR}/logs/$(date +%Y%m%d_%H%M%S)"
LOG_FILE="${LOG_DIR}/dry-run.log"

mkdir -p "$LOG_DIR"

echo "========================================"
echo "  Dry Run — Pipeline Validation"
echo "========================================"
echo "Code repo:  $CODE_REPO"
echo "Workspace:  $WORKSPACE_DIR"
echo "Model:      $MODEL"
echo "Log:        $LOG_FILE"
echo ""
echo "Watch live:  ./watch_agent.sh $LOG_FILE"
echo "========================================"
echo ""

# --- Pre-flight checks ---
if [ ! -d "$CODE_REPO/.git" ]; then
    echo "Error: py-autograd repo not found at $CODE_REPO"
    exit 1
fi

if ! command -v claude &> /dev/null; then
    echo "Error: claude CLI not found."
    exit 1
fi

# Save the current main HEAD so we can reset after
ORIGINAL_HEAD=$(git -C "$CODE_REPO" rev-parse HEAD)

# --- Clean up stale worktree ---
if [ -d "$WORKSPACE_DIR" ]; then
    echo "Cleaning up stale dry-run worktree..."
    git -C "$CODE_REPO" worktree remove "$WORKSPACE_DIR" --force 2>/dev/null || rm -rf "$WORKSPACE_DIR"
fi
git -C "$CODE_REPO" branch -D "$BRANCH_NAME" 2>/dev/null || true

# --- Create worktree ---
echo "Creating worktree..."
git -C "$CODE_REPO" worktree add "$WORKSPACE_DIR" -b "$BRANCH_NAME"

# --- Copy dry-run task and test runner into worktree ---
mkdir -p "$WORKSPACE_DIR/tasks"
cp "$DRY_RUN_DIR/task.md" "$WORKSPACE_DIR/tasks/000-hello-world.md"
cp "$SCRIPT_DIR/run_tests.sh" "$WORKSPACE_DIR/"

echo "Worktree ready. Launching agent..."
echo "---"

# --- Run the agent ---
cd "$WORKSPACE_DIR"

claude --dangerously-skip-permissions \
    -p "$(cat "$DRY_RUN_DIR/prompt.md")" \
    --model "$MODEL" \
    --output-format stream-json --verbose | tee "$LOG_FILE"

AGENT_EXIT=${PIPESTATUS[0]}
echo "---"

# --- Check results ---
if [ $AGENT_EXIT -ne 0 ]; then
    echo "FAIL: Agent exited with code $AGENT_EXIT"
    RESULT="FAIL"
else
    cd "$CODE_REPO"
    COMMITS_AHEAD=$(git rev-list main.."$BRANCH_NAME" --count 2>/dev/null || echo "0")

    if [ "$COMMITS_AHEAD" -eq 0 ]; then
        echo "FAIL: Agent made no commits"
        RESULT="FAIL"
    else
        echo "Agent made $COMMITS_AHEAD commit(s). Merging to main..."
        git merge "$BRANCH_NAME" --no-edit

        echo "Running tests on merged code..."
        cd "$WORKSPACE_DIR"
        if ./run_tests.sh; then
            echo "Tests passed!"
            RESULT="PASS"
        else
            echo "FAIL: Tests failed after merge"
            RESULT="FAIL"
        fi
    fi
fi

# --- Write sentinel to log ---
if [ "$RESULT" = "PASS" ]; then
    echo "{\"type\":\"agent_done\",\"agent_id\":\"dry-run\",\"status\":\"success\",\"detail\":\"Pipeline validated.\"}" >> "$LOG_FILE"
else
    echo "{\"type\":\"agent_done\",\"agent_id\":\"dry-run\",\"status\":\"failed\",\"detail\":\"Check output for details.\"}" >> "$LOG_FILE"
fi

# --- Clean up: remove worktree and reset py-autograd to original state ---
echo ""
echo "Cleaning up..."
git -C "$CODE_REPO" worktree remove "$WORKSPACE_DIR" --force 2>/dev/null || rm -rf "$WORKSPACE_DIR"
git -C "$CODE_REPO" branch -D "$BRANCH_NAME" 2>/dev/null || true

# Reset py-autograd main back to where it was before the dry run
git -C "$CODE_REPO" reset --hard "$ORIGINAL_HEAD"

echo ""
echo "========================================"
if [ "$RESULT" = "PASS" ]; then
    echo "  DRY RUN PASSED"
    echo "  Pipeline works end to end!"
    echo "  py-autograd has been reset to its original state."
else
    echo "  DRY RUN FAILED"
    echo "  Check the output above for details."
    echo "  py-autograd has been reset to its original state."
fi
echo "========================================"
