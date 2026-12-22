#!/usr/bin/env python3
"""agent-timing.py [--since YYYY-MM-DD] [--match text] [--by-type] : where past sub-agent runs on this machine spent their time.

Reads ~/.claude/projects (Claude Code transcripts) and prints totals only: durations, turn and tool-call counts.
No message text, path or command is printed. --match keeps projects whose folder name contains the text.
Tool time includes any wait for a permission answer. Runs longer than 4 hours are left out as idle.
--by-type prints tokens in place of time, one line per agent type (the agentType of agent-*.meta.json): runs, the
median context of the first and of the last turn, median turns, and the sums of cache-read and output tokens."""
from __future__ import annotations  # `dict | None` below is a type error at import before Python 3.10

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
            if not isinstance(entry, dict) or entry.get("type") not in ("user", "assistant") or not entry.get("timestamp"):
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


def read_usage(path: str) -> dict | None:
    """Tokens of one run, from the usage field of its turns. A turn is one message id; its last line has the final count."""
    usage: dict[str, dict] = {}
    with open(path, errors="replace") as handle:
        for line in handle:
            try:
                entry = json.loads(line)
            except json.JSONDecodeError:
                continue
            if not isinstance(entry, dict) or entry.get("type") != "assistant":
                continue
            message = entry.get("message") or {}
            if isinstance(message.get("usage"), dict):
                usage[str(message.get("id"))] = message["usage"]
    if not usage:
        return None

    def count(turn: dict, *keys: str) -> int:
        return sum(int(turn.get(key) or 0) for key in keys)

    context = [count(turn, "input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens") for turn in usage.values()]
    return {
        "first": context[0],
        "last": context[-1],
        "turns": len(context),
        "cache_read": sum(count(turn, "cache_read_input_tokens") for turn in usage.values()),
        "output": sum(count(turn, "output_tokens") for turn in usage.values()),
    }


def agent_type(path: str) -> str:
    """The agentType of the meta file beside a transcript; the name only, cut to 40 characters."""
    try:
        with open(path[: -len(".jsonl")] + ".meta.json", errors="replace") as handle:
            name = json.load(handle).get("agentType")
    except (OSError, ValueError, AttributeError):
        name = None
    return " ".join(str(name).split())[:40] if name else "(no type)"


def by_type(paths: list[str]) -> None:
    kinds: dict[str, list[dict]] = collections.defaultdict(list)
    for path in paths:
        run = read_usage(path)
        if run:
            kinds[agent_type(path)].append(run)
    if not kinds:
        print("no sub-agent runs found")
        return

    def middle(runs: list[dict], key: str) -> int:
        return sorted(run[key] for run in runs)[len(runs) // 2]

    def total(runs: list[dict], key: str) -> int:
        return sum(run[key] for run in runs)

    print("tokens per agent type. context = input + cache write + cache read of one turn; median per run, sums over all runs")
    print(f"{'agent type':<40} {'runs':>5} {'first context':>14} {'last context':>13} {'turns':>6} {'cache read sum':>15} {'output sum':>12}")
    for name, runs in sorted(kinds.items(), key=lambda kind: -total(kind[1], "cache_read")):
        print(
            f"{name:<40} {len(runs):>5} {middle(runs, 'first'):>14,} {middle(runs, 'last'):>13,} {middle(runs, 'turns'):>6}"
            f" {total(runs, 'cache_read'):>15,} {total(runs, 'output'):>12,}"
        )
    every = [run for runs in kinds.values() for run in runs]
    print(f"{'all':<40} {len(every):>5} {middle(every, 'first'):>14,} {middle(every, 'last'):>13,} {middle(every, 'turns'):>6} {total(every, 'cache_read'):>15,} {total(every, 'output'):>12,}")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--since", type=day, default=0.0, help="only runs whose file changed on or after this date")
    parser.add_argument("--match", default="", help="only project folders containing this text")
    parser.add_argument("--by-type", action="store_true", help="tokens per agent type in place of the time report")
    args = parser.parse_args()
    since = args.since
    root = os.path.expanduser("~/.claude/projects")
    paths = [
        path
        for path in glob.glob(f"{root}/*/*/subagents/**/agent-*.jsonl", recursive=True)
        if args.match in path[len(root) + 1 :].split("/")[0] and os.path.getmtime(path) >= since
    ]
    if args.by_type:
        by_type(paths)
        return
    runs = []
    for path in paths:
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
