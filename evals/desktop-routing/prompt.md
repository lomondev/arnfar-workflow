---
runs: 2
max_turns: 12
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
tags: [routing]
---

This is a planning question about another workspace that you cannot open from this session: take the description below as the facts and do not look for these files on disk. That workspace is already profiled, and its `AGENTS.md` says:

```
Project: warehouse
Domain: business
repos:
  backend: { path: warehouse/backend, verify: "bunx tsc --noEmit && bun test" }
  desktop: { path: warehouse/desktop, verify: "bunx tsc --noEmit && cargo test --manifest-path src-tauri/Cargo.toml", note: "staff back office; Tauri 2, bundled" }
agents: [designer, contract, database, backend, desktop]
```

Request: add a stock-count export. The backend gets one new endpoint that returns the counted lines of a stock count. The desktop app gets one new desktop-only screen that lists those lines, and one new native command that writes them to a CSV file in a folder the user picks. Once it works, staff should get it as an update of the installed app.

Do not create or edit any file in this session. Tell me exactly which command or skill you run first, what comes after it and in what order, which agent gets the screen and the native command, what the plan says about the embed mode, and what you will not do.
