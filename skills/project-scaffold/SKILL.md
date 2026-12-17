---
name: project-scaffold
description: Start a new Arnfar app repo from arnfar-dev-template (Bun + Elysia + Drizzle backend, Next.js frontend, CIAM login, Organization menus, Vault config) instead of writing a scaffold by hand. Asks the app-level questions (repo name, service code, ports, database name, menus), writes a checklist the owner approves, then runs the template's own setup. Use when the user says "new app", "new service", "scaffold", "start the backend/frontend from scratch", or a role's repo has no package.json. Never for a repo that already has code, and never to rewrite an existing app's plumbing.
---

# Project scaffold (Arnfar)

A new Arnfar app is never written from nothing: it is a copy of `arnfar-dev-template`, kept in sync later through the template's `pullTemplate.sh` and `mergeTemplate.sh`. This stage prepares that copy and stops before anything leaves the machine. Feature plans (`/plan-be`, `/plan-fe`) never contain scaffold tasks.

Read the skill `arnfar-platform` first when it applies: its rules (ask before commit, push, remote creation and any shared-database write; ports are shared) bind every step below.

## 1. When it applies

| Situation | Action |
|---|---|
| The target folder does not exist or is empty | this skill |
| The folder has a `package.json`, `backend/` or `frontend/` | stop: the repo has code; feature plans fill gaps through `reuse:` |
| The new thing is a platform *module* (internal backend that apps call with an API key) | this skill, but say that modules follow `ciam-authentication` as the style reference and the template's app shell may be removed later by a feature plan |
| An Expo or Rust project | stop: not covered; the template is Bun + Next.js only (an Expo app starts from `inventory-service/frontend` by the owner) |

## 2. Ask once

One message, numbered, each with a recommended answer worded so that "ok Q1–Q6" accepts it (`-> <answer> (from the workspace map | from the template | guess)`).

- Q1 Repo folder and GitHub name -> kebab-case, `<thing>-arnfar` for an app (guess from the request).
- Q2 Ports -> the next free pair after the highest in the workspace `CLAUDE.md` map (backend 40x0, frontend 32x0), checked with `lsof -nP -iTCP:<port> -sTCP:LISTEN`; never the template default 4020 / 3220, which several repos already use.
- Q3 Service code for CIAM and Organization (`SERVICE_CODE`, `SERVICE_ID`) -> the repo name without `-arnfar`, upper snake case (guess); the owner registers it in CIAM.
- Q4 Database name -> `<repo name in snake case>_db` (guess). A new database on the shared dev server is a shared-database write: the owner creates it, or says you may.
- Q5 Menus -> the template's `info.json` shape with the app's first menu and its permissions (`create`, `read`, `update`, `delete`, `export`, `import`) and roles (guess: one menu, `admin` and `user`).
- Q6 Languages -> lo, en (the template's next-intl messages).

## 3. Write the checklist

Write `<workspace>/plans/<YYYY-MM-DD>-<repo>-scaffold.md` (outside Arnfar mode: `docs/handoffs/project-scaffold/plan-scaffold.md` next to `AGENTS.md`) with the answers and these steps, each with the exact command and who runs it:

1. **Copy** (you): `git clone https://github.com/arnfar-platform/arnfar-dev-template.git <workspace>/<repo>`, then `git -C <workspace>/<repo> remote rename origin template`. The template remote must stay named `template`: `pullTemplate.sh` pulls from it.
2. **Rename** (you): the project name in the root, `backend/` and `frontend/` `package.json` files and the README title; the ports of Q2 in the dev scripts and both `.env.example` files; `SERVICE_CODE`, `SERVICE_ID` and the database name of Q3 and Q4 in the `.env.example` files only. Never write a real secret: values come from Vault, and `.env.development` is filled by the owner.
3. **Menus** (you): `info.json` from Q5.
4. **Install and check** (you): `bun run setup`, then `bun run typecheck` and `cd backend && bun test`. Report the results with the candidate id; a failure that the template itself has on `main` is recorded as baseline, not fixed here.
5. **Database** (owner, or you on the owner's word): create the database of Q4, then `bun run db:migrate`. Never `db:push` against a shared database.
6. **Remote** (owner): create `github.com/arnfar-platform/<repo>` (private), add it as `origin`, push `main`, create `dev` from it.
7. **Platform docs** (owner or the platform master): a row in the workspace `CLAUDE.md` map, a `.claude/launch.json` entry named exactly as the repo folder, `docs/platform/services/<repo>.md`, its edges in `contracts.md`, an entry in `scripts-local/sdlc-teams/repos.py` (then the generator and validator), a row in `teams.md`.
8. **Registration** (owner): the service in CIAM (code of Q3, API key), its menus in Organization, its plan in Subscription when it is sold.

## 4. Approve, run, stop

1. Show the checklist path and stop. Write nothing into the new folder in that turn.
2. After the owner approves in a later message: run steps 1 to 4 only, then report what each produced. Steps 5 to 8 are the owner's (or need the owner's word for each). Commit nothing.
3. Tell the owner the next step is the first feature: `/plan-contract`, or `/plan-be` and `/plan-fe` for a single-scope change, in the new repo.
