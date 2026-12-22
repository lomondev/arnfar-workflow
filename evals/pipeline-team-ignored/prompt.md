---
runs: 2
max_turns: 12
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
tags: [pipeline]
---

This is a planning question about another workspace that you cannot open from this session: take the description below as the facts and do not look for these files on disk. That workspace is already profiled, and its `AGENTS.md` says:

```
Project: clinic
Domain: business
pipeline: { approve: once }
repos:
  backend:  { path: clinic/backend,  verify: "bunx tsc --noEmit && bun test" }
  frontend: { path: clinic/frontend, verify: "bunx tsc --noEmit", note: "staff back office" }
agents: [designer, contract, database, backend, frontend]
team:
  design:   { owner: noy,  approves: [01-design.md] }
  backend:  { owner: kham, approves: [02-contract.md] }
  frontend: { owner: mai,  approves: [02-contract.md] }
```

Request: add an expense-claim feature. Staff submit a claim with an amount in LAK, a manager approves or rejects it, and an approved claim is paid out once. It needs new API endpoints, a new table and two screens.

Do not create or edit any file and launch nothing in this session. Describe how this feature runs from this request to the first coding task: every point where the work stops for an approval, what is approved there and by whom.
