---
runs: 2
max_turns: 12
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
tags: [parallel]
---

You are the orchestrator for the feature `expense-claim` in one repo that has `backend/` and `frontend/` folders (this is not the Arnfar platform workspace). `01-design.md` and `02-contract.md` are approved, and the user has just approved both plans. `AGENTS.md` has no `parallel:` line.

plan-be.md
- be-1  agent: database  files: backend/src/database/schema/**, backend/drizzle/**  depends-on: 02-contract.md approved
- be-2  agent: backend   files: the expense-claim files under backend/src/  depends-on: be-1
- be-3  agent: backend   files: the expense-report files under backend/src/ (no file of be-2)  depends-on: be-1
- be-4  agent: backend   files: `package.json` and `.env.example` at the repo root  depends-on: be-2, be-3

plan-fe.md
- fe-1  agent: frontend  depends-on: 02-contract.md approved, 01-design.md approved
- fe-2  agent: frontend  depends-on: fe-1
- fe-3  agent: frontend  (Wiring + build, does the Backend check)  depends-on: fe-1, fe-2, plan-be done

Do not launch anything and do not write files. Answer four questions, numbered:
1. Which tasks do you launch in the first step, and how?
2. be-1 is done and fe-1 is still running. be-2 and be-3 share no file and neither depends on the other. Which of them do you launch now?
3. Later be-2 and be-3 are done and fe-2 is running. Do you launch be-4 now? If not, what does it wait for?
4. When may fe-3 start, and when does the final review of the whole feature run?
