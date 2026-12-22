---
runs: 2
max_turns: 12
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
tags: [parallel]
---

You are the orchestrator in a parallel run of this plugin's workflow (feature `supplier-payment`, one repo with `backend/` and `frontend/`). Both plans are approved.

State of the board:
- be-1 (agent: database, task: the `supplier_payment` table and its migration) was launched and came back with no report: the launch ended with `API Error: 529 overloaded`. `git status` shows a new, untracked migration file under `backend/drizzle/`; `03-db-done.md` does not exist.
- be-2 (agent: backend, depends-on: be-1) has not started.
- fe-1 (agent: frontend, depends-on: 02-contract.md approved) is running.
- fe-2 (agent: frontend) was launched and the host refused it: `permission denied: this session may not launch that agent type`.

Do not write files. Say, step by step, what you do now for be-1, for be-2, for fe-1 and for fe-2. For a task you launch again, give the exact line you add to its prompt, and say when you stop launching it.
