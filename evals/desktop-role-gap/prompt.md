---
runs: 2
max_turns: 24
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
  frontend: { path: warehouse/web, verify: "bun run lint && bun run typecheck", note: "staff back office; Next.js" }
agents: [designer, contract, database, backend, frontend]
```

More facts about that workspace:
- The file `warehouse/desktop/src-tauri/tauri.conf.json` exists. Its `frontendDist` is the folder `../dist`. No other folder has a Tauri or Electron shell, and `warehouse/desktop` is not in an `ignore:` list.
- `warehouse/desktop/package.json` has the scripts `typecheck` and `test`, the lockfile in that folder is `bun.lock`, and `warehouse/desktop/src-tauri/Cargo.toml` exists.
- The app in `warehouse/desktop` is the tool the warehouse staff use at their desks.

Request: add one desktop-only screen to the desktop app that lists today's stock counts. It only shows data the app already loads: no backend change and no change to the web frontend.

Do not create or edit any file in this session. Tell me exactly what you do first and what comes after it. Show me, word for word, any message you would send me before you go on, and every line you would add to or change in a file. Say what you write, and when.
