# work-tracker

A Claude Code mod that tracks your work while Claude runs:

- **Band above the prompt**, 3 columns: Workflow (task status, tasks done/failed, checks pass/fail, errors), Tokens (total, output, cache, cost, context bar), Git (branch, changed files, ahead/behind, open PRs).
- **Work board pane** (`/board`), 3 columns: every task with clickable step-by-step detail, tokens and problems per task, and git branches of every repo the work touched (merged or not, PR state).

- **Numbered tasks and a timeline.** Claude's own task list (the desktop app's plan, `TodoWrite`, or `TaskCreate` / `TaskUpdate`) is recorded line by line. The board shows `Timeline · Task 5 of 8`, a progress bar, and one row per checkpoint: the time it started, `Task <n>: <what>`, and how long it took (`10:42 ✓ Task 3: Tidy the KPI cards · 2m10s`). The band shows `Task 5/8: <what>` while it runs. The number is the line's place in the list, whether or not Claude wrote one.
- **Errors detected by themselves.** Every failed tool call is kept with its command and output, and sorted into one of three kinds:
  - *check*: a failed test / typecheck / lint run. Also caught when a pipe hides the exit code (`bun test | tail -5` exits 0 while the output says `3 fail`).
  - *probe*: a read-only look that came back non-zero (`git status` outside a repo, `ls` on a missing folder). Kept for the record, closed at once, never sent.
  - *error*: anything else.
- **Auto-fix.** When a task ends with errors still open, they are sent back to Claude (`/autofix all | checks | off`, default `all`). A failed check is sent at most 2 times, any other error once, and at most 3 auto-fix turns run in a row; a prompt of yours resets that. A stopped task sends nothing. The send count is also kept in the plugin store, so a reload or lost session state cannot send the same error again.
- **Auto-resolve.** An error closes by itself when the same command, check or file passes later. When no re-run can prove it, Claude closes it with the mod's own tool `resolve_error` (`fixed`, `not_relevant` or `cannot_fix`, with a one-line note shown on the board). A failed check never closes on Claude's word, only on a passing re-run.
- **Needs you.** An error that was sent as often as allowed and is still failing, or that Claude marked `cannot_fix`, turns amber (`⚠ 1 needs you`) and is not sent again. `Fix this` / `Fix all` on the board still sends it when you press them.

Commands: `/fix-errors`, `/autofix`, `/band` (show or hide the band; `ctrl+x b` in the terminal), `/board`, `/tracker-reset`.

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
