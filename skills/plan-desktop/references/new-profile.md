# No AGENTS.md: the only repo is a desktop app

Read this when `add-role.md` sends you here: the workspace has no `AGENTS.md`, and the command of its section 1, run from the workspace folder, printed a shell. `/project-profile` writes `AGENTS.md` from backend, web frontend and Expo repos; it detects no desktop repo, so in a workspace whose only repo is a Tauri or Electron app it finds no candidate. This file writes a minimal `AGENTS.md` instead, after the same one yes.

1. Run `grep -n '^repos:' CLAUDE.md` in the workspace folder. A line it prints means the profile is kept in `CLAUDE.md`: write no `AGENTS.md` beside it. Stop and tell the user that the role line of `add-role.md` section 3 and `desktop` in `agents:` go into that file by hand, or that the profile moves to `AGENTS.md` first.
1a. Look for another repo, as `/project-profile` step 2 does: a `package.json` outside the shell's folder that names `elysia`, `react`, `next` or `expo`. When there is one, stop and tell the user to run `/project-profile` first and this command again after it: the profile writes those roles, and `add-role.md` then adds the desktop role. Write nothing.
2. Build the role line as `add-role.md` section 3 says. With several shells, one role line each.
3. Send one message in this form, then end the turn:

```
This workspace has no AGENTS.md, and /project-profile detects no desktop repo. Found: <shell> in <folder>.
Create AGENTS.md with exactly these lines:
# Project profile
project: <name of the workspace folder>
repos:
  <the role line>
agents: [desktop]
verify from: <each command and its source>
note opening from: <evidence, or (guess)>. Allowed: customer app | staff back office | public self-serve | official service | mixed: <which screens>
Not in this file: Domain:, Design: and conventions: lines, and the designer agent, so a desktop screen gets no design spec until the user adds them.
Profile review: <pass, or each failed check in one line>
Create AGENTS.md with these lines? Reply yes, or name what to change.
```

   The profile review is the one of `add-role.md` section 4 step 1, run on the five lines.
4. Write nothing before the user says yes. No `pipeline:` value answers for the user. A reply that names a change is a yes to the lines with that change; any other reply that is not a yes is a no.
5. After the yes, run `test -e AGENTS.md`. If the file exists now, write nothing and start `add-role.md` again. Otherwise write the file with the five lines as shown and nothing else, then run `cat AGENTS.md` and compare it with the message.
6. Say in one line what was written, and that the workflow rule loads at the next session start (this session started without `repos:`). Then go back to where you came from: `/plan-desktop` step 1, `/plan-contract` step 3b, or `agent-workflow` section 1.
7. After a no, write nothing and stop. Tell the user the file can also be written by hand in the form above.
