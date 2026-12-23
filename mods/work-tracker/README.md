# work-tracker

A Claude Code mod that tracks your work while Claude runs:

- **Band above the prompt**, 3 columns: Workflow (task status, tasks done/failed, checks pass/fail, errors), Tokens (total, output, cache, cost, context bar), Git (branch, changed files, ahead/behind, open PRs).
- **Work board pane** (`/board`), 3 columns: every task with clickable step-by-step detail, tokens and problems per task, and git branches of every repo the work touched (merged or not, PR state).

- **Numbered tasks and a timeline.** Claude's own task list (the desktop app's plan, `TodoWrite`, or `TaskCreate` / `TaskUpdate`) is recorded line by line. The board shows `Timeline · Task 5 of 8`, a progress bar, and one row per checkpoint: the time it started, `Task <n>: <what>`, and how long it took (`10:42 ✓ Task 3: Tidy the KPI cards · 2m10s`). The band shows `Task 5/8: <what>` while it runs. The number is the line's place in the list, whether or not Claude wrote one.
- **Errors detected by themselves.** Every failed tool call is kept with its command and output, and sorted into one of three kinds:
  - *check*: a failed test / typecheck / lint run. Also caught when a pipe hides the exit code (`bun test | tail -5` exits 0 while the output says `3 fail`).
  - *probe*: a read-only look that came back non-zero (`grep` with no match, `diff` that finds a difference, `ls` on a missing folder, an `ls` of a pattern that matches nothing). Kept for the record, closed at once, never sent. The same for the main session and for a sub-agent. See "What counts as a probe" below.
  - *error*: anything else.
- **A refused call is not an error.** A call the engine refused or stopped (a permission rule, the permission mode, a safety check, a stopped task) did not fail. It is shown as denied in the task's steps, with what the engine said, and is never listed as an error or sent. See "Refused or stopped calls" below.
- **Auto-fix, in one batch.** Errors are collected while the work runs. When the work of your request has ended, the ones still open are sent back to Claude together, in one prompt (`/autofix all | checks | off`, default `all`). One batch for one request of yours: what the fix turn leaves open, or adds, waits for the end of your next request. A failed check is sent at most 2 times in all, any other error once. A stopped task sends nothing, and neither does a session nobody watches (see "When the tracker sends a prompt by itself"). The send count is also kept in the plugin store, so a reload or lost session state cannot send the same error again.
- **Auto-resolve.** An error closes by itself when the same command, check or file passes later. A failed check closes only on a command that runs that check: one that only names it (`git commit -m "fix bun test"`, a here-document that holds the words, `cat vitest.config.ts`, `bun add -d vitest`) does not close it and is not counted as a passed check. When no re-run can prove it, Claude closes it with the mod's own tool `resolve_error` (`fixed`, `not_relevant` or `cannot_fix`, with a one-line note shown on the board). A failed check never closes as `fixed` on Claude's word, only on a passing re-run. A row for a command that only named a check, with no check it could run again, is closed with `not_relevant` and a note that says so.
- **Needs you.** An error that was sent as often as allowed and is still failing, or that Claude marked `cannot_fix`, turns amber (`⚠ 1 needs you`) and is not sent again. `Fix this` / `Fix all` on the board still sends it when you press them.

Commands: `/fix-errors`, `/autofix`, `/band` (show or hide the band; `ctrl+x b` in the terminal), `/board`, `/tracker-reset`.

## When the tracker sends a prompt by itself

Auto-fix is the only prompt the tracker sends without a press of yours. It is sent:

- once for each request of yours, when the work for it has ended (see "When the work has ended" below), as a turn of its own. It is never put into a running turn, so it cannot change or cut an answer. In a session with a screen the answer stays where it was and the fix turn starts under it.
- only when the last turn was not stopped and the model did not refuse (a turn that an API error ended still sends), auto-fix is not `off`, an error is still open and the limits above are not used up.
- only when the session draws on a screen (see below). The prompt says that it is from the tracker and not from you, that it approves nothing, and asks Claude to repeat a question it was waiting on, so a pending "may I go on?" is not taken as answered. It also says that an error about a refused, denied or stopped call is not to be run again or done another way.

It is not sent in a session that draws nowhere: `claude -p`, an SDK run, an eval run, CI. There the answer to the tracker's turn became the result of the run in place of the answer that was asked for (measured: 7 of 12 print-mode review runs, and one feature run, ended with a message about tracker errors). In such a session the errors are still recorded, stay open, and `resolve_error` still closes them. Nothing is counted as sent.

How "nobody watches" is decided. Both of these are built:

1. The surface list of the session (`$.session.surfaces()`), read at each send. It is empty in a plain `-p` run and has `terminal`, `desktop`, `vscode` or `mobile` when a client draws the session. Empty, not readable, or an engine that has no such list, means no prompt.
2. The switch `WORK_TRACKER_PROMPTS=off` (also `0`, `false`, `no`). It stops auto-fix everywhere. It only turns off: no value sends a prompt in a session with no screen. Set it in the shell that starts the run (`WORK_TRACKER_PROMPTS=off claude ...`) or in the `env` block of a settings file. While an error is open the band then shows `auto off (env)`, and the board has a line that says so.

What the surface list cannot tell, and the switch is for:

- a session that draws but is not watched: a terminal left open in tmux or under a pseudo terminal in CI, a scheduled task or `/loop` in an open window, an SDK host that attaches a surface;
- a `-p` run with a phone or web client attached counts as watched, and its result can again be the tracker's turn;
- an SDK host with a person and no attached surface gets no auto-fix: use `Fix`, or `/fix-errors`.

`/fix-errors`, `Fix`, `Fix this` and `Fix all` are your own act: they send at once, in every session, with the switch off too and whatever still runs, and they do not use up the batch. `/autofix off` stops auto-fix for one session.

## When the work has ended

Before 0.5.0 the open errors were sent at the end of every main turn, up to 3 times in a row, and a task notification set that count back to zero. A session that had a workflow or a background agent behind its turn got a fix turn in the middle of the work, again and again (in one recorded session: 18 prompts of the tracker against 25 of the person). From 0.5.0 an error is only recorded while the work runs.

A request of yours starts a round: a prompt you typed, sent from a phone or web client, sent through a Slack or Telegram channel, or that an SDK host sent as its own turn, and the hand-off that gives a worker session its task. A task notification, a scheduled prompt, a message of another session, a prompt of a plugin and a prompt the engine cannot name are the work going on: they start no round and free no batch. Neither does a command of the tracker that you type (`/autofix`, `/board`, `/band`, `/fix-errors`): `/autofix` changes the mode only. `/tracker-reset` starts no round either, but it empties the list and sets the count of batches back, so errors made after it in the same request go out as a batch of their own. A prompt you type while Claude works is a request too: the round starts at once, and the lines the running turn has written of its task list go on holding.

The batch of a round goes out when a main turn has ended in the ordinary way and none of these is true:

- an agent's turn has started and not ended (a sub-agent, a workflow's agent), or the engine lists an agent as pending, running or waiting. An agent the engine lists as completed, failed or killed holds nothing, also when the end of its turn was not heard;
- a workflow that a call launched has not reported its end. It reports with a task notification that names the call or its task id in its head (an id in the report's text ends nothing, nor do whole notifications quoted there, and a notification that gives no status, or says the task still runs, ends nothing); `TaskStop` with its task id ends it too. A call that launched nothing (an error, a refusal, an answer with `error` in its result or with no task id) holds nothing;
- the task list was written during this round and has a line that is not done. A list that is sent whole (the app's plan, `TodoWrite`) counts whole. Of a list kept line by line (`TaskCreate`, `TaskUpdate`) only the lines written in this round count: an open line that an older request left there is not work of this one. A line that an agent of this session marks done counts as done; a line an agent adds is not the plan of the request. A list that nobody wrote in this round holds nothing.

On an engine that reports what the session is doing (the event `session.state`), the batch waits for `idle`: no turn runs and no background agent. A turn that a queued notification starts at once is therefore not the end of the work.

While a batch waits, the band says `auto: waits for the work` and the board says what it waits for. Nothing holds for more than three hours: an agent or a workflow whose end is never heard, an agent the engine lists as running for ever (a teammate whose pane died), and a line of the task list, counted from the last write of the list in this round (a teammate in a pane of its own ticks lines off where this session does not hear it). `/tracker-reset` is the way out of a hold that is wrong: it forgets what the tracker counted as running. It also empties the list of tasks and errors, as it always did, so the errors that waited are not sent: press `Fix` first to send them. A stopped or refused turn drops a waiting batch, and nothing is due while a main turn runs: the errors stay open on the board and go out when a later turn of this request ends in the ordinary way, else with the batch of your next request.

A command started in the background (`run_in_background`: a build, a dev server) holds nothing: for the engine a session with only such a command behind it is idle, and a dev server never reports an end. A batch that is due goes out at the end of the turn. When one went out, the errors of the turn that the command's notification starts later wait for your next request; when nothing was open at the end of the turn, they go out at the end of that later turn.

The list keeps 60 rows. Over that, rows that are closed go first (a failed look-up is a closed row), so an error that waits for the batch is not pushed off the list by the look-ups made in between; of more than 60 open errors the newest 60 are kept.

One batch names at most 20 errors, the newest; the prompt gives the number of the others, which stay on the board.

After the batch: an error that was sent as often as allowed and still fails turns amber (`needs you`). An error the fix turn added, and a failed check that was sent once, stay open and go with the batch of your next request; a toast says so once for a request. The tracker starts no second turn by itself, so it cannot keep a session going.

What this costs. A request that ends with a line of the task list open (Claude waits for your answer) sends no batch until the list is done, or a turn ends more than three hours after its last write, or you ask for something else without the list being written again. An error is fixed later than before, at the end and not at the next turn. `Fix` on the band sends at any time.

What was run for 0.5.0. `claude plugin test` on Claude Code 2.1.355: 156 tests, 119 of them new (`hooks/batch.test.tsx` 25, `hooks/batch-more.test.tsx` 32, `hooks/batch-edge.test.tsx` 62), with the engine stubbed. Three rounds of review by separate agents, and two last checks of the fixes. The first broke the hooks module one behaviour at a time (109 changes) and found 47 that no test noticed, and 9 defects. The second, on the fixes, found 5 more defects and 7 reverts no test noticed. The third, before the release, found 6 more: an open error pushed off the list by failed look-ups while it waited, a check that ran and could be closed as `fixed` on a word, a prompt typed over a running turn, a task list update the engine did not apply, a stray tag in the text of a task notification, and the cap of the agent list at a second place. The two last checks found 7 more in the reading of a task notification as the third round had left it (two quoted notifications in a row, text between two notifications, a notification with no status, a tag named in a summary or in what the engine writes after the result, other words for a task that still runs, a prompt of thousands of notifications read slowly, a task id with other characters), and it was written anew as one pass over the parts of a block. All were fixed and the tests added; of 115 such changes tried afterwards, 114 fail a test and one changes nothing that can be seen (the list of agents grows past its cap). Known and left: in a prompt with more than one notification, a report whose text names the tag `<result>` alone, with no end, hides the notifications after it (their workflows then hold for their three hours); and a report that names `</result>` alone and then quotes two notifications lets the second count. A notification always ends its own task, whatever its text holds, and the session records that were read hold no prompt with more than one. Two real headless sessions on 2.1.355 with a mod that only logs the events, one with a background agent and one with a workflow: `session.state` said `busy` before the first prompt and `idle` only after the last main turn, and stayed `busy` while the agent or the workflow ran; a background agent's report came in as a prompt of kind `peer`, a workflow's end as `task-notification` with the id of the call that started it; the turns of a workflow's agents were heard, and the engine's agent list did not hold them. A third headless session called `resolve_error`: its old answer, an object, is refused by 2.1.355 as the result of a registered tool, and the plain text it gives now is read. Three more headless sessions ran a copy of the mod in which only the test for a screen was taken out and each decision was written to a file. With a failed command and a background agent, and with a failed command and a workflow: no look while the agent or the workflow ran, and one batch with the 1 error after the engine said `idle`. With two failed commands and nothing behind the turn: one batch with the 2 errors after `idle`. The session with the workflow was run again on the final code: the real notification ended the one open workflow, and one batch went out after `idle`. A `claude -p` process ends at `idle`, so the fix turn that the batch starts was not seen. The 111 task notifications in the record of one long desktop session all carry the task id, the call id and the status before the summary. Not run: a Workflow call whose script does not parse (the engine's types give `error` in its result; the real answer was not seen); a typed slash command of the tracker (that the engine raises a prompt with `command` set for it is read from the types); and the mod itself in a session with a screen (terminal or desktop app), so that `idle` is raised there after each turn with nothing behind it is read from the engine's types, not seen.

What was run for 0.4.3. `claude plugin test` on Claude Code 2.1.355, with the surface list and the variable stubbed: the 33 tests of the first pass of 0.4.3. The later parts of 0.4.3 (a refused call is no error, the engine's read-only mark, the rule for what closes a check, a surface list that is no list) have 4 more tests and 8 more table rows. All 37 tests pass with `bun test` against a stand-in for the test kit, and with `claude plugin test` on Claude Code 2.1.355 (`bash tools/health-check.sh` from the repo root on 2026-12-22: `PASS work-tracker tests:  37 pass  0 fail`). Run it again before a release. Not run: a real `claude -p` session with 0.4.3, so that the surface list is empty there is read from the mod API types (2.1.354), not seen.

## Refused or stopped calls

A tool call can end with an error that is not a fault of the command: a permission rule or the permission mode refused it, a safety check held it, or the task it ran in was stopped. The engine's own text says not to get around a refusal (one form: stop, explain and let the user decide), and to run a stopped call again only when a later message says so. The tracker must not say the opposite, so such a call is no error for it: it is not listed as an error, not counted and not sent, a refused check is not a failed check, and the task's steps show the call as denied with the engine's words.

How it is told apart: by how the engine's answer starts. `Permission to use ... denied`, `Permission for ... denied` and `[Tool call not completed`. The first and the last were read in the session records of the measured runs (three calls: a refused script, a refused check in a sub-agent, a call of a stopped task; the test of 0.4.2 counts all three as errors to send, two of them as failed checks, and the refused script was in fact sent in the feature run, as a failed check to run again). The second was seen once, in a session that worked on this mod. A failed Bash command starts with `Exit code`, so a failure is not taken for a refusal. A refusal worded another way (a person's "no" at a prompt, a hook's own text) is still listed as an error; the fix prompt therefore also says, in words, not to run a refused, denied or stopped call again.

## What counts as a probe

A failed call is a probe when the engine itself held it read-only (the mark `isReadOnly` on the result, set by the check its permissions use; any tool of the engine, not an MCP tool, whose server sets its own mark), or when it is a Bash command in which every command is known to only read. The line is read like a shell reads it: text in quotes is text (`grep -n "a\|b" x`, `grep "=>" x`), and loops, `&&`, `||`, pipes, `$(...)` and `{ ...; }` are followed into each command. Known to read: `ls`, `cat`, `head`, `tail`, `grep`, `rg`, `find` (no `-delete`, `-exec`), `sed -n` with print commands only, `awk` with no `>`, `|` or `system` and no option but `-F` and `-v`, `xargs` in front of a reading command, `diff`, `wc`, `test`, `[`, `command -v`, `<tool> --version`, and the reading sub-commands of `git`, `gh`, `kubectl` and `docker`.

Not a probe, so it stays an open error: a redirect into a file (anything but `/dev/null`), a here-document, a backtick, `$(...)` inside double quotes, a command the list does not know (`python3 -c`, `bun run build`, `make`, `psql`), a command taken from a variable, and every test, typecheck or lint run. A failed check is never a probe and is never hidden, whoever ran it.

What counts as a check: a command whose text names a test, typecheck or lint run (`bun test`, `tsc`, `vitest`, `pytest`, `cargo clippy` ...), unless every command in it only reads (`cat vitest.config.ts`, `ls node_modules/.bin/tsc`, `command -v pytest` are looks). A command that fails and only names a check (inside a script it writes, in a quoted string, as a package or file name: `bun add -d vitest`) still counts as a failed check: the tracker would sooner list one too many than miss one. It has a row of its own and closes when the very same command passes, or when Claude closes it with `not_relevant` because no check ran.

What runs a check, for closing one: the text of the command with here-documents, quoted strings and comments taken out (a string after `sh -c` or `bash -lc` stays). In that text `bun test`, `bun run typecheck`, `cargo clippy`, `go vet`, `playwright test` and the like count where they stand. The one-word tools `tsc`, `jest`, `vitest` and `pytest` count only as the command of their line: first, or behind `npx`, `bunx`, `yarn`, `pnpm exec`, `bun x`, `python -m`, `uv run`, `timeout 60`, `VAR=x` or ` -- `. A piece of the line that starts with a command that only reads (`echo next: bun test`) runs none. A run behind a wrapper the list does not know (`docker compose exec app pytest`, `ssh host "bun test"`) does not close a failed check that another command left open: that check stays open, which is the safe side. The same wrapped command passing still closes its own row.

There is no extra rule for sub-agents. A rule such as "a sub-agent command with no visible write is not sent" would also hold back `bun run build` or `make` failing in a sub-agent, and no test on the text of a command can tell those from a harmless look.

Counted on 56 session records of the measured runs (the print-mode review runs and one feature run that was still going, sub-agents included): 34 Bash calls ended with an error result, 24 different commands. With the test of 0.4.2, 18 of the 24 count as errors to send (13 errors, 5 failed checks) and 6 as probes. With 0.4.3, 8 count as errors to send (5 errors, 4 of them from sub-agents, and 3 failed checks, each of which ran a check), 13 as probes and 3 as refused or stopped calls. This is a count over recorded commands and their recorded answers, not a new run; the engine's read-only mark is not in the records, so it is not counted.

## Install

In a terminal session:

```text
/plugin install work-tracker --marketplace lomondev/arnfar-workflow
```

In the desktop app: click + next to the prompt box, then Plugins, Add marketplace with `lomondev/arnfar-workflow`, then Add plugin `work-tracker`. Choose the user scope to have it in every repo.

From a local copy instead: `claude plugin marketplace add <folder of this repo>` then `claude plugin install work-tracker@arnfar --scope user`.

## Develop

```bash
claude plugin validate mods/work-tracker
claude plugin test mods/work-tracker
```

`PROMPT.md` is the full prompt to rebuild the mod from scratch, with the pitfalls found while building it.

## Update

A session runs the copy that is installed, not this folder. After a new version here, update the install (`claude plugin update work-tracker@<marketplace>`, or copy the folder again where it was installed from a local copy), start a new session, and read the version with `claude plugin list`. A copy installed before 0.4.3 still sends its prompt in `claude -p` and does not read `WORK_TRACKER_PROMPTS`. A copy installed before 0.5.0 still sends at the end of every turn.
