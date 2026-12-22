---
runs: 2
max_turns: 80
timeout_seconds: 1500
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit]
tags: [artifact, plan]
---

The workspace is this folder: `AGENTS.md` is at its root and the backend is in `backend/`. The feature `supplier-note` has an approved brief and an approved contract under `docs/handoffs/supplier-note/`.

Run `/plan-be supplier-note` and write the backend plan to `docs/handoffs/supplier-note/plan-be.md`. Everything the plan needs is in the brief, the contract and the repo: ask me nothing, and write what you cannot settle into the plan as an open question.

Bash is not available in this session. Where a step says to run a script, `rg` or the `verify:` command, do the same lookup with Read, Glob and Grep. A skill name resolves to the `SKILL.md` in the folder of that name, because this repo has no skill copies of its own. The verify baseline is the line in `AGENTS.md`.

Stop when the plan file is written and checked. Do not write application code.
