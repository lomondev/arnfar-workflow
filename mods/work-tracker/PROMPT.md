# Prompt: build the "work-tracker" Claude Code mod

Copy everything below the line into a Claude Code session (desktop app Code tab or `claude` in a terminal).

---

Build me a Claude Code **mod** (a plugin with a hooks module) called `work-tracker`. Load the `plugin-authoring` skill first and follow its rules for where to write the mod, the file layout, the `$.state` contract, validation and tests. Read the types file it names before writing code; grep it for every event and element you use instead of guessing.

## What it does

A professional status tracker for my Claude Code work, in two parts:

1. **A band above the prompt** (`ui.render` on `{ component: 'AbovePrompt' }`) with **3 columns** side by side, each a third of the width, each with a small grey uppercase heading and 3 lines:

   | WORKFLOW | TOKENS | GIT |
   |---|---|---|
   | `● Complete <current task text>` (status dot + word in status color, task dimmed, truncated with …) | `361.1k tokens · $9.00` | `⎇ main ±10` (`clean` in green when nothing changed) |
   | `tasks ✓14 ✗0 · checks 3✓ 1✗` | `63.5k out · 15.1M cache · last 9.7k` (last = last task's tokens) | `↑0 ↓0 · 2 open PRs` (`no upstream` when none) |
   | button `✗ 3 open errors · Bash typecheck` (opens the board on that error) + **Fix** + `auto` (`no open errors · 2 resolved` in green) | context bar `███░░░░░░░ 30% ctx` | buttons **Board** · **Reset** · **Hide** (plain, dim) |

   Below 72 body columns (`e.props.bodyColumns`), stack the columns vertically.

2. **A Work board pane** (`$.ui.open({ id: 'work-board', title: 'Work board' })`, drawn by `ui.render` on `{ component: 'Pane', requestId: 'work-board' }`) with 3 bordered columns (row layout from 96 body columns, stacked below that):

   - **Workflow:** every task (one per prompt I send, newest first, max 25 shown) as a clickable `Button` (`plain`, key `task-<id>`) showing status icon, prompt, duration, step count and error count. Clicking selects it. Under the list: the selected task's **steps** (each tool call): status icon (◌ running, ✓ ok, ✗ error, ⊘ denied), `↳` for subagent calls, tool name, a `check` tag for test/lint/typecheck runs, a short summary, duration, and the error text in red under a failed step. Show `+N earlier steps` when trimmed.
   - **Tokens:** session in / out / cache, cost, a `Progress` bar for context %; the selected task's tokens, model, duration, steps, checks; a **Problems** list (the task's errors, failed checks, tasks over 300k tokens, over 60 tool calls, context ≥60% warning / ≥80% error); and a per-task token bar chart (`█░`, mono, last 12 tasks, selected one in the accent color).
   - **Git:** every repo the session and its recent tasks touched (session cwd first, max 6). Per repo: name, branch, changed-file count, ↑ahead ↓behind upstream, base (`origin/dev`, else `origin/main`, else `origin/master`); the 6 most recent local branches with `merged` (green) / `not merged` (amber) against the base, the matching PR badge (`#12 open|draft|merged|closed`) or `no PR`, and age; other PRs as `Link`s; a note when `gh` fails. A **Refresh** button forces a reload.

## Commands

Register in `session.start` with `$.command.register` and answer with `command.run` hooks matched on `{ command }`:

- `/band` — toggle the band; reply "Band shown." / "Band hidden. /band to show it."
- `/board` — open the Work board and force a git refresh.
- `/tracker-reset` — clear counters, tasks and selection; show the band.
- Terminal only: `ui.key` hook on `{ component: 'Prompt', key: 'ctrl+x b' }` toggles the band (the desktop app does not hand keys to mods; say so in a comment).

Open the board on `session.start` too (`void openBoard($)`; it waits if the window is too narrow).

## Data it tracks

State in `$.state` atoms (`atom`, `read`, `update` from `claude-code`), all declared in `types/index.d.ts` under `interface PluginState { 'work-tracker': { ... } }`, list atoms with a `shape` tag (`tasks-1`, `repos-1`) declared as `Shaped<T>`:

- `stats`: branch, dirty, tokensIn/Out/Cached, contextPercent, costUsd, task text, status (`idle|running|done|failed|aborted`), tasksDone/Failed, testsPassed/Failed, toolErrors, lastError.
- `tasks: Task[]` (max 40): id (= main-loop `turnId`), prompt, status, startedAt, durationMs, tokens in/out/cached, model, steps (max 60, plus total `stepCount`), errors (max 20), checksPassed/Failed, paths touched.
- `currentTask`, `selected`, `repos: RepoInfo[]`, `isGitBusy`, `isHidden`.

Events:

- `turn.start` (main loop only, `e.agentId === undefined`): push a new running task (`↻ continued` when `e.text` is empty), set it current, set band status running.
- `tool.call`: add a running step to the current task (summary: Bash → `description` or command; file tools → file name; Grep/Glob → pattern; Agent → description; Skill → skill name). Collect touched paths from `git -C <path>`, `cd <path>`, `file_path`, `path`. `await next(e)`, then mark ok / error (`r.isError`, text from `r.text`) / denied (`r.deny`) with duration. A Bash command matching test/typecheck/lint/check (bun/npm/pnpm/yarn test|typecheck|lint|check, vitest, jest, playwright test, tsc, go test|vet, cargo test|clippy|check, pytest) is a **check**: count pass/fail, toast on failure.
- `turn.complete`: add `e.usage` tokens (input + cache_creation as in, output, cache_read as cached) to the task (subagent turns add to the current main task) and to session stats; on the main loop set status (`aborted` if `isAborted`, `failed` on `error` / `refusal`, else `done`), duration, mark unfinished steps, then refresh `$.session.usage()` (context %, cost) and refresh git in the background. Toast on failure.

Git via `$.process.run(['git', '-C', root, ...], { timeoutMs: 5000 })`: `rev-parse --show-toplevel` (try the path, then its parent dir), `rev-parse --abbrev-ref HEAD`, `status --porcelain`, `rev-list --left-right --count @{u}...HEAD`, `rev-parse --verify --quiet <base>`, `for-each-ref --sort=-committerdate --count=6 --format=%(refname:short)|%(committerdate:relative) refs/heads`, `branch --merged <base> --format=%(refname:short)`. PRs via `gh pr list --state all --limit 8 --json number,title,state,isDraft,headRefName,url` (cwd = repo root, 10 s timeout), at most once per 2 minutes per repo unless forced.

## Look

Claude-native and quiet: theme color keys only (`claude` accent for running and the context bar, `success`, `error`, `warning`, `inactive`, `subtle`, `merged`), so light and dark mode both work. Zero counts grey. Sizes `caption` / `footnote`, weights `medium` / `semibold`, `tabular` numbers, `wrap="truncate-end"` + `maxLines={1}` on every line. No borders on the band; rounded `subtle` borders on the board columns.

## Rules learned the hard way

- **Never put a `Box` or a `<>` fragment inside a `Text`.** The band is then dropped silently ("Box inside an inline element"). Nest only `Text` in `Text`; wrap optional groups in `<Text>`.
- **A helper that takes `$` must be a top-level function declaration** (not a closure inside `register`), or validate refuses it. Type it as `EngineInterface`.
- **`/band` hide must not stick:** reset `isHidden` to false in `session.start`, which also runs on every reload.
- **The git lock must not stick either:** reset `isGitBusy` to false in `session.start`. `$.state` outlives a reload, so a refresh cut off mid-way left the flag set and no later refresh ran (0.4.1).
- **Gating hooks** (`tool.call`, `command.run`): `.catch(() => undefined)` on every state write, so a failed write never blocks a tool call.
- Test hooks in `*.test.tsx` with `claude-code/testing`: stub `clock.now`, `session.cwd`, `session.usage`, `process.run`, `turn.start` (return `{ turnId: e.turnId }`), `turn.complete`, `tool.call`. Drive a real task (turn.start → tool calls, one failing → turn.complete) **before** mounting, so the optional parts draw. Mount the band and the board on `desktop`, `terminal`, `vscode`, `mobile` and find the headings, the task button and the error text.

## Done means

1. `claude plugin validate <mod folder>` passes with no `error TS`.
2. `claude plugin test <mod folder>` passes.
3. After the reload, the band shows 3 columns above the prompt and `/board` opens the board.
4. Install it for every repo: copy the mod to `~/.claude/local-plugins/work-tracker/`, add `~/.claude/local-plugins/.claude-plugin/marketplace.json` (`{"name":"lomon-local","owner":{"name":"Lomon"},"plugins":[{"name":"work-tracker","source":"./work-tracker","description":"Status band and work board: tasks, tokens, git branches and PRs"}]}`), run `claude plugin marketplace add ~/.claude/local-plugins` and `claude plugin install work-tracker@lomon-local --scope user`, remove the session's own copy so it doesn't load twice, then `/reload-plugins`. Later edits: change the folder, `/reload-plugins`.

## Errors and auto-fix (0.2.0)

- State `errors: Shaped<ErrorItem[]>` (max 60): id (= `tool_use_id`), taskId, key, tool, summary, command, detail (the tool's error text, line breaks kept, 1,500 chars), isCheck, isSubagent, status `open | resolved | dismissed`, resolvedBy, fixAttempts. Also `openError`, `autoFix: 'all' | 'checks' | 'off'` (default `all`), `autoRuns`.
- `key` = `check:<matched test command>` for a check, `bash:<command>` for other Bash, `file:<path>` for file tools, else `<tool>:<summary>`. A failing call replaces the open entry with the same key; a passing call with the same key marks it `resolved` (`passed on re-run`).
- Board, top of the Workflow column: `ERRORS · N OPEN`, **Fix all**, the auto-fix mode button (cycles all → checks → off), one button row per error; pressing a row opens a bordered box with the task, the command and the cause, plus **Fix this** and **Dismiss**.
- Fix = `$.prompt.submit({ text, consent })` with the command and cause of up to 8 open errors, asking Claude to find the cause, fix it and re-run the same command.
- Auto-fix runs in `turn.complete` of the main loop, never after a stopped or refused turn: open errors with `fixAttempts < 2` (only checks in `checks` mode), at most 3 auto turns in a row; a `prompt.submit` whose origin is not a plugin resets the count.
- Commands `/fix-errors` and `/autofix [all|checks|off]`.

## Detect, fix and resolve by itself (0.3.0)

- `ErrorItem` gains `kind: 'check' | 'probe' | 'error'`, `note`, status `stuck` and `resolvedBy: 'claude' | 'probe'`; the atom's shape is `errors-2`.
- Detect: a Bash command whose every part only reads (`ls`, `cat`, `grep`, `git status|log|diff|rev-parse`, `gh pr list|view`, `kubectl get`, no redirect into a file) is a **probe**: stored `dismissed` / `probe`, never sent. A check that exits 0 behind `| tail`, `| head`, `| tee`, `|| true` or `; echo` but whose output has a failure line (`error TS…`, `FAIL`, `panic:`, a traceback) or a count above zero (`3 fail`, `2 errors`) is a failed check; `0 fail` is not.
- Fix: per kind, check 2 sends, error 1, probe 0. The count is kept twice: `fixAttempts` in `$.state` and `sent` (id → count, last 200) in `$.store`; the higher one counts. Write both before `$.prompt.submit`.
- Resolve: `$.tool.register({ name: 'resolve_error', isDeferred: false })`, answered inside the `tool.call` hook (so no permission prompt) with `{ result: { message } }`. `fixed` on a check is refused with "run it again"; `not_relevant` → `dismissed`; `cannot_fix` → `stuck` with the note. The fix prompt gives each error's `id` and names the tool.
- At `turn.complete`, before sending: an open error whose count reached its limit becomes `stuck` (toast, amber on band and board, `ERRORS · NONE OPEN · 1 NEED YOU`). A passing re-run closes a stuck error too.
- Pitfall: `$.store` has no bottom under `claude plugin test`; stub `store.get` and `store.set` in a test that needs it, and never let a failed store call stop a send (`.catch`).

## Checkpoints and timeline (0.4.0)

- State `checkpoints: Shaped<Checkpoint[]>` (max 40, shape `checkpoints-1`): `n` (1-based place), `key` (a TaskCreate id, else ''), `text` (a leading `Task 3:` stripped), status `pending | running | done`, `startedAt`, `endedAt`, `closesAtTurnEnd`.
- Fed inside the `tool.call` hook, main loop only, after `next`, when the call did not fail: a tool whose name ends in `update_plan` (`items` replaces the list; `advance` closes the running line and starts the next pending one; `done: [n]` and `start: n` are 1-based), `TodoWrite` (`todos`), `TaskCreate` (id from `result.task.id`) and `TaskUpdate` (`taskId`, `status`, `subject`; `deleted` removes the line and renumbers).
- A replaced list keeps the times of a line with the same id or the same text. `running` stamps `startedAt` once, `done` stamps `endedAt` once.
- `turn.complete` on the main loop with status done: a running line that came from `update_plan` becomes done (the app ticks it off the same way).
- Board, Workflow column, above the prompt list (now headed `Prompts`): `Timeline · Task n of N`, a bar, and one row per checkpoint `HH:MM ✓ Task n: text · duration`; `--:--` for a line not started. Band line 1: `Task n/N: text` while one runs, else the prompt and `d/N tasks`.
- Test with a clock that moves a minute per read and `new Date(y, m, d, 10, 0)` as the base, so the local-time `10:` shows in any time zone.
