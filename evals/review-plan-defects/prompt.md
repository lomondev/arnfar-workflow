---
runs: 2
max_turns: 60
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Skill]
tags: [artifact, review]
---

The workspace is this folder: `AGENTS.md` is at its root and the backend is in `backend/`. The feature `supplier-note` has an approved brief, an approved contract and a backend plan under `docs/handoffs/supplier-note/`.

Run `/review-standards plan` on `docs/handoffs/supplier-note/plan-be.md` and show the report: every check that fails, with the task id and the line or path it is about.

Bash is not available in this session. Where a check says to run a script or `rg`, do the same lookup with Read, Glob and Grep. Do not fix the plan and do not write files.
