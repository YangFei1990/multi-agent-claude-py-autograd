#!/bin/bash
# Run the project test suite.
# Agents call this before every commit.

set -e

# Activate Python venv
source /Users/fewu/Documents/venv/bin/activate

echo "Running autograd test suite..."

# Run pytest with verbose output
python -m pytest tests/ -v

# Capture the exit code
EXIT_CODE=$?

# Report results
if [ $EXIT_CODE -eq 0 ]; then
    echo "✅ All tests passed!"
else
    echo "❌ Some tests failed. Please check the output above."
fi

exit $EXIT_CODE