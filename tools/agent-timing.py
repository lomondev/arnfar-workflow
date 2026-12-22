#!/usr/bin/env python3
"""agent-timing.py [--since YYYY-MM-DD] [--match text] : where past sub-agent runs on this machine spent their time.

Reads ~/.claude/projects (Claude Code transcripts) and prints totals only: durations, turn and tool-call counts.
No message text, path or command is printed. --match keeps projects whose folder name contains the text.
Tool time includes any wait for a permission answer. Runs longer than 4 hours are left out as idle."""
import argparse
import collections
import glob
import json
import os
import re
from datetime import datetime

READS = {"Read", "Grep", "Glob"}
VERIFY = re.compile(r"\b(tsc|typecheck|vitest|jest|cargo (test|check)|go test|bun (run )?(test|typecheck))\b")
LOOK = re.compile(r"^\s*(cd [^;&]+(&&|;)\s*)?(rg|grep|cat|sed -n|ls|find|head|tail|wc|git (status|diff|log|show))\b")


def stamp(text: str) -> float:
    return datetime.fromisoformat(text.replace("Z", "+00:00")).timestamp()


def day(text: str) -> float:
    """--since as a timestamp; a value that is not a date is a usage error, not a traceback."""
    try:
        return datetime.fromisoformat(text).timestamp()
    except ValueError:
        raise argparse.ArgumentTypeError(f"not a date (YYYY-MM-DD): {text}") from None


def read_run(path: str) -> dict | None:
    turns: dict[str, list[str]] = {}
    opened: dict[str, float] = {}
    spans: list[tuple[float, float]] = []
    first = last = None
    verify_calls = 0
    with open(path, errors="replace") as handle:
        for line in handle:
            try:
                entry = json.loads(line)
            except json.JSONDecodeError:
                continue
            if entry.get("type") not in ("user", "assistant") or not entry.get("timestamp"):
                continue
            now = stamp(entry["timestamp"])
            first = now if first is None else first
            last = now
            message = entry.get("message") or {}
            content = message.get("content")
            if entry["type"] == "assistant":
                calls = turns.setdefault(message.get("id", str(now)), [])
            if not isinstance(content, list):
                continue
            for block in content:
                if not isinstance(block, dict):
                    continue
                if block.get("type") == "tool_use":
                    opened[block["id"]] = now
                    name = block.get("name", "")
                    command = (block.get("input") or {}).get("command", "") if name == "Bash" else ""
                    verify_calls += 1 if VERIFY.search(command) else 0
                    calls.append("look" if name in READS or LOOK.search(command) else "act")
                elif block.get("type") == "tool_result" and block.get("tool_use_id") in opened:
                    spans.append((opened.pop(block["tool_use_id"]), now))
    if first is None or len(turns) < 2 or last - first > 4 * 3600:
        return None
    busy = reach = 0.0
    for start, end in sorted(spans):
        busy += max(0.0, end - max(start, reach))
        reach = max(reach, end)
    return {"wall": last - first, "tool": busy, "turns": list(turns.values()), "verify": verify_calls}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--since", type=day, default=0.0, help="only runs whose file changed on or after this date")
    parser.add_argument("--match", default="", help="only project folders containing this text")
    args = parser.parse_args()
    since = args.since
    root = os.path.expanduser("~/.claude/projects")
    runs = []
    for path in glob.glob(f"{root}/*/*/subagents/**/agent-*.jsonl", recursive=True):
        if args.match in path[len(root) + 1 :].split("/")[0] and os.path.getmtime(path) >= since:
            run = read_run(path)
            if run:
                runs.append(run)
    if not runs:
        print("no sub-agent runs found")
        return
    wall = sum(r["wall"] for r in runs)
    tool = sum(r["tool"] for r in runs)
    turns = [t for r in runs for t in r["turns"]]
    shape = collections.Counter("batched" if len(t) > 1 else "one read" if t == ["look"] else "other" for t in turns)
    middle = sorted(r["wall"] for r in runs)[len(runs) // 2]
    print(f"runs: {len(runs)} | total {wall / 3600:.1f} h | median {middle / 60:.1f} min")
    print(f"model {100 * (wall - tool) / wall:.0f}% | tools {100 * tool / wall:.0f}%")
    print(f"turns per run {len(turns) / len(runs):.1f} | model time per turn {(wall - tool) / len(turns):.1f} s")
    print(f"turns with 2+ tool calls {100 * shape['batched'] / len(turns):.1f}% | turns that only read one thing {100 * shape['one read'] / len(turns):.1f}%")
    print(f"type check or test commands per run {sum(r['verify'] for r in runs) / len(runs):.1f}")


if __name__ == "__main__":
    main()
