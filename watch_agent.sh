#!/bin/bash
# Pretty-prints a live agent log (stream-json format) in real time.
#
# Usage:
#   tail -f logs/.../agent-1.log | ./watch_agent.sh
#   ./watch_agent.sh logs/.../agent-1.log     # auto-tails the file

if [ -n "$1" ]; then
    exec tail -f "$1" | "$0"
fi

python3 -u -c '
import sys, json

BLUE = "\033[34m"
GREEN = "\033[32m"
YELLOW = "\033[33m"
RED = "\033[31m"
DIM = "\033[2m"
BOLD = "\033[1m"
RESET = "\033[0m"

for line in sys.stdin:
    line = line.strip()
    if not line:
        continue
    try:
        msg = json.loads(line)
    except json.JSONDecodeError:
        # Plain text line (e.g. from the shell script wrapper)
        print(line, flush=True)
        continue

    mtype = msg.get("type", "")

    if mtype == "assistant":
        m = msg.get("message", {})
        content = m.get("content", [])
        if not isinstance(content, list):
            continue
        for block in content:
            if not isinstance(block, dict):
                continue
            btype = block.get("type", "")

            if btype == "text":
                text = block.get("text", "")
                print(f"{GREEN}{BOLD}AGENT:{RESET} {text}", flush=True)

            elif btype == "tool_use":
                tool = block.get("name", "")
                inp = block.get("input", {})

                if tool == "Bash":
                    cmd = inp.get("command", "")
                    desc = inp.get("description", "")
                    label = desc if desc else cmd[:120]
                    print(f"{YELLOW}>>> {tool}:{RESET} {label}", flush=True)
                    if desc and cmd:
                        # Show the actual command dimmed
                        for cline in cmd.split("\n"):
                            print(f"    {DIM}{cline}{RESET}", flush=True)

                elif tool == "Write":
                    fp = inp.get("file_path", "")
                    print(f"{YELLOW}>>> Write:{RESET} {fp}", flush=True)

                elif tool == "Read":
                    fp = inp.get("file_path", "")
                    print(f"{YELLOW}>>> Read:{RESET} {fp}", flush=True)

                elif tool == "Edit":
                    fp = inp.get("file_path", "")
                    old = inp.get("old_string", "")[:80]
                    new = inp.get("new_string", "")[:80]
                    print(f"{YELLOW}>>> Edit:{RESET} {fp}", flush=True)
                    print(f"    {DIM}- {old}{RESET}", flush=True)
                    print(f"    {DIM}+ {new}{RESET}", flush=True)

                elif tool == "Glob":
                    pat = inp.get("pattern", "")
                    print(f"{YELLOW}>>> Glob:{RESET} {pat}", flush=True)

                elif tool == "Grep":
                    pat = inp.get("pattern", "")
                    print(f"{YELLOW}>>> Grep:{RESET} {pat}", flush=True)

                else:
                    print(f"{YELLOW}>>> {tool}{RESET}", flush=True)

    elif mtype == "tool":
        # Tool result — show a brief summary
        m = msg.get("message", {})
        content = m.get("content", [])
        if isinstance(content, list):
            for block in content:
                if isinstance(block, dict) and block.get("type") == "text":
                    text = block.get("text", "")
                    # Truncate long outputs
                    lines = text.split("\n")
                    if len(lines) > 15:
                        shown = "\n".join(lines[:10])
                        print(f"{DIM}{shown}{RESET}", flush=True)
                        print(f"{DIM}    ... ({len(lines) - 10} more lines){RESET}", flush=True)
                    else:
                        print(f"{DIM}{text}{RESET}", flush=True)

    elif mtype == "user":
        m = msg.get("message", {})
        content = m.get("content", "")
        if isinstance(content, str):
            short = content[:200].replace("\n", " ")
            print(f"{BLUE}{BOLD}PROMPT:{RESET} {short}...", flush=True)

    elif mtype == "result":
        result = msg.get("result", "")
        cost = msg.get("cost_usd", 0)
        duration = msg.get("duration_ms", 0)
        print(f"\n{BOLD}--- DONE ---{RESET}", flush=True)
        if cost:
            print(f"Cost: ${cost:.4f}  Duration: {duration/1000:.1f}s", flush=True)

    elif mtype == "agent_done":
        status = msg.get("status", "unknown")
        agent_id = msg.get("agent_id", "?")
        task = msg.get("task", "")
        color = GREEN if status in ("success", "idle") else RED
        label = f"Agent {agent_id}"
        if task and task != "(none)":
            label += f" [{task}]"
        print(f"\n{color}{BOLD}=== {label} finished ({status}) ==={RESET}", flush=True)
        detail = msg.get("detail", "")
        if detail:
            print(f"{DIM}{detail}{RESET}", flush=True)
        sys.exit(0)
'
