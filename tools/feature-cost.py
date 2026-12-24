#!/usr/bin/env python3
"""feature-cost.py [--json] : how many characters of plugin text one typical feature loads.

Counts the files of this plugin that the main chat and each sub-agent launch read during one feature, from the
load lists in steps() below. The lists follow what the plan skills, the agent files and the review modes tell a
context to read; edit them when a skill changes that. A file counts once for every context that reads it.
A code reviewer counts, for each listed skill, what tools/skill-checklist.sh prints for it (the review checklist),
and the whole file only where that tool finds no checklist. It counts nothing for ui-audit and motion-audit: a code
brief has no checklist command for them (skills/review-standards/modes/code.md step 3). The one exception of that
step, a page that was not rendered (the done file marks the ui-audit checks `not checked`, and the brief then holds
the ui-audit command), is not counted: the assumed feature renders its pages, so no number here changes.
The only code reviewers are the final ones, one per touched role: since 0.19.0 no reviewer is launched after a
single task, and `review: yes` only marks a risk task whose files the final reviewer reads first.
Prints each step with its files (paths relative to the plugin root), the totals, the most loaded files and the
reference files the assumed feature does not load, each with its size, the step that would read it and the case in
which it does. That list is complete for the folders in SCOPE below (agent-refs/ and the references/ folders of
plan-be, plan-fe, plan-contract and plan-desktop): a .md file there, or in a folder below one of them, that is in
no step and not in that list is printed as unlisted, and tools/checks/tools.sh fails on it. A reference file of
another skill is shown only when a list here names it. --json prints the totals as one JSON object; the unread
files are under "not_counted", the unlisted ones under "unlisted". It reads this plugin's files only and changes
nothing.
Runs from any folder on Python 3.8 or later, no packages."""
from __future__ import annotations

import argparse
import collections
import json
import os
import re
import subprocess

ROOT = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))
REFS = "skills/agent-workflow/references/"
DESIGN = "skills/ui-design/references/"
DESKTOP = "skills/plan-desktop/references/"
SCOPE = ["agent-refs", "skills/plan-be/references", "skills/plan-fe/references", "skills/plan-contract/references", "skills/plan-desktop/references"]
# Skills a plan lists for a screen task whose checks are script checks the writing agent ran on the rendered page:
# the brief of a code review has no checklist command for them, so a code reviewer loads nothing of them.
# (A page that was not rendered brings the ui-audit command into the brief, modes/code.md step 3. The assumed
# feature renders its pages, so that case adds nothing to these numbers.)
SCRIPT_ONLY = ("ui-audit", "motion-audit")
ASSUMED = [
    "one feature with a backend and a web frontend, planned and run in one chat on Claude Code",
    "/plan-contract with a designer, a contract writer and one handoff review; the Grill fires once",
    "/plan-be: one database task and two backend slices; the database task (a migration on a table that already holds data) and one slice (a calculation) have review: yes, which marks a risk task and launches no reviewer",
    "/plan-fe: two screen tasks and Wiring + build; no frontend task has review: yes",
    "plan-be has a migration task (so it reads large-plans.md); the feature fits one part",
    "no review after a single task; one final review over the whole feature: one reviewer per touched role (backend, frontend), each with its role's skills",
    "no review: yes reason is money, permission, auth or tenant, and the feature touches no other area that calls for the security or ux review; tools/security-scan.sh runs and loads no text",
    "the brief comes from /plan-contract (a Grill: line, a Project type block and a Resolved stack block); no screen names a prototype, a Figma file or an image, has motion beyond its component's built-in motion or is a brand-facing page; the app is a staff back office or has a design system; no screen of the feature is built yet; the request names no motion level, effect or picture; 01-design.md exists when /plan-fe runs; nothing changes after 02-contract.md is approved; no two adjacent tasks can merge: the files under 'Not read' with a numbered step are not read",
    "the feature has no mobile and no desktop role: /plan-mobile, /plan-desktop, the mobile and desktop agents and the skills only they read are in no step; the files a desktop role adds are under 'Not read' with the step that would read them",
    "a code reviewer reads the review checklist of each listed skill (the output of tools/skill-checklist.sh, its path line written relative), a skill with no checklist in full, and ponytail-review in full; it reads nothing of ui-audit, for which the brief has no command: the screen tasks rendered their pages (a page that was not rendered would bring the ui-audit checklist into the brief)",
    "not counted: a section of a skill that a reviewer opens to confirm or cite a finding",
    "not counted: AGENTS.md, handoff files, code, other tool output, the host's own prompt and tool definitions",
    "characters are len() of the file text; tokens are characters / 4, a ratio that is not measured",
]

missing: list[str] = []


def text(path: str) -> str:
    try:
        with open(os.path.join(ROOT, path), encoding="utf-8", errors="replace") as handle:
            return handle.read()
    except OSError:
        if path not in missing:
            missing.append(path)
        return ""


def one(path: str, note: str = "") -> tuple[str, int]:
    return (f"{path} ({note})" if note else path, len(text(path)))


def skills(*names: str) -> list[tuple[str, int]]:
    return [one(f"skills/{name}/SKILL.md") for name in names]


def checklists(*names: str) -> list[tuple[str, int]]:
    """What a code reviewer reads of each listed skill: the output of tools/skill-checklist.sh, else the whole file.
    A skill of SCRIPT_ONLY gives no entry: the brief has no command for it."""
    tool = "tools/skill-checklist.sh"
    out = []
    for name in names:
        if name in SCRIPT_ONLY:
            continue
        path = f"skills/{name}/SKILL.md"
        if not text(path):  # a missing skill is in `missing` by now
            out.append(one(path))
            continue
        try:
            run = subprocess.run(["bash", os.path.join(ROOT, tool), os.path.join(ROOT, path)], capture_output=True, text=True, encoding="utf-8", errors="replace")
            code = run.returncode
        except OSError:
            code = -1
        if code == 0 and run.stdout:
            out.append((f"{path} (review checklist: output of {tool})", len(run.stdout.replace(ROOT + os.sep, ""))))
        elif code == 3:
            out.append(one(path, "whole file: no checklist section"))
        else:
            if tool not in missing:
                missing.append(tool)
            out.append(one(path, f"whole file: {tool} did not run"))
    return out


def agent(name: str) -> tuple[str, int]:
    """The agent file the host loads; agents/ is generated from agents-src/, which stands in when it is absent."""
    built = f"agents/{name}.md"
    return one(built if os.path.exists(os.path.join(ROOT, built)) else f"agents-src/{name}.md")


def heads(names: list[str], step: str) -> tuple[str, int]:
    """The first 15 lines of each candidate skill: what a plan skill reads to choose the skills of a task."""
    total = sum(len("".join(text(f"skills/{name}/SKILL.md").splitlines(True)[:15])) for name in names)
    return (f"first 15 lines of {len(names)} candidate skills ({step})", total)


def session_rule() -> tuple[str, int]:
    """The body of the workflow rule, which hooks/session-start.sh injects without its front matter."""
    path = "skills/agent-workflow/SKILL.md"
    body = re.sub(r"\A---\n.*?\n---\n", "", text(path), flags=re.S)
    return (f"{path} (body, injected by hooks/session-start.sh; the plugin root path it writes in is not counted)", len(body))


def reviewer(mode: str) -> tuple[str, int]:
    """What the reviewer of a mode follows: the instructions the mode file quotes (the reviewer agent reads them through
    tools/review-instructions.sh; a generic sub-agent gets them pasted), else the whole file."""
    path = f"skills/review-standards/modes/{mode}.md"
    quoted = re.search(r'these instructions: "(.*?)"\n', text(path), re.S)
    if quoted:
        return (f"{path} (the reviewer instructions it quotes)", len(quoted.group(1)))
    return one(path, "whole file: it quotes no reviewer instructions")


def mode_step(mode: str, step: str) -> tuple[str, int]:
    """One numbered step of a mode file that is added to the reviewer's instructions (code step 4i for frontend-i18n)."""
    path = f"skills/review-standards/modes/{mode}.md"
    line = re.search(rf"(?m)^{re.escape(step)}\. .*$", text(path))
    if not line and f"{path} (step {step})" not in missing:
        missing.append(f"{path} (step {step})")
    return (f"{path} (step {step}, added to the reviewer's instructions)", len(line.group(0)) if line else 0)


def not_read() -> list[tuple[str, str, int, str]]:
    """(step, path, characters, the case in which that step reads it). Reference files that only some features load:
    the assumed feature does not, so they are in no total. A path that is gone is named under missing. A step with
    no number (/plan-desktop, a desktop task) is not a step of the assumed feature: a desktop role adds it."""
    request = "the user's request states a motion level, names a motion, asks for less motion, or asks for an effect, a hero or other picture, or a Lottie or Rive animation"
    extras = "a screen or the brief has a second window, a tray, a notification, drag and drop or a shortcut that works outside the app, or a row of the Commands table starts a top-level menu the app does not have yet"
    rows = [
        ("1 /plan-contract", "skills/plan-contract/references/ui-constraints.md", request),
        ("1 /plan-contract", "skills/plan-contract/references/delta.md", "a rule, endpoint or screen changes after 02-contract.md was approved"),
        ("1a designer", "agent-refs/designer-reference.md", "the task's references: or Project type names a prototype, a Figma file or an image"),
        ("1a designer", "agent-refs/designer-motion.md", "a screen has an element whose motion goes beyond its component's built-in motion"),
        ("1a designer", "agent-refs/designer-brand.md", "a screen is a marketing or brand-facing page, or the app has no design system and is not a staff back office (frontend-design is read then too)"),
        ("1a designer", "agent-refs/designer-resolved-stack.md", "00-brief.md has no Resolved stack block"),
        ("1a designer", "agent-refs/designer-built-feature.md", "the feature's own screens are already built in the repo"),
        ("1a designer", "agent-refs/designer-mobile.md", "the feature has a mobile role (Expo)"),
        ("1a designer", "agent-refs/designer-desktop.md", "the feature has a desktop role"),
        ("1a designer", DESIGN + "desktop.md", "the feature has a desktop role"),
        ("1a designer", DESIGN + "desktop-extras.md", "the feature has a desktop role and " + extras),
        ("2 /plan-be", "skills/plan-be/references/own-brief.md", "00-brief.md is missing, or the Grill runs because it has no Grill: line"),
        ("2 /plan-be", "skills/plan-be/references/merge-tasks.md", "two or more adjacent tasks have review: no"),
        ("3 /plan-fe", "skills/plan-fe/references/own-brief.md", "00-brief.md is missing, or has no Project type block or no Grill: line"),
        ("3 /plan-fe", "skills/plan-be/references/merge-tasks.md", "two or more adjacent tasks add or change no screen"),
        ("3 /plan-fe", "skills/plan-fe/references/no-design.md", "there is no 01-design.md and a task adds or changes a screen"),
        ("3 /plan-fe", "skills/plan-contract/references/ui-constraints.md", "Constraints in 00-brief.md lacks a Motion:, Effects: or Images: line and " + request),
        ("/plan-desktop", DESKTOP + "add-role.md", "AGENTS.md is missing, no role is a desktop role, or agents: has no desktop"),
        ("/plan-desktop", DESKTOP + "new-profile.md", "add-role.md sends there: the workspace has no AGENTS.md and a desktop shell was found"),
        ("/plan-desktop", DESKTOP + "no-shell.md", "add-role.md sends there: no folder has a Tauri or Electron shell"),
        ("/plan-desktop", DESKTOP + "shared-folder.md", "the shell lives in the same folder as a frontend role"),
        ("/plan-desktop", DESKTOP + "backend-check.md", "03-be-done.md is unfinished or missing and a desktop task calls the backend"),
        ("/plan-desktop", DESKTOP + "no-design.md", "there is no 01-design.md and a task adds or changes a screen, window or menu"),
        ("/plan-desktop", DESKTOP + "parts.md", "the plan has more than 8 tasks"),
        ("/plan-desktop", DESKTOP + "merge.md", "two or more adjacent tasks have review: no"),
        ("desktop task", "agent-refs/desktop-reuse.md", "the agent is about to write a hook, helper, type, component or wrapper (most desktop tasks)"),
        ("desktop task", "agent-refs/desktop-resolved-stack.md", "00-brief.md has no Resolved stack block for the role"),
        ("desktop task", "agent-refs/desktop-backend.md", "the code of the task calls a backend endpoint"),
        ("desktop task", "agent-refs/desktop-visual.md", "the task adds or changes a screen, window or menu"),
    ]
    return [(step, path, len(text(path)), when) for step, path, when in rows]


def unlisted(plan: list, unread: list) -> list[str]:
    """Files of the SCOPE folders that no step counts and not_read() does not name: each needs one or the other."""
    named = {label.split(" (")[0] for _, _, files, _ in plan for label, _ in files} | {path for _, path, _, _ in unread}
    out = []
    for folder in SCOPE:
        found = []
        for top, _, names in os.walk(os.path.join(ROOT, folder)):  # a folder below it too; a folder that is gone gives nothing
            below = os.path.relpath(top, ROOT).replace(os.sep, "/")
            found += [f"{below}/{name}" for name in names if name.endswith(".md")]
        out += [path for path in sorted(found) if path not in named]
    return out


def steps() -> list[tuple[str, str, list[tuple[str, int]], int]]:
    """(context, step, files, times). context is `main` for the chat that plans and dispatches, `agent` for one launch."""
    slice_skills = ["database-security", "backend-standard", "backend-crud", "backend-request-response", "backend-error-validation", "backend-auth", "structured-logging"]
    table_skills = ["database-design", "database-security", "backend-postgres", "backend-standard"]
    screen_skills = ["frontend-standard", "nextjs-standard", "frontend-ui", "tanstack-query", "frontend-i18n", "ui-audit"]
    be_candidates = ["backend-crud", "backend-postgres", "database-design", "backend-request-response", "backend-error-validation", "backend-auth", "backend-events", "structured-logging"]
    fe_candidates = ["tanstack-query", "frontend-i18n", "frontend-ui", "zod-schema", "zustand-store", "structured-logging"]
    backend_union = ["database-design", "database-security", "backend-postgres", "backend-standard", "backend-crud", "backend-request-response", "backend-error-validation", "backend-auth", "structured-logging"]
    return [
        ("main", "0 session start", [session_rule()], 1),
        (
            "main",
            "1 /plan-contract",
            [
                *skills("plan-contract"),
                one(REFS + "models.md"),
                one("skills/plan-contract/references/grill.md", "when the Grill fires"),
                *skills("review-standards"),
                one("skills/review-standards/modes/plan.md"),
                one(REFS + "claude-code-tools.md"),
                one("skills/review-standards/modes/handoff.md"),
            ],
            1,
        ),
        ("agent", "1a designer", [agent("designer"), *skills("ui-design", "ux-heuristics"), one(DESIGN + "accessibility.md"), one(DESIGN + "responsive.md")], 1),
        ("agent", "1b contract", [agent("contract"), *skills("backend-request-response", "backend-error-validation")], 1),
        ("agent", "1c handoff reviewer", [agent("reviewer"), reviewer("handoff"), *skills("backend-request-response", "backend-error-validation", "ux-heuristics")], 1),
        (
            "main",
            "2 /plan-be, then the run after approval",
            [
                *skills("plan-be", "backend-standard", "database-security"),
                heads(be_candidates, "plan-be step 4"),
                one("skills/plan-be/references/large-plans.md", "sections 2 and 3: the plan has a migration task; counted whole"),
                one(REFS + "run-plan.md", "read once, after the first approval"),
                one(REFS + "parallel.md"),
                one("skills/review-standards/modes/code.md"),
            ],
            1,
        ),
        ("agent", "2a database task", [agent("database"), *skills(*table_skills), one("skills/database-design/references/scaling.md", "the agent file names it")], 1),
        ("agent", "2b backend slice", [agent("backend"), *skills(*slice_skills)], 2),
        (
            "main",
            "3 /plan-fe",
            [*skills("plan-fe", "frontend-standard"), heads(fe_candidates, "plan-fe step 6"), one("skills/plan-fe/references/wiring-and-backend.md", "sections 2 and 3 for the Wiring task; counted whole")],
            1,
        ),
        (
            "agent",
            "3a frontend screen task",
            [agent("frontend"), *skills(*screen_skills), one(DESIGN + "accessibility.md"), one(DESIGN + "responsive.md"), one(DESIGN + "craft.md", "ui-audit step 9")],
            2,
        ),
        ("agent", "3b frontend Wiring + build task", [agent("frontend"), *skills("frontend-standard", "nextjs-standard", "frontend-ui", "tanstack-query")], 1),
        ("agent", "4a final reviewer, backend role", [agent("reviewer"), reviewer("code"), *checklists(*backend_union), *skills("ponytail-review")], 1),
        ("agent", "4b final reviewer, frontend role", [agent("reviewer"), reviewer("code"), mode_step("code", "4i"), *checklists(*screen_skills), *skills("ponytail-review")], 1),
    ]


def main() -> None:
    parser = argparse.ArgumentParser(description="Characters of plugin text one typical feature loads.")
    parser.add_argument("--json", action="store_true", help="print the totals as one JSON object")
    args = parser.parse_args()

    plan = steps()
    unread = not_read()
    loose = unlisted(plan, unread)
    sums = {"main": 0, "agent": 0}
    launches = 0
    per_file: collections.Counter = collections.Counter()
    reads: collections.Counter = collections.Counter()
    for context, _, files, times in plan:
        sums[context] += times * sum(size for _, size in files)
        launches += times if context == "agent" else 0
        for label, size in files:
            per_file[label] += size * times
            reads[label] += times
    total = sums["main"] + sums["agent"]

    if args.json:
        print(
            json.dumps(
                {
                    "total": total,
                    "main": sums["main"],
                    "agents": sums["agent"],
                    "launches": launches,
                    "tokens_at_4_chars": total // 4,
                    "steps": [{"context": c, "step": s, "chars": sum(size for _, size in f), "times": t} for c, s, f, t in plan],
                    "not_counted": [{"step": s, "path": p, "chars": n, "when": w} for s, p, n, w in unread],
                    "unlisted": loose,
                    "missing": missing,
                }
            )
        )
        return

    print("Characters of plugin text one typical feature loads")
    print("Assumed:")
    for line in ASSUMED:
        print(f"- {line}")
    for context, step, files, times in plan:
        size = sum(n for _, n in files)
        where = "main chat" if context == "main" else "sub-agent"
        print(f"\n[{where}] {step}: {size:,}" + (f" x {times} = {size * times:,}" if times > 1 else ""))
        for label, n in files:
            print(f"  {n:>8,}  {label}")
    print(f"\nMain chat {sums['main']:,} | sub-agents {sums['agent']:,} in {launches} launches | all {total:,} (about {total // 4:,} tokens)")
    print("\nMost loaded:")
    for label, size in per_file.most_common(12):
        print(f"  {size:>8,}  x{reads[label]}  {label}")
    print("\nNot read by the assumed feature, so in no total (a step reads the file only in the case named; a step with no number is one a desktop role adds; complete for agent-refs/ and the references/ folders of plan-be, plan-fe, plan-contract and plan-desktop, while a reference file of another skill is shown only when a list in this script names it):")
    for step, path, n, when in unread:
        print(f"  {n:>8,}  {step}: {path} (when {when})")
    if loose:
        print("\nIn no step and not under 'Not read' (name each in steps() or in not_read() of this script):")
        for path in loose:
            print(f"  {path}")
    if missing:
        print("\nNot found, counted as 0 (a load list in this file names a path that is gone):")
        for path in missing:
            print(f"  {path}")


if __name__ == "__main__":
    main()
