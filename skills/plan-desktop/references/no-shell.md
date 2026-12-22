# No shell yet

Read this when section 5 of `add-role.md` sends you here: the command of its section 1 printed nothing, so no folder has a Tauri or Electron shell. The three rules at the top of `add-role.md` hold here too.

- `agents:` already lists `desktop`: a shell was agreed and is not built yet. Write nothing. The desktop role is the role whose `note:` names Tauri or Electron; with none, ask in `/plan-desktop` step 2 which role's folder gets the shell. Go back to where you came from.
- Otherwise send the message of `add-role.md` section 4 with this first line: `AGENTS.md does not profile a desktop app and no shell exists yet. Proposed folder for the new shell: <folder>.` Propose the folder of the frontend role when there is exactly one; else list the role folders and ask which.
  - A role's own folder: show the `agents:` line only.
  - Another folder: show a role line too, with the stack `Tauri 2` and no `cargo` command.
  - A folder that does not exist: the user creates it first, because profile check 1 tests every `path:`.
- Say in the same message: plan the shell as its own feature first, with `/plan-desktop` (`/project-scaffold` has no desktop template). `plan-contract` and the designer know a desktop role only by `src-tauri/tauri.conf.json` or the `electron` dependency, so a feature with a contract comes after the shell is built.
