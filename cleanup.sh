#!/bin/bash
# Clean up all agent processes, worktrees, locks, and optionally reset state.
#
# Usage:
#   ./cleanup.sh              # Kill processes, clean worktrees/locks
#   ./cleanup.sh --full       # Also reset main branch and clear completed_tasks.txt

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WORKSPACE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
CODE_REPO="${WORKSPACE_ROOT}/py-autograd"
ORIGINAL_COMMIT="b46da4d"  # Initial py-autograd commit (before any agent work)

FULL_RESET=false
[ "$1" = "--full" ] && FULL_RESET=true

echo "========================================"
echo "  Cleanup"
echo "========================================"
echo ""

# --- Kill processes ---
echo "Killing agent processes..."
KILLED=0
for pid in $(ps aux | grep "claude.*dangerously" | grep -v grep | awk '{print $2}'); do
    kill "$pid" 2>/dev/null && KILLED=$((KILLED + 1))
done
for pid in $(ps aux | grep "run_agents\|dry_run_multi" | grep -v grep | grep -v "claude --resume" | awk '{print $2}'); do
    kill "$pid" 2>/dev/null && KILLED=$((KILLED + 1))
done
echo "  Killed $KILLED process(es)."

sleep 1

# --- Clean worktrees ---
echo "Cleaning worktrees..."
for d in "$WORKSPACE_ROOT"/agent-* "$WORKSPACE_ROOT"/dry-run-agent; do
    if [ -d "$d" ]; then
        git -C "$CODE_REPO" worktree remove "$d" --force 2>/dev/null || rm -rf "$d"
        echo "  Removed $(basename "$d")"
    fi
done
git -C "$CODE_REPO" worktree prune 2>/dev/null

# --- Clean branches ---
echo "Cleaning branches..."
git -C "$CODE_REPO" branch 2>/dev/null | grep -v "main" | grep -v "detached" | while read -r branch; do
    branch=$(echo "$branch" | tr -d '* ')
    [ -n "$branch" ] && git -C "$CODE_REPO" branch -D "$branch" 2>/dev/null && echo "  Deleted branch $branch"
done

# --- Clean locks ---
echo "Cleaning locks..."
rm -rf "$WORKSPACE_ROOT"/.merge.lock "$WORKSPACE_ROOT"/.setup.lock
echo "  Done."

# --- Clean tmux ---
tmux kill-session -t agents 2>/dev/null && echo "Killed tmux session 'agents'." || true
tmux kill-session -t dry-run 2>/dev/null && echo "Killed tmux session 'dry-run'." || true

# --- Full reset (optional) ---
if $FULL_RESET; then
    echo ""
    echo "Full reset:"
    echo "  Resetting main to $ORIGINAL_COMMIT..."
    git -C "$CODE_REPO" branch -f main "$ORIGINAL_COMMIT" 2>/dev/null
    git -C "$CODE_REPO" checkout --detach main 2>/dev/null
    echo "  Clearing completed_tasks.txt..."
    rm -f "$SCRIPT_DIR/completed_tasks.txt"
    echo "  Clearing logs..."
    rm -rf "$SCRIPT_DIR/logs/"*
    echo "  Removing tasks_backup..."
    if [ -d "$SCRIPT_DIR/tasks_backup" ]; then
        rm -rf "$SCRIPT_DIR/tasks"
        mv "$SCRIPT_DIR/tasks_backup" "$SCRIPT_DIR/tasks"
        echo "  Restored real tasks from backup."
    fi
fi

# --- Verify ---
echo ""
echo "========================================"
echo "  Status"
echo "========================================"
echo "Main:       $(git -C "$CODE_REPO" log --oneline -1 main 2>/dev/null)"
echo "Worktrees:  $(git -C "$CODE_REPO" worktree list | wc -l | tr -d ' ') (should be 1)"
echo "Locks:      $(ls -d "$WORKSPACE_ROOT"/.*.lock 2>/dev/null || echo 'none')"
echo "Agent dirs: $(ls -d "$WORKSPACE_ROOT"/agent-* 2>/dev/null || echo 'none')"
echo "Completed:  $(wc -l < "$SCRIPT_DIR/completed_tasks.txt" 2>/dev/null || echo '0') task(s)"
echo "Processes:  $(ps aux | grep 'claude.*dangerously' | grep -v grep | wc -l | tr -d ' ') running"
echo "========================================"
