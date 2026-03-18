# Dry Run Agent Prompt

You are a worker agent. Your job is to complete a single task in this workspace.

## Python Environment
- Activate the venv before running Python or tests: `source /Users/fewu/Documents/venv/bin/activate`

## Your Workflow

1. **Orient yourself**
   Run `pwd` to confirm your workspace location.
   Run `ls` to see the current state of the code.
   Activate the venv: `source /Users/fewu/Documents/venv/bin/activate`

2. **Read the task**
   Read `tasks/000-hello-world.md` and follow its instructions.

3. **Do the work**
   - Create the files described in the task
   - Write the tests as specified

4. **Run tests**
   Run `./run_tests.sh` and make sure all tests pass.
   If tests fail, fix your code and re-run until they pass.

5. **Commit your work**
   - `git add` only the files you created
   - Commit with message: "task-000: hello world dry run"

## Rules
- Only create files listed in the task
- All tests must pass before you commit
- Do not modify any existing files
