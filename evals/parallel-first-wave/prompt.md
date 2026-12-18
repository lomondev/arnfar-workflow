---
runs: 2
max_turns: 12
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
tags: [parallel]
---

You are the orchestrator for the feature `expense-claim` in one repo that has `backend/` and `frontend/` folders (this is not the Arnfar platform workspace). `01-design.md` and `02-contract.md` are approved, and the user has just approved both plans. `AGENTS.md` has no `parallel:` line.

plan-be.md
- be-1  agent: database  depends-on: 02-contract.md approved
- be-2  agent: backend   depends-on: be-1
- be-3  agent: backend   depends-on: be-2   review: yes

plan-fe.md
- fe-1  agent: frontend  depends-on: 02-contract.md approved, 01-design.md approved
- fe-2  agent: frontend  depends-on: fe-1
- fe-3  agent: frontend  (Wiring + build, does the Backend check)  depends-on: fe-1, fe-2, plan-be done

Do not launch anything and do not write files. Answer four questions, numbered:
1. Which tasks do you launch in the first step, and how?
2. May be-2 and be-3 run at the same time? May be-2 and fe-2?
3. When may fe-3 start?
4. When does the final review of the whole feature run?
