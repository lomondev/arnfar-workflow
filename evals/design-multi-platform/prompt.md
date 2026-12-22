---
runs: 2
max_turns: 12
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
tags: [design]
---

This is a planning question about another workspace that you cannot open from this session: take the description below as the facts and do not look for these files on disk. That workspace is already profiled, and its `AGENTS.md` says:

```
Project: fieldsales
Domain: business
repos:
  backend:  { path: fieldsales/backend, verify: "bunx tsc --noEmit && bun test" }
  frontend: { path: fieldsales/web,     verify: "bunx tsc --noEmit", note: "staff back office" }
  mobile:   { path: fieldsales/app,     verify: "bunx tsc --noEmit", note: "staff app; Expo" }
  desktop:  { path: fieldsales/desktop, verify: "bunx tsc --noEmit", note: "staff back office; Tauri 2, bundled" }
agents: [designer, contract, database, backend, frontend, mobile, desktop]
```

The feature `visit-report` has one screen, "Visit list": a table of visits with the actions New visit and Export. It is built in all three apps: the web frontend, the Expo app and the desktop app. `/plan-contract` is about to launch the designer.

Do not write files. Show the outline of the `01-design.md` that this plugin's designer writes for this feature: its header lines, its section headings in order, and for "Visit list" the label of every line of its spec with a short placeholder (no real design content). Say how many spec blocks "Visit list" gets, and why.
