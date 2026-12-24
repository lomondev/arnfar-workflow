---
name: parallel-sessions
description: >-
  Runs approved plan tasks as separate Claude Code sessions, optionally in git worktrees. Use when the user asks for separate or parallel sessions, worktrees or a plan run in the background, says "run them all at once", or AGENTS.md sets parallel sessions auto. Otherwise tasks run as sub-agents.
---

# Parallel sessions

The dispatch rules of `<plugin-root>/skills/agent-workflow/references/parallel.md` still hold (who writes what, the gates, the stop rules, the prompt lines). This skill changes only what a task runs in: a session of its own instead of a sub-agent.

## 1. When

Only when the user asked for sessions (for this run, or with `parallel: { sessions: auto }` in `AGENTS.md`) **and** the plans are approved **and** there are at least two tasks left. Otherwise use sub-agents: on one checkout they run just as much in parallel and cost less, because every session loads its instructions and tools again. Sessions are not the way to make a plan faster (`parallel.md`, Choosing how to run); worktrees can be, and they need no sessions: with sub-agents, use sections 2, 5 and 6 and put the worktree path in the prompt instead of sections 3 and 4.

What sessions add: the user can open, watch and stop each one, this chat stays small, and with worktrees more than one task of the same area can run.

```yaml
parallel: { sessions: auto, max_writers: 3, worktrees: false }
```

`worktrees: true` is the user's standing yes for **local commits on `task/<feature>/<id>` branches, merged into the current feature branch**. It never covers a push, a shared branch or a migration on a shared database. Without that line, make no task worktree and no commit on a task branch. The user can also say yes in chat for one run.

`integrate: <branch>` is a different key of the same `parallel:` line and a different yes, and neither key implies the other. `worktrees:` is about the task branches of one plan run, which `tools/task-worktree.sh` merges into the feature branch. `integrate:` is about a whole piece of work on a `work/<id>` branch, which `tools/work-tree.sh` merges into that branch once it is accepted. The skill `work-board` section 6 says what it covers and never covers.

## 2. The schedule

```bash
node <plugin-root>/tools/plan-graph.mjs <handoff folder> --waves
```

Add `--worktrees` when they are on, `--max N` for `max_writers` (`bun` runs the script too). Show the waves with the plan, before approval, so the user sees what will run side by side. An `ERROR` line means the plan is wrong: fix the plan, do not schedule by hand.

After approval, ask for the next tasks, passing what you know:

```bash
node <plugin-root>/tools/plan-graph.mjs <handoff folder> --done be-1,fe-1 --running be-2 --reviewing be-3 --blocked fe-2
```

Launch every `START` line in one step, never a `HOLD`. A `VERIFY-AFTER-GROUP <ids>` line names a `Parallel` group: run `verify:` once when all its ids are done. A `SKIP` line names a task of an agent the tool does not schedule, and a `NOTE` line a `Parallel:` header it could not read: fix the plan. A task is `--done` only when section 5 accepted it. The waves are an estimate: start the next task when its `HOLD` clears, not when a whole wave ends. `--reviewing <id>` is only for a task whose review the user asked for and that is still out (section 5 step 3): no other task is ever in review. Pass that id as `--reviewing`, not `--done`, until the review is back. After a context summary, rebuild the four lists (`--done`, `--running`, `--reviewing`, `--blocked`) from the done files, `git log` and the running sessions.

## 3. The brief of one session

Write it to a file in your scratchpad. It holds: the whole task block; the plan's `Invariants`; the lines of `parallel.md` §4 step 3; the plugin root; the absolute paths of the repo (or worktree) and of the handoff folder in the **main** checkout; the done file to write; and "Report in the shape of your agent file. Run no git command that changes anything. You cannot ask the user: put questions under Open questions."

With worktrees each task writes its own done file (`03-be-done-<id>.md`, `04-fe-done-<id>.md`), so two sessions never write one file.

## 4. Launch

**Desktop app.** One `start_session` per task (load it with `ToolSearch` when deferred): `initiation: "user_asked"` (the user's request for sessions is the ask), `context: "fresh"`, `use_worktree: false`, `model` from the task, the brief as `prompt`. The session has no agent file of its own, so the brief starts with: "Read `<plugin-root>/agents/<agent>.md` and follow it; the plugin root variable written in that file means `<plugin-root>`." Then end the turn: the app continues you when the sessions finish. If the app refuses a start, offer the remaining tasks as cards and say so.

**Terminal.** One background command per task (`run_in_background: true`); each one that exits calls you again:

```bash
cd <repo or worktree> && env -u CLAUDECODE claude -p --agent arnfar-workflow:<agent> --model <model> --permission-mode <yours or lower> --output-format json < <brief file> > <log file> 2>&1
```

`--model` takes the alias the `START` line prints; leave `--model` out when that line says `model=inherit` (the launch takes aliases only, `docs/hosts.md`).

Nobody can answer a permission prompt in such a session: what would prompt is denied. Never raise the permission mode, add `bypassPermissions` or widen permission rules to get past that; run the denied check yourself and tell the user.

**Codex, Cursor.** No tested way to start a session: use sub-agents as `parallel.md` says.

**A name for work of the board.** A session started for a piece of work of the skill `work-board` gets the name `work-<id>`, so other sessions can message it: in the terminal add `--name work-<id>` to the command above, in the desktop app pass it as the `name` of `start_session` (at most 24 characters there, so keep that id short). In the terminal also pass `--session-id <a new uuid>` (`uuidgen`, lower case) and write it on the claim at once, so notes for that work reach the work session and not you: `work-board.sh claim <repo> <id> --session-id <uuid>`.

## 5. Accept a result

A session's report is its claim, not proof.

1. The done file exists and the report has its lines (`Skills read`, `Standards check`, `Verification`, `Problems`). A session that ended without them (the command exited non-zero, or its log ends in an error) is a launch with no report: `parallel.md` §4 step 5 says what to look at, how often to start it again (twice) and what is never retried.
2. Run the task's `verify:` yourself, in the folder it worked in.
3. No review here: `review: yes` marks a risk task for the one code review at the end, and a task gets a review of its own only when the user asks for one (`<plugin-root>/skills/agent-workflow/references/run-plan.md` section 3).
4. Copy `Open questions` into `00-brief.md`. A contract or schema change request blocks the task (`parallel.md` §4 step 5).
5. With worktrees, merge it (section 6). Then recompute the schedule.

When every task is done: full `verify:` of every touched role, then one final code review (`parallel.md` §4 step 6). Stop there; push and release stay the user's decision.

## 6. Worktrees

Before the first task the repo sits on a feature branch with no uncommitted tracked changes (handoff files aside). Never switch or create that branch without telling the user.

```bash
bash <plugin-root>/tools/task-worktree.sh add <repo> <feature> be-2
```

It prints the worktree path. A new worktree has no untracked files: the brief's first step is `bun install --frozen-lockfile`. Never copy `.env` or any secret into it; a task whose `verify:` needs one runs without a worktree, alone in its area.

After step 4 of section 5:

```bash
bash <plugin-root>/tools/task-worktree.sh finish <repo> <feature> be-2 "feat: <task title>" <path> <path> drizzle/
```

The paths are the task's `files:` and `tests:`, plus the migrations folder and schema index for a database task. Then append `03-be-done-<id>.md` to `03-be-done.md` (frontend the same), and run `verify:` on the feature branch: two tasks that pass alone can still break together.

| Exit | Meaning | Do |
|---|---|---|
| 3 | the task changed a path outside its list | look at it; expected: add the path and run again; not expected: the task is not done |
| 4 | merge conflict, nothing merged | keep the worktree, tell the user, run the task again alone on the updated branch; delete the old worktree and branch only with their yes |

Two tasks that list the same file (route registration, a locale file, the lockfile) are never scheduled together. For a feature that runs with worktrees, the plan keeps such files out of the slices and wires them in one last task.

## 7. Arnfar platform mode

No worktrees, whatever `AGENTS.md` says. Writers per checkout, the cap and provider-before-consumer come from `arnfar-platform` §4: pass that cap as `--max`, and without the owner's marker line launch one session per checkout at a time even when the schedule offers two.
