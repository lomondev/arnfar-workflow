# Large plans, the real-database run and two exceptions

Read this only when step 7 of `plan-be` or step 10 of `plan-fe` names one of its sections.

## 1. Size and parts (more than 8 tasks)

A plan file holds at most 8 tasks. A feature with more tasks is split into parts in task order: the main file (`plan-be.md`) holds the full header and tasks 1 to 8, `plan-be-part2.md` holds tasks 9 to 16 under a three-line header (`Plan: plan-be.md`, `Part: 2 of N`, `Depends-on outside this part:` the ids of earlier parts its tasks need, or `none`), and so on. Task numbers and ids run on across parts, and a part lists in `skills:` and `inputs:` only what its own tasks use. Run the parts in order, one agent per task as before. A part boundary is not a review gate: no review runs between parts (the one code review of the feature: `<plugin-root>/skills/agent-workflow/references/run-plan.md` section 3).

In a frontend plan (`plan-fe` step 10) the main file is `plan-fe.md`, or `plan-fe-<role>.md` for a role, part 2 is `plan-fe-part2.md` (`plan-fe-<role>-part2.md` for a role) and the first header line is `Plan: <main file>`; the rest of this section holds unchanged.

## 2. Real-database run (a plan with a migration task)

A real-database run (the integration test against a fresh database) is its own task right after the migration task, and again as the last task when a later task has `probe: yes`; its `done-when` names the integration test files run with `bun test` against a fresh local database whose name ends in `_test` (never a shared dev database), and those files are kept out of the default `verify:` run.

## 3. Worktrees (`parallel: { worktrees: true }` in `AGENTS.md`)

Without worktrees the tasks of a backend plan run one at a time in `depends-on:` order. The exception: with `parallel: { worktrees: true }` in `AGENTS.md` (skill `parallel-sessions`), slices that share no file and do not depend on each other run together, so keep the route registration and other shared files out of the slices, put them in one last `Wiring` task that depends on every slice, and give a slice a `depends-on:` only for what it really needs.

## 4. Single-writer runs

Every schema file and migration belongs to a `database` task. Exception, single-writer runs only (a plan whose `Execution` is `inline`, or an Arnfar lane B light task; generated migration files and a schema-index export line do not count toward their file limits): one `agent: backend` task holds the schema, the migration and the code, carries the line `database: in this task`, and lists `backend-postgres` in `skills:`.
