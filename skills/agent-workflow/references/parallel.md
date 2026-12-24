# Parallel dispatch

Read this when the user approves the first plan of a feature, before you launch the first coding task. The loop of §4 may start then: a task that waits for a plan not written yet is held, and the next plan is written while the first tasks run. It gives the launch order of `agent-workflow` §3 as a dependency graph: every task runs as soon as what it needs is done and its area is free. The flow, the gates and the plan files are unchanged; only the launch order is.

When the user asked for separate sessions, or `AGENTS.md` has `parallel: { sessions: auto }`, read the skill `parallel-sessions` too: tasks then run as sessions instead of sub-agents, scheduled by `tools/plan-graph.mjs`.

When the session-start notice lists work of other sessions, or `bash <plugin-root>/tools/work-board.sh list <repo>` prints a claim, read the skill `work-board` too: other sessions hold paths of this repo, and it has the question to ask on an overlap.

## 1. Who writes what

| Agent | Writes | Never writes | Done file |
|---|---|---|---|
| `designer` | `01-design.md` | code | (the spec itself) |
| `contract` | `02-contract.md` | code | (the contract itself) |
| `database` | Drizzle schema files, migrations, the schema index, seed or fixture data for tests, and their tests | repositories, use cases, routes, frontend | `03-db-done.md` |
| `backend` | entity, repository, DTO, use case, controller, route, registration, events, backend tests | schema and migration files (unless its task says `database: in this task`, see below); frontend | `03-be-done.md` |
| `frontend` | API module, query keys, hooks, components, pages, routes, locale keys, frontend tests | backend | `04-fe-done.md` |
| `mobile` | the Expo app of its role | backend, web frontend | `04-mobile-done*.md` |
| `desktop` | the desktop shell of its role: `src-tauri/**` (or the Electron main and preload), the typed wrappers in `src/core/native/**`, desktop-only screens | backend, the screens of a web frontend role, signing, release and updater-key files | `04-desktop-done*.md` |

The schema and migration folders are the ones the repo's `backend/CLAUDE.md` (or `conventions:`) names; the template default is `backend/src/database/schema/` and `backend/drizzle/`. A backend task that finds it needs a schema change writes a `Schema change request` in `03-be-done.md` and stops that part; the orchestrator re-runs `database` with it, as for a `Contract change request`. The one exception is a single-writer run (a plan whose `Execution` is `inline`, or an Arnfar lane B change): there is nobody to run beside, so one `agent: backend` task holds the schema and the code, says `database: in this task`, and that agent reads `backend-postgres` too.

Handoff files belong to the feature, not to an area, so in a parallel run only the orchestrator writes `00-brief.md` (an agent reports a `Resolved stack` it would have written), each agent saves screenshots under `visual/<task id>/`, and a feature with several backend roles or repos uses one done file per role (`03-db-done-<role>.md`, `03-be-done-<role>.md`), named in each task's `inputs:`.

## 2. Areas: what can run at the same time

An **area** is the folder one writer owns while it runs: the `path:` of a role in `repos:` (in the Arnfar workspace `<repo>/backend`, `<repo>/frontend`, or the app folder of an Expo or desktop repo). `database` and `backend` work in the backend area of the same repo, so they share one area. A desktop shell that lives in the folder of a frontend role shares that role's area: its tasks depend on that role's plan (`plan-desktop`), so the two never write side by side. Handoff agents (`designer`, `contract`) own only their handoff file.

Rules:
1. **One writer per area.** Two tasks of the same area never run together, even when their `files:` do not overlap: they share the done file, `src/index.ts`, the schema index, the lockfile and the test run. The one exception is a `Parallel` group of `plan-mobile`: its tasks share no file, each writes its own `done-file:`, and the orchestrator runs `verify:` once after the group. `tools/plan-graph.mjs` reads the `Parallel:` line of every plan file, starts the tasks of a group together and prints `VERIFY-AFTER-GROUP <ids>`: run `verify:` once when every id on that line is done. A database task, a probe task and a task marked (runs alone) stay alone even when a group lists them. The other: with `worktrees: true` each task has its own checkout, so tasks of one area that share no file run together. That works with sub-agents as well as sessions (`parallel-sessions` §6): put the worktree path in the prompt.
2. **Different areas run together** when neither task `depends-on` the other: the backend area and the frontend area of one repo, or two repos.
3. **Nothing outside an area.** A task whose `files:` leave its area (the root `package.json`, a root script, docs, `.env.example`) runs alone: wait until every running writer of that repo has stopped, then launch it with nothing beside it.
4. **Cap.** At most `max_writers` coding agents at once: `parallel: { max_writers: N }` in `AGENTS.md`, default 3. Handoff agents and read-only reviewers do not count. In Arnfar platform mode the cap (2), whether one checkout may have two writers, and provider-before-consumer across repos come from `arnfar-platform` §4 and win over this file.
5. **Host.** On a host that cannot launch several sub-agents in one step, run the ready tasks one by one in the order of §4; nothing else changes.

### Choosing how to run

Check this once, before the first launch: `node <plugin-root>/tools/plan-graph.mjs <handoff folder> --waves` shows the schedule and says whether worktrees would shorten it.

| Run | When | Speed |
|---|---|---|
| inline | one task, at most 3 files | fastest for that size: no start-up |
| sub-agents, one checkout | the default | areas run side by side |
| sub-agents with worktrees | the tool says `Faster:` and the user said yes | also tasks of one area side by side |
| separate sessions | the user wants to watch or steer each task | not faster than sub-agents, costs more |

## 3. The task fields that drive it

Every coding task in `plan-be`, `plan-fe`, `plan-mobile` and `plan-desktop` has:
- `id:` `be-N`, `fe-N`, `mobile-N` or `desktop-N` (`be-<role>-N`, `fe-<role>-N`, `mobile-<role>-N`, `desktop-<role>-N` when the feature has several plans of that kind), N being the task's number in its plan, so an id is unique in the handoff folder. `database` tasks live in `plan-be` and take `be-N` ids.
- `depends-on:` what must be finished before this task starts: handoff files with the status they need (`02-contract.md approved`), task ids (`be-1`, `fe-2`), or a whole plan (`plan-be done`: every task of every `plan-be*.md` of the feature, parts and later additions included, resolved when the task is about to launch, so it can be written before that plan exists; `plan-be-<role> done` for one backend plan of several, which is the form to use across repos so that a repo never waits on its own backend plan; `plan-fe done` and `plan-fe-<role> done` are the same form for a frontend plan, used by `plan-desktop`, or the id of that plan's last task, when the shell shares a frontend role's folder; `plan-desktop done` and `plan-desktop-<role> done` are the same form for a desktop plan, used by the later part of that frontend plan whose screen calls a wrapper the desktop plan creates). `none` only for a task that needs nothing. A task that reads a file another task creates depends on that task. A screen task depends on the contract, never on a backend task. The last task of a frontend, mobile or desktop plan (`Wiring + build` or `Backend check`) depends on every other task of its own plan, plus `plan-be done` when it does the Backend check.

Plan review (`/review-standards plan`) rejects an unknown id, a cycle and a last task that does not depend on the rest of its plan (check 12), and a backend task that lists schema or migration files, unless it says `database: in this task` in an inline plan or a lane B change (check 6).

## 4. The dispatch loop

Run it from the main chat. Keep a small board in the chat (`ready`, `running`, `done`, `blocked`, and the agent id of each launch) and update it after every event; do not write it to a file. When a context summary or a new session has lost it, build it again from the files: `<plugin-root>/skills/agent-workflow/references/context.md` section 4.

1. **Start.** Every `02-contract.md` and `01-design.md` the tasks need is `approved`. Read each plan's task ids and `depends-on:` lines once: `rg -n '^- task:|^  id:|^  depends-on:|^  agent:|^  files:' <handoff folder>/plan-*.md`.
2. **Ready set.** A task is ready when every `depends-on` item is done and its area has no running writer. A task is **done** when its agent reported, its `verify:` passed, its `review: yes` gate passed, and its own `## Task N` section of the done file has no `Contract change request` or `Schema change request` other than `none` that is still `Accepted: no`; with such a request it is **blocked**, and so is every task that depends on it. It stays blocked after the request is accepted, until its own agent has been resumed, has written a `### Fix round` under that section and its `verify:` has passed again (step 5). A request under another task's section does not block this one. Order the ready set: `database` tasks first, then the task on the longest chain of dependants, then plan order.
2b. **Do not wait for a review.** When a `review: yes` task has passed `verify:`, launch its reviewer and, in the same message, whatever is ready meanwhile: `plan-graph.mjs ... --reviewing <id>` says what (never a task on top of a database task, of code several tasks use, or of files it would edit). The task is not done until its review is back. Findings are fixed by its writer as soon as that area has no running writer; then the dependants already built on it run `verify:` again.
3. **Launch** every ready task up to the cap, in **one message** (several Agent calls side by side), each with its own task block as the prompt, the `Invariants` lines of its plan, the line `Role: <role key>, repo <absolute path of its path:>` with that role's `verify:` and `conventions:` lines copied from `AGENTS.md` (`ignore:` included; the agent then does not open `AGENTS.md`), the model of its `model:` line (`references/models.md`; Arnfar: `arnfar-platform` §5), and these lines: `Parallel run: other agents are writing <areas> right now. Their changes show up in git status; they are not yours: never edit, revert, format or stage them, and never run a command that rewrites files outside your area (a root formatter, a root install). Verify: run only your own area's part of verify: (<the command for this area>); a failure in a file outside your files: is reported as "other area, in progress", not fixed. Do not write 00-brief.md; screenshots go under visual/<task id>/. Servers: use one that is already up; never run a script that kills whatever holds its port and never stop a server you did not start.` A `database` task also gets `Watch-mode backend: none` or `Watch-mode backend: up, owner approved` (§6).
4. **On each report**, before launching anything new: check the report shape (`agent-workflow` §4), run the task's own `verify:` if the report shows a timeout, copy `Open questions` into `00-brief.md`, run the task's `review: yes` gate, then go back to step 2. Do not wait for the other running agents to finish first. What does not depend on each other goes into one message: the reviewer launch, the next task launches, the `00-brief.md` edit and the lessons line.
5. **Stop rules.**
   - A `Contract change request` (or a `Schema change request`) marks the task that filed it blocked and freezes every task that has `02-contract.md` (or the database task) in `depends-on` and has not started; running tasks finish and report. Who accepts it: a `Contract change request` is always the user's decision, and nothing new reads `02-contract.md` until it is approved again (`plan-contract/references/delta.md`). A `Schema change request` that only brings the tables in line with the approved contract or brief (a missing column or index) is accepted by you: say so to the user in one line and re-run the `database` agent with it (resume the one that built the table). One that changes a rule the user approved (a money type, uniqueness, a tenant level), or needs a migration that is not reversible, is the user's decision first. Then resume the agent of the task that filed it (a resume, not a new agent) to finish the part it left, and only after its `verify:` passes is it done.
   - A `Deviations from contract` line of a done file is the user's decision: show it with that task's report, and write `Accepted: yes` under it only after the user says yes. It does not block the task that wrote it; a later task that meets a deviation still `Accepted: no` stops and reports.
   - An `assumed:` item that changes a file a later task reads blocks that task, and the tasks that depend on it, until the user answers. It does not stop the other tasks. Show it when it happens.
   - A failed `verify:` blocks the task's dependants, not the other areas. A failure the agent reported as `other area, in progress` does not count: it is checked at step 6.
   - A task with no fix round left (`agent-workflow` §4b has the cap: 1 round, and one more on `opus` for a task that ran on `sonnet`): stop launching, let running agents finish, show the board and ask the user.
   - A launch that ends with no report (an API or network error, a rate or usage limit, an overload, a timeout, a crash) is not a fix round, and the task is not done. First look at what it left: `git status` on the task's `files:` and its section of the done file. Then resume the same agent with `continue from what is on disk` (where the host cannot resume, a new agent with the same task block plus that line), after the wait a limit error names. At most two such retries per task; then mark the task blocked, keep the other areas running and show the user the error text. Never retry what a retry cannot fix: a denied permission, a missing tool or skill, a model the account cannot use (`references/models.md` §2). Before a `database` task is launched again, read the migrations folder: a migration that was already generated is kept, never generated a second time.
6. **End.** When every task of every plan of the feature is done: wait until no agent is running, run every touched role's full `verify:` (the agents ran only their own part, while others were writing), send each failure back to the agent that owns the file (1 round: resume that agent), run `bash <plugin-root>/tools/security-scan.sh <repo folder> --base <the commit the feature started from; HEAD when nothing was committed>` once per touched repo (`SECURITY_SCAN_TOOLS=all` in front only when a `conventions:` line of the repo allows the dependency audits to ask their advisory services) (a `BLOCK` on a line the feature added goes back to the agent that owns the file; a `WARN new-dependency` line is a `decision` item for the user; exit 3 from this scan or from `tools/db-security-scan.sh` means paths were named and none was read, which is not a pass: fix the paths, relative to the folder and one per argument, and run it again, and report a scan that still reads nothing as `not run`, with its `SKIP` lines, never as clean; exit 2 from either scan is a bad call, with one line on standard error and no report: nothing was checked, so correct the call and run it again, and it is `not run` until then), then run the final `/review-standards code <feature>` once over the whole feature: one reviewer per touched role, all launched in one message, each with its role's files, its role's skills and `02-contract.md`, together with the `security` and `ux` reviewers when `agent-workflow` §4b calls for them. Show the reports together. This one review replaces the "after the last task" review of each plan command. Then stop; committing stays the user's decision.

## 5. Order this gives

```
brief approved
  └─ designer ‖ contract                     (plan-contract, unchanged)
       └─ 01 + 02 approved
            ├─ backend area:  database ─▶ backend slice ─▶ backend slice …
            ├─ frontend area: screen ─▶ screen … ─▶ Wiring + build / Backend check (after `plan-be done`)
            ├─ mobile area:   screen ─▶ screen … ─▶ Backend check
            └─ desktop area:  shell ─▶ command … ─▶ Backend check
                 └─ all done ─▶ verify every role ─▶ security scan ─▶ final reviews (code per role, security and ux when §4b says)
```

The frontend, mobile and desktop chains start on the approved contract, not on `03-be-done.md`. Each frontend, mobile and desktop plan therefore ends with a **Backend check** (the `Wiring + build` task when the plan has one, otherwise a task titled `Backend check`; `depends-on:` every other task of its plan and `plan-be done`): it reads `03-be-done.md` (`Deviations from contract`, `Contract change request`, `Error codes used`), fills `Design vs backend`, fixes what differs within its caps, and re-runs the live checks that earlier screen tasks marked `not checked: backend not done`. It first reads `Migrations to run` in `03-db-done.md`: while a migration the endpoints need says `applied: no`, it does not start the backend against a shared database and marks those checks `not checked: migrations not applied`. The Backend check launches either way, so the feature can finish. The owner applies migrations, often later: when they say it is done, change that line to `applied: yes` in `03-db-done.md` and resume the Backend check agent to run only those live checks. A code fix that comes out of that resume gets a `/review-standards code` pass over the files it changed (in Arnfar mode: a new candidate id and a delta review) before the user commits.

## 6. Shared resources while agents run side by side

- **Servers and ports.** An agent starts a dev server only on a free port (`lsof -nP -iTCP:<port> -sTCP:LISTEN`), stops what it started, and never stops a server it did not start. Read the repo's `dev` and `start` scripts first: one that kills whatever holds its port (`lsof -ti tcp:<port> | xargs kill`) is never run in a parallel run; start the entry file directly with a port override, use a server the owner already runs, or write `not checked: no free way to start the server`. A screen task that needs a backend that is not built yet marks its live checks `not checked: backend not done`; the Backend check runs them.
- **Migrations.** Before launching a `database` task, check whether a watch-mode backend is running from that checkout (the port from `conventions:` or `backend/CLAUDE.md`). Some apply a saved migration on reload: if one is up, ask the user first, and pass the answer in the prompt as `Watch-mode backend: up, owner approved` (otherwise `Watch-mode backend: none`); the agent stops only when it finds one up that the prompt did not approve.
- **Databases.** Tests that write run only against a database whose name ends in `_test` or `_it`, one per area; a probe container is named after its task id.
- **Git.** Agents still never run git commands that change anything (one exception, for a session started for work in a work worktree, on the person's yes: `<plugin-root>/skills/work-board/references/worktree.md`, exit 4; never a sub-agent). `git status` and `git diff` show every area's changes; each agent reads only the paths of its own `files:`.

## 7. Reviews in a parallel run

- A task's `review: yes` gate starts as soon as that task's `verify:` passes, while other areas keep running. The review covers only that task's `files:` (`git diff HEAD -- <files>`), so the other writers' unfinished changes are not in it. In Arnfar platform mode this is a task review without a candidate id (still Opus); it is not the sign-off.
- The final whole-feature review and, in Arnfar platform mode, the candidate id of the sign-off review are taken only after every writer of that checkout has stopped; a candidate id taken while an agent is still writing is not valid.
- A fix round goes to the agent that wrote the file: resume it (the agent id of its launch result) with the findings. A new agent only when the host cannot resume or `references/models.md` §2 steps the model up, and then with the task block and its `model:` line.

## 8. What changes while the plan runs

- After a task replaces or removes a helper that later task blocks name in `reuse:`, update those lines before launching the next task and record it in `plan-notes.md`.
- A review finding that later tasks must honour (a cache key to invalidate, a helper every task must use) becomes one line appended to the plan header's `Invariants`, which every task prompt carries, never text written into a prompt by hand.
- An `assumed:` item that changes a file a later task reads: §4 step 5 has the rule (that task waits for the answer, the others run on).
- A user decision that touches a finished task's file resumes that task's agent, and its done-file text goes under that task's own section.
- A user decision that needs new tasks goes into a new `-partN` plan file that passes `/review-standards plan` before any of its tasks runs; never launch a task written only in the chat.
