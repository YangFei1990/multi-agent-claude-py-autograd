#!/bin/bash
# Reads PROJECT_SPEC.md and auto-generates task files in tasks/.
# Run this ONCE before launching worker agents.
#
# Usage:
#   ./plan_tasks.sh                          # Use default model
#   ./plan_tasks.sh claude-opus-4-6-20250601 # Use a specific model

set -e

MODEL="${1:-opus}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SPEC_FILE="${SCRIPT_DIR}/PROJECT_SPEC.md"

if [ ! -f "$SPEC_FILE" ]; then
    echo "Error: $SPEC_FILE not found. Create it first with your project description."
    exit 1
fi

if ! command -v claude &> /dev/null; then
    echo "Error: claude CLI not found."
    exit 1
fi

echo "========================================"
echo "  Task Planner"
echo "========================================"
echo "Reading spec from: $SPEC_FILE"
echo "Model: $MODEL"
echo "========================================"
echo ""

cd "$SCRIPT_DIR"

claude --dangerously-skip-permissions \
    -p "$(cat PLANNER_PROMPT.md)" \
    --model "$MODEL"

echo ""
echo "========================================"
echo "Tasks generated. Review them:"
echo ""
ls -1 tasks/*.md 2>/dev/null || echo "  (no tasks found — something went wrong)"
echo "========================================"
