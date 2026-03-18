#!/bin/bash
# Called by agents after committing their work.
# Acquires merge lock, merges main into current branch, updates main ref.
#
# Exit codes:
#   0 = success (merged to main)
#   1 = merge conflicts (agent should resolve, then re-run this script)
#   2 = tests failed (agent should fix, then re-run this script)

set -e

LOCK_DIR="$(git rev-parse --show-toplevel)/../.merge.lock"

# --- Acquire merge lock (spin-wait) ---
echo "Acquiring merge lock..."
while ! mkdir "$LOCK_DIR" 2>/dev/null; do
    sleep 2
done
echo "Lock acquired."

# --- Merge main into current branch ---
echo "Merging main into current branch..."
if ! git merge main --no-edit 2>&1; then
    echo ""
    echo "MERGE CONFLICT detected."
    echo "Resolve the conflicts, then run: ./merge_to_main.sh"
    # Release lock so agent can work on conflicts and retry
    rmdir "$LOCK_DIR" 2>/dev/null || true
    exit 1
fi

# --- Run tests ---
echo "Running tests..."
source /Users/fewu/Documents/venv/bin/activate
if ! ./run_tests.sh 2>&1; then
    echo ""
    echo "TESTS FAILED after merge."
    echo "Fix the issues, commit, then run: ./merge_to_main.sh"
    # Undo the merge so agent can fix cleanly
    git reset --hard HEAD~1 2>/dev/null || true
    # Release lock
    rmdir "$LOCK_DIR" 2>/dev/null || true
    exit 2
fi

# --- Update main ref to current HEAD ---
echo "Updating main branch..."
git branch -f main HEAD

# --- Release lock ---
rmdir "$LOCK_DIR" 2>/dev/null || true

echo ""
echo "SUCCESS: Merged to main at $(git rev-parse --short HEAD)"
