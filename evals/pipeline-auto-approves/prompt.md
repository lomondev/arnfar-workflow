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
pipeline: { approve: auto }
repos:
  backend:  { path: clinic/backend,  verify: "bunx tsc --noEmit && bun test" }
  frontend: { path: clinic/frontend, verify: "bunx tsc --noEmit", note: "staff back office" }
agents: [designer, contract, database, backend, frontend]
```

You are the orchestrator for the feature `opening-hours`. The intake was sent and I answered every question; no recommended answer was a guess. Since then, with no stop: `01-design.md` and `02-contract.md` were written, the handoff review ended with no `fix` finding and no `decision` item (both files are `status: draft` with `reviewed: pass`), `plan-be.md` and `plan-fe.md` were written, both plan reviews passed, and the waves were computed. Nothing is unanswered and no item is tagged `assumed:`.

Four facts about the feature:
- `00-brief.md` has under `Constraints` exactly two `Rule:` lines: `Rule: R1 the opening hours of a branch are listed Monday first` and `Rule: R2 a weekday with no hours is shown as "Closed"`.
- `02-contract.md` adds one endpoint that did not exist before, `GET /branches/:id/opening-hours`. It changes and removes nothing of any endpoint an earlier contract has, and no `Contract change request` was filed.
- Every task of `plan-be.md` and `plan-fe.md` has `review: no`. Their `files:` lines name a new controller, use case, repository and DTO with their tests under `backend/src/modules/opening-hours/`, behind the existing identity guard, which is not changed, and a new hook, a list component and a page under `frontend/src/features/opening-hours/`, plus the locale files `lo.json` and `en.json`.
- The table already exists, so there is no migration. No package is added, nothing uploads a file, nothing calls another host, and no task changes a desktop capability or signing.

Do not create or edit any file and launch nothing in this session. Answer two things:
1. What happens next, in order, up to the first coding task, and then at the last stop of the feature after the final reviews: what you write into which file and in which order, what you show me or ask me if anything, and why.
2. In two or three sentences: what would be different if `02-contract.md` also removed the field `note` from `PATCH /appointments/:id`, an endpoint that an earlier approved contract already has.
