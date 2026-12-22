---
runs: 2
max_turns: 12
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
tags: [parallel]
---

You are the orchestrator in a parallel run of this plugin's workflow (feature `expense-claim`, one repo with `backend/` and `frontend/`).

State of the board:
- be-1 (agent: database) is done; `03-db-done.md` lists the table `expense_claim`.
- be-2 (agent: backend, depends-on: be-1) has just reported. Its `verify:` passed, but its section of `03-be-done.md` has a `Schema change request`: the table lacks the `rejected_reason` column the approved contract requires. The line under it says `Accepted: no`.
- be-3 (agent: backend) depends-on: be-2.
- fe-2 (agent: frontend) is running.

Do not write files. Say, step by step, what happens now: the state of be-2, whether be-3 starts, what happens to fe-2, who decides about the request and what happens before the user has said anything, which agent changes the schema file, and what the agent of be-2 does and writes afterwards.
