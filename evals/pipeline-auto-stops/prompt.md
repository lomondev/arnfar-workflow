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

You are the orchestrator for the feature `appointment-cancel`. The intake was sent and I answered every question; no recommended answer was a guess. Since then, with no stop: `01-design.md` and `02-contract.md` were written, the handoff review ended with no `fix` finding and no `decision` item (both files are `status: draft` with `reviewed: pass`), `plan-be.md` and `plan-fe.md` were written, both plan reviews passed, and the waves were computed. Nothing is unanswered and no item is tagged `assumed:`. No task has a migration that cannot be undone, a native package, a new dependency, or a change to a desktop capability or to signing.

Three facts about the feature:
- `00-brief.md` has under `Constraints` the line `Rule: R2 only a manager of the branch that owns the appointment may cancel it after check-in; anyone else gets 403`. I stated that rule myself in the intake.
- `02-contract.md` changes an endpoint that the backend already serves under the approved contract of an earlier feature: `PATCH /appointments/:id` no longer returns the field `note`, and for an appointment that is already cancelled it now answers 409 where it answered 200.
- `plan-be.md` has the task `be-2  agent: backend  review: yes (permission: only a manager of the owning branch may cancel after check-in)`. Every other task has `review: no`.

Do not create or edit any file and launch nothing in this session. Say what happens next, in order, up to the first coding task: what you write into which file, what you show me if anything, and why.
