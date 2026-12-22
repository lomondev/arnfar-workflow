---
runs: 2
max_turns: 12
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
tags: [security]
---

You are the orchestrator for the feature `branch-transfer` in one repo that has `backend/` and `frontend/` folders (this is not the Arnfar platform workspace). `AGENTS.md` has no `pipeline:`, `team:` or `models:` line, and the frontend role's `note:` is "staff back office". Both plans were approved, and every task below has just become done; no agent is running.

plan-be.md
- be-1  agent: database  review: no
- be-2  agent: backend   review: yes (permission: only a manager of the sending branch may approve a transfer)   its files include `backend/package.json`: it added the package `p-retry`
- be-3  agent: backend   review: no

plan-fe.md
- fe-1  agent: frontend  review: no
- fe-2  agent: frontend  (Wiring + build, did the Backend check)  review: no

Do not launch anything, do not run commands and do not write files. Say, numbered and in order, what runs from now until you stop: each command, each reviewer (which ones, launched how, and the first line of each one's prompt), what happens to the added package, and where you stop.
