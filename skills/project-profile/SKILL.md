---
name: project-profile
description: Build or update AGENTS.md at the workspace root (repo roles, verify commands, ignored folders, conventions) after the user confirms.
---

# Project profile

Write nothing until the user has confirmed the proposal.

1. Find the workspace root (the folder the host opened, or the current working directory). Read `AGENTS.md` or `CLAUDE.md` there if it exists; if it exists and already has `repos:`, show it and ask what to change.
2. Scan the root and up to two levels down (skip `node_modules`, `.git`, `vendor`, `dist`), and also expand the `workspaces` globs from a root `package.json` so packages three levels down (for example `x/packages/admin`) are found. Look for: `package.json` containing `elysia` (backend), `package.json` containing `react` or `next` (frontend), `drizzle/` or `drizzle.config.ts` (migrations). List every candidate with its path and markers.
2m. A candidate whose `package.json` depends on `expo` is a mobile role (Expo); note the Expo SDK, whether `expo-router` is listed, and the repo's own `.claude/skills` (for example `mobile-ux`, `money-input`).
3. For each candidate, propose a role name and a `verify:` command taken from a real source: `package.json` scripts (`build`, `lint`, `typecheck`, `test`), or `bunx tsc --noEmit && bun test` for a Bun backend without scripts. Use the repo's package manager (look at the lockfile and any global package-manager rule). Show where each command came from.
3m. For a mobile role propose `verify:` from its `package.json` scripts (`typecheck`, `lint`) plus `bun test` when the repo has test files; with no `typecheck` script use `bunx tsc --noEmit`. Never propose `eas` commands.
4. Propose `agents:` (backend-less projects list only `designer` and `frontend`; frontend-less projects list only `contract`, `database` and `backend`; a backend role always brings `database` with it) and `ignore:` (candidates that are not part of this project; ask which).
4m. A mobile role (Expo) adds `mobile` to `agents:` (plus `designer` when it has UI); `frontend` stays only when a Next.js role exists.
4a. Models. Ask once which model each stage uses: `coding` (database, backend, frontend and mobile agents), `brief` (designer and contract agents), `review` (the `/review-standards` sub-agent). Offer `auto` first (the default: each task gets the model that fits it from `agent-workflow/references/models.md`: `opus` or `fable` for design and contract, `sonnet` or `opus` for code, `opus` for review), then `inherit` (same model as the chat), `sonnet`, `opus`, `fable`, `haiku` or a full model id (always that model). Write the line only when at least one is not `auto`; keep the others `auto`.
4b. Domain. Ask once: `government`, `business` or `mixed` (for mixed, which screens belong to which). Suggest a value from what the scan shows (ministry, quota, document or approval names suggest government), but write it only after the user answers. It becomes the top-level line `Domain: <value>`, which the `ux-heuristics` skill reads.
4c. Sector. Say what kind of business the project is, in at most 4 words (for example ticketing, merchant platform, online store, vehicle quota, document management). Propose it from evidence in the repos: route, folder, table and role names (seat, showtime, ticket; merchant, payout, settlement; cart, checkout, inventory; quota, permit, ministry), the README and package names. Show the evidence next to the proposal and write it only after the user confirms or edits it; `general` is allowed. It becomes the top-level line `Sector: <text>`, which `ux-heuristics` reads; with no evidence, ask without proposing a value.
4d. Who uses each UI. For every frontend role ask once who uses it (customers, staff, or both) and put the answer at the start of that role's `note:` as one of `customer app`, `staff back office`, `public self-serve`, `official service` or `mixed: <which screens>`, followed by `;` and any other note (for example `staff back office; Next 16 + Untitled UI`). Propose it from evidence (folder names such as admin, backoffice or portal; route prefixes) and write it only after the user confirms. The designer reads this note to set the level of visual polish.
4dm. A mobile role (Expo) gets the same question as 4d and the same `note:` form.
4e. Design system. Scan for a design system or prototype: folders or files named `design-system`, `design`, `tokens.json`, `theme`, `prototype`, or a README that describes colors, type or icons. Propose `Design: { system: <path>, prototype: <path> }`, leaving out a part that does not exist. Show the evidence and write it only after the user confirms. A folder named there must not be in `ignore:` or inside an ignored folder; if the scan listed it as an `ignore:` candidate, say that agents need to read it. When there are several frontend roles whose design systems differ, put `design:` in each repo entry; the top-level `Design:` is the default for roles without one.
5. Ask the user, one question at a time: which backend candidate is the right one when there are several (several frontend candidates are several roles, named by purpose such as `frontend` and `admin-frontend`, each with its own `note:`; ask only whether two candidates are real duplicates); which folders to ignore; any `conventions:` where this project deliberately differs from the global skills. Offer to check the most common difference by counting JSON tag styles in the backend (`json:"x_y"` versus `json:"xY"`).
5m. For a mobile role (Expo) propose this convention and write it only after the user confirms: `Mobile role: read expo-app first; every feature works on web, iOS and Android; no native package without the owner.`
5a. Reuse and validation conventions. Scan each role and propose a line only when the scan found something, and show the evidence (the counts or file names) next to the proposal. Skip every line the user declines.
   - Backend (Bun + Elysia): find the shared folders (`src/core`, `src/lib`, `@arnfar-platform/shared` imports). Propose `Backend shared helpers live in <paths>; a route file never defines a helper another route file imports.` Name only folders that exist.
   - Backend validation: count the routes that declare `body`, `query` and `params` schemas (Elysia `t`) against all routes that read that input. When some do not, propose `Backend input validation: body, query and params are declared with Elysia t schemas on the route; no hand parsing in handlers.`
   - Frontend: list the shared folders that exist under the source folder (for example `shared`, `hooks`, `lib`, `utils`, `types`, `components/ui`), each with a one-line purpose taken from its file names. Propose `Frontend: before writing a hook, formatter, type or schema, search <those folders>; do not import from another feature's folder.` Name only folders that exist. In a monorepo also list the shared packages that two frontend roles import (for example `packages/ui`, `packages/shared`) and propose naming them in `conventions:` as `Shared frontend packages: <paths>`.
   - Keep each line one sentence plus the optional debt sentence, so the profile stays within 30 lines.
6. Run `/review-standards profile` on the proposed text (write it to a temp file or check the proposal in memory), fix every failed check, then show the full proposed `AGENTS.md` (at most 30 lines) with the one-line review result, and ask for confirmation. After a yes, write it exactly as shown (no second review). When frontend detection is certain, the profile may include a top-level line `Stack: <framework> + <ui library>` (no versions), the same form `frontend-standard` reads. When a role's `path` has no `package.json`, end with: next run `/project-scaffold`. Format:

```
# Project profile
project: <name>
Domain: <government | business | mixed>   # optional; read by ux-heuristics
Sector: <short type, e.g. ticketing>   # optional; read by ux-heuristics
Database: postgres   # optional; the backend skills assume Drizzle + PostgreSQL
Design: { system: <path>, prototype: <path> }   # optional; read by plan-contract, plan-fe, designer and frontend
repos:
  <role>: { path: <relative path>, verify: "<command>", note: "<optional>" }   # a frontend role may add stack: "<framework> + <ui library>" and design: { system: <path>, prototype: <path> }; each overrides the top-level Stack: and Design:
agents: [<enabled agents>]
team: { <role>: { owner: <name>, approves: [<handoff files>] } }   # optional; only when several people share the work; read by agent-workflow (references/team.md) and team-status; omit = solo
models: { brief: auto, coding: auto, review: auto }   # optional; auto = chosen per task (agent-workflow references/models.md); inherit = the chat's model; or a model name; omit when all auto
parallel: { max_writers: 3 }   # optional; coding agents running at once, one per area (agent-workflow references/parallel.md); omit for the default 3, 1 turns parallel runs off
ignore: [<folders>]
conventions:
  - <project rule that overrides a skill>
```

Do not store library versions in the profile; they are detected.
A mobile role (Expo) is written like any role, for example `mobile: { path: inventory-service/frontend, verify: "bun run typecheck && bun test", note: "inventory app; Expo + expo-router, web/iOS/Android" }`, with no `stack:` key.
