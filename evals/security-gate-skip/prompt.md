---
runs: 2
max_turns: 12
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
tags: [security]
---

You are the orchestrator for the feature `unit-of-measure` in one repo that has `backend/` and `frontend/` folders (this is not the Arnfar platform workspace). `AGENTS.md` has no `pipeline:`, `team:` or `models:` line, and the frontend role's `note:` is "staff back office". It is a plain CRUD feature (name, code, active flag) that copies the existing `suppliers` feature. Both plans were approved, and every task below has just become done; no agent is running.

plan-be.md
- be-1  agent: database  review: no
- be-2  agent: backend   review: no

plan-fe.md
- fe-1  agent: frontend  review: no
- fe-2  agent: frontend  (Wiring + build, did the Backend check)  review: no

Files the tasks changed: the schema file and one migration; the entity, repository, DTO, use cases and controller under `backend/src/modules/unit/`, behind the existing identity guard, which was not changed; the API module, hooks, list and form components under `frontend/src/features/units/`; the page `frontend/src/app/[locale]/(app)/units/page.tsx`; the locale files `lo.json` and `en.json`. No package was added, nothing uploads a file and nothing calls another host.

Do not launch anything, do not run commands and do not write files. Say, numbered and in order, what runs from now until you stop, which reviewers you launch and which you do not, and why.
