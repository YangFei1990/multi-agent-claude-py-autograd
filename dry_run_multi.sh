#!/bin/bash
# Multi-agent dry run: 3 agents on 3 independent tasks.
# Swaps in dry-run tasks, runs orchestrator, restores real tasks, resets py-autograd.
#
# Usage:
#   ./dry_run_multi.sh              # default model
#   ./dry_run_multi.sh <model>      # specific model

set -e

export CLAUDE_CODE_MAX_OUTPUT_TOKENS=16384

MODEL="${1:-opus}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WORKSPACE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CODE_REPO="${WORKSPACE_ROOT}/py-autograd"
DRY_RUN_DIR="${SCRIPT_DIR}/dry_run"

ORIGINAL_HEAD=$(git -C "$CODE_REPO" rev-parse HEAD)

cleanup() {
    echo ""
    echo "Cleaning up..."
    for i in 1 2 3; do
        git -C "$CODE_REPO" worktree remove "${WORKSPACE_ROOT}/agent-${i}" --force 2>/dev/null || rm -rf "${WORKSPACE_ROOT}/agent-${i}"
        git -C "$CODE_REPO" branch -D "agent-${i}" 2>/dev/null || true
    done
    rm -rf "${WORKSPACE_ROOT}/.merge.lock" "${WORKSPACE_ROOT}/.setup.lock"
    if [ -d "${SCRIPT_DIR}/tasks_backup" ]; then
        rm -rf "${SCRIPT_DIR}/tasks"
        mv "${SCRIPT_DIR}/tasks_backup" "${SCRIPT_DIR}/tasks"
        echo "Real tasks restored."
    fi
    # Clear completed tasks from dry run
    rm -f "${SCRIPT_DIR}/completed_tasks.txt"
    git -C "$CODE_REPO" branch -f main "$ORIGINAL_HEAD" 2>/dev/null || true
    git -C "$CODE_REPO" checkout --detach main 2>/dev/null || true
    echo "py-autograd reset (main → $ORIGINAL_HEAD)."
}
trap cleanup EXIT

# Swap tasks
mv "${SCRIPT_DIR}/tasks" "${SCRIPT_DIR}/tasks_backup"
mkdir -p "${SCRIPT_DIR}/tasks"
cp "$DRY_RUN_DIR/task_a.md" "${SCRIPT_DIR}/tasks/001-greeting.md"
cp "$DRY_RUN_DIR/task_b.md" "${SCRIPT_DIR}/tasks/002-calculator.md"
cp "$DRY_RUN_DIR/task_c.md" "${SCRIPT_DIR}/tasks/003-string-utils.md"

# Clear completed tasks
> "${SCRIPT_DIR}/completed_tasks.txt"

echo "========================================"
echo "  Multi-Agent Dry Run"
echo "========================================"
echo ""

"$SCRIPT_DIR/run_agents.sh" 3 "$MODEL"
