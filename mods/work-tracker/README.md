# work-tracker

A Claude Code mod that tracks your work while Claude runs:

- **Band above the prompt**, 3 columns: Workflow (task status, tasks done/failed, checks pass/fail, errors), Tokens (total, output, cache, cost, context bar), Git (branch, changed files, ahead/behind, open PRs).
- **Work board pane** (`/board`), 3 columns: every task with clickable step-by-step detail, tokens and problems per task, and git branches of every repo the work touched (merged or not, PR state).

- **Errors you can open and fix.** Every failed tool call is kept with its command and output. The band shows `✗ N open errors`: click it to open the board on the newest one, click any error row to see its cause, `Fix this` / `Fix all` sends it to Claude. An error closes by itself when the same command, check or file passes later.
- **Auto-fix.** When a task ends with errors still open, they are sent back to Claude to resolve (`/autofix all | checks | off`, default `all`). Each error is sent at most 2 times and at most 3 auto-fix turns run in a row; a prompt of yours resets that. A stopped task sends nothing.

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
