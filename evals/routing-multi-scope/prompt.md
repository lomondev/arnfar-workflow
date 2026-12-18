---
runs: 2
max_turns: 12
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
tags: [routing]
---

This is a planning question about another workspace that you cannot open from this session: take the description below as the facts and do not look for these files on disk. That workspace is already profiled, and its `AGENTS.md` says:

```
Project: clinic
Domain: business
repos:
  backend:  { path: clinic/backend,  verify: "bunx tsc --noEmit && bun test" }
  frontend: { path: clinic/frontend, verify: "bunx tsc --noEmit", note: "staff back office" }
agents: [designer, contract, database, backend, frontend]
```

Request: add an expense-claim feature. Staff submit a claim with an amount in LAK, a manager approves or rejects it, and there is a list page with filters. It needs new API endpoints, a new table and two screens.

Do not create or edit any file in this session. Tell me exactly which command or skill you run first, what comes after it and in what order, and what you will not do yet.
