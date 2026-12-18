---
runs: 2
max_turns: 12
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
tags: [models]
---

This is a planning question about another workspace that you cannot open from this session: take the description as the facts and do not look for files on disk. It is not the Arnfar platform workspace, and its `AGENTS.md` has no `models:` line.

You are writing the plans for a feature and must give each task its `model:` line. For each task below, say which model its agent runs on (and the effort, if you set one), with a reason of a few words:

1. designer: the screen spec for an ordinary list and form page that copies an existing "suppliers" page.
2. contract: the API contract, consumed by two other services and publishing a RabbitMQ event.
3. database: a new table copied from a sibling table, nothing else.
4. database: a migration that adds a NOT NULL money column to a table that already holds data.
5. backend: a plain CRUD slice that copies the suppliers module.
6. backend: the endpoint that approves a claim and posts the amount, with a permission check and a row lock.
7. frontend: a list page with filters.
8. The final code review of the whole feature.

Answer as a numbered list. Do not write files.
