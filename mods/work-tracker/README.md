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
- **Auto-fix.** When a task ends with errors still open, they are sent back to Claude (`/autofix all | checks | off`, default `all`). A failed check is sent at most 2 times, any other error once, and at most 3 auto-fix turns run in a row; a prompt of yours resets that. A stopped task sends nothing, and neither does a session nobody watches (see "When the tracker sends a prompt by itself"). The send count is also kept in the plugin store, so a reload or lost session state cannot send the same error again.
- **Auto-resolve.** An error closes by itself when the same command, check or file passes later. A failed check closes only on a command that runs that check: one that only names it (`git commit -m "fix bun test"`, a here-document that holds the words, `cat vitest.config.ts`, `bun add -d vitest`) does not close it and is not counted as a passed check. When no re-run can prove it, Claude closes it with the mod's own tool `resolve_error` (`fixed`, `not_relevant` or `cannot_fix`, with a one-line note shown on the board). A failed check never closes on Claude's word, only on a passing re-run.
- **Needs you.** An error that was sent as often as allowed and is still failing, or that Claude marked `cannot_fix`, turns amber (`⚠ 1 needs you`) and is not sent again. `Fix this` / `Fix all` on the board still sends it when you press them.

Commands: `/fix-errors`, `/autofix`, `/band` (show or hide the band; `ctrl+x b` in the terminal), `/board`, `/tracker-reset`.

## When the tracker sends a prompt by itself

Auto-fix is the only prompt the tracker sends without a press of yours. It is sent:

- after the main turn has ended and its answer is written, as a turn of its own. It is never put into a running turn, so it cannot change or cut an answer. In a session with a screen the answer stays where it was and the fix turn starts under it.
- only when the turn was not stopped and the model did not refuse (a turn that an API error ended still sends), auto-fix is not `off`, an error is still open and the limits above are not used up.
- only when the session draws on a screen (see below). The prompt says that it is from the tracker and not from you, that it approves nothing, and asks Claude to repeat a question it was waiting on, so a pending "may I go on?" is not taken as answered. It also says that an error about a refused, denied or stopped call is not to be run again or done another way.

It is not sent in a session that draws nowhere: `claude -p`, an SDK run, an eval run, CI. There the answer to the tracker's turn became the result of the run in place of the answer that was asked for (measured: 7 of 12 print-mode review runs, and one feature run, ended with a message about tracker errors). In such a session the errors are still recorded, stay open, and `resolve_error` still closes them. Nothing is counted as sent.

How "nobody watches" is decided. Both of these are built:

1. The surface list of the session (`$.session.surfaces()`), read at each send. It is empty in a plain `-p` run and has `terminal`, `desktop`, `vscode` or `mobile` when a client draws the session. Empty, not readable, or an engine that has no such list, means no prompt.
2. The switch `WORK_TRACKER_PROMPTS=off` (also `0`, `false`, `no`). It stops auto-fix everywhere. It only turns off: no value sends a prompt in a session with no screen. Set it in the shell that starts the run (`WORK_TRACKER_PROMPTS=off claude ...`) or in the `env` block of a settings file. While an error is open the band then shows `auto off (env)`, and the board has a line that says so.

What the surface list cannot tell, and the switch is for:

- a session that draws but is not watched: a terminal left open in tmux or under a pseudo terminal in CI, a scheduled task or `/loop` in an open window, an SDK host that attaches a surface;
- a `-p` run with a phone or web client attached counts as watched, and its result can again be the tracker's turn;
- an SDK host with a person and no attached surface gets no auto-fix: use `Fix`, or `/fix-errors`.

`/fix-errors`, `Fix`, `Fix this` and `Fix all` are your own act: they send in every session, with the switch off too. `/autofix off` stops auto-fix for one session.

What was run. `claude plugin test` on Claude Code 2.1.355, with the surface list and the variable stubbed: the 33 tests of the first pass of 0.4.3. The later parts of 0.4.3 (a refused call is no error, the engine's read-only mark, the rule for what closes a check, a surface list that is no list) have 4 more tests and 8 more table rows. All 37 tests pass with `bun test` against a stand-in for the test kit, and with `claude plugin test` on Claude Code 2.1.355 (`bash tools/health-check.sh` from the repo root on 2026-12-22: `PASS work-tracker tests:  37 pass  0 fail`). Run it again before a release. Not run: a real `claude -p` session with 0.4.3, so that the surface list is empty there is read from the mod API types (2.1.354), not seen.

## Refused or stopped calls

A tool call can end with an error that is not a fault of the command: a permission rule or the permission mode refused it, a safety check held it, or the task it ran in was stopped. The engine's own text says not to get around a refusal (one form: stop, explain and let the user decide), and to run a stopped call again only when a later message says so. The tracker must not say the opposite, so such a call is no error for it: it is not listed as an error, not counted and not sent, a refused check is not a failed check, and the task's steps show the call as denied with the engine's words.

How it is told apart: by how the engine's answer starts. `Permission to use ... denied`, `Permission for ... denied` and `[Tool call not completed`. The first and the last were read in the session records of the measured runs (three calls: a refused script, a refused check in a sub-agent, a call of a stopped task; the test of 0.4.2 counts all three as errors to send, two of them as failed checks, and the refused script was in fact sent in the feature run, as a failed check to run again). The second was seen once, in a session that worked on this mod. A failed Bash command starts with `Exit code`, so a failure is not taken for a refusal. A refusal worded another way (a person's "no" at a prompt, a hook's own text) is still listed as an error; the fix prompt therefore also says, in words, not to run a refused, denied or stopped call again.

## What counts as a probe

A failed call is a probe when the engine itself held it read-only (the mark `isReadOnly` on the result, set by the check its permissions use; any tool of the engine, not an MCP tool, whose server sets its own mark), or when it is a Bash command in which every command is known to only read. The line is read like a shell reads it: text in quotes is text (`grep -n "a\|b" x`, `grep "=>" x`), and loops, `&&`, `||`, pipes, `$(...)` and `{ ...; }` are followed into each command. Known to read: `ls`, `cat`, `head`, `tail`, `grep`, `rg`, `find` (no `-delete`, `-exec`), `sed -n` with print commands only, `awk` with no `>`, `|` or `system` and no option but `-F` and `-v`, `xargs` in front of a reading command, `diff`, `wc`, `test`, `[`, `command -v`, `<tool> --version`, and the reading sub-commands of `git`, `gh`, `kubectl` and `docker`.

Not a probe, so it stays an open error: a redirect into a file (anything but `/dev/null`), a here-document, a backtick, `$(...)` inside double quotes, a command the list does not know (`python3 -c`, `bun run build`, `make`, `psql`), a command taken from a variable, and every test, typecheck or lint run. A failed check is never a probe and is never hidden, whoever ran it.

What counts as a check: a command whose text names a test, typecheck or lint run (`bun test`, `tsc`, `vitest`, `pytest`, `cargo clippy` ...), unless every command in it only reads (`cat vitest.config.ts`, `ls node_modules/.bin/tsc`, `command -v pytest` are looks). A command that fails and only names a check (inside a script it writes, in a quoted string, as a package or file name: `bun add -d vitest`) still counts as a failed check: the tracker would sooner list one too many than miss one. It has a row of its own and closes when the very same command passes.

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

A session runs the copy that is installed, not this folder. After a new version here, update the install (`claude plugin update work-tracker@<marketplace>`, or copy the folder again where it was installed from a local copy), start a new session, and read the version with `claude plugin list`. A copy installed before 0.4.3 still sends its prompt in `claude -p` and does not read `WORK_TRACKER_PROMPTS`.
