# Add the desktop role to AGENTS.md

Read this when desktop work is asked for and `AGENTS.md` is missing, has no desktop role, or its `agents:` line has no `desktop`. Three places send you here: `/plan-desktop` step 1, `/plan-contract` step 3b and `agent-workflow` section 1. `/project-profile` detects no desktop repo, so this file adds the role instead.

Three rules hold in every step:
- Write nothing to `AGENTS.md` before the user says yes. No `pipeline:` value answers for the user, and this question is never part of an intake.
- Change only the lines this file names: one new role line per desktop repo, and the `agents:` line. Never edit, move or reformat another role's line.
- In Arnfar platform mode leave this file and write no `AGENTS.md`: `arnfar-platform` section 2 says where the roles come from.

**No `AGENTS.md` at all.** Run the command of section 1 from the workspace folder. If it prints nothing, stop and tell the user to run `/project-profile`. If it prints a shell, read `<plugin-root>/skills/plan-desktop/references/new-profile.md` and follow it in place of sections 2 to 5: it may create a minimal `AGENTS.md` with the desktop role, after the same one yes.

## 1. Find the desktop repo

Run this from the folder of `AGENTS.md`:

```bash
find . -maxdepth 6 \( -name node_modules -o -name '.?*' -o -name '*-worktrees' -o -name target -o -name dist -o -name out -o -name vendor \) -prune -o \( -path '*/src-tauri/tauri.conf.json' -o -name package.json \) -print | while IFS= read -r f; do
  case "$f" in
    */src-tauri/tauri.conf.json) d="${f%/src-tauri/tauri.conf.json}"; echo "tauri ${d#./}" ;;
    *) grep -qE '"electron"[[:space:]]*:' "$f" && { d="${f%/package.json}"; echo "electron ${d#./}"; } ;;
  esac
done | sort -u
```

Each line it prints is `<shell> <folder>`; `.` is the folder of `AGENTS.md` itself. It skips hidden folders and folders named `*-worktrees`, `node_modules`, `target`, `dist`, `out` or `vendor`. Then:
- Keep an `electron` line only when `electron` is a key of `dependencies` or `devDependencies` in that `package.json`.
- A folder with both lines is a Tauri repo.
- Drop a line whose folder is build output or a copy of another line's folder (for example under `build` or `release`).
- Drop a folder that is in `ignore:` or inside an ignored folder. If that leaves none, name the dropped folder to the user and stop: the user takes it out of `ignore:` first.

## 2. Which lines are missing

| The command found | Missing in `AGENTS.md` | Lines to show |
|---|---|---|
| a folder that is the `path:` of a role | `desktop` in `agents:`; that role is the desktop role | the `agents:` line only |
| a folder that is no role's `path:` | the role, and `desktop` in `agents:` | one new role line and the `agents:` line |
| nothing | no shell exists yet | section 5 |

Several folders: one role line each, all in the same message.

## 3. Build the lines

The role line has the form of `<plugin-root>/skills/desktop-app/SKILL.md`, section `1. When this applies`:

`  <role>: { path: <folder>, verify: "<command>", note: "<opening>; <stack>" }`

- `<role>`: `desktop`. When that key is taken, `<folder name>-desktop`.
- `path:` the folder as the command printed it.
- `verify:` only from real sources, joined with ` && `, each with its source named in the message:
  - the `typecheck`, `lint` and `test` keys that exist under `scripts` in the folder's `package.json`, written `<pm> run <script>`. `<pm>` comes from the lockfile in the folder or the nearest folder above it: `bun.lock` or `bun.lockb` is `bun`, `pnpm-lock.yaml` is `pnpm`, `yarn.lock` is `yarn`, `package-lock.json` is `npm`.
  - in a Bun repo with a `tsconfig.json` and no `typecheck` script: `bunx tsc --noEmit`.
  - when `src-tauri/Cargo.toml` exists and no script runs `cargo`: `cargo test --manifest-path src-tauri/Cargo.toml`. Its source is that file, which is enough for profile check 2: a `cargo` command has no script or `Makefile` target to match.
  - never a script whose text runs `tauri build`, `electron-builder`, `electron-forge`, or a signing or publish step: those are the owner's.
  - with no source at all, leave `verify:` out and say so.
- `<opening>`: one of `customer app`, `staff back office`, `public self-serve`, `official service` or `mixed: <which screens>`. Profile check 10d fails any other opening words. Propose it from evidence: the `note:` of the frontend role the shell wraps, else folder and route names (admin, backoffice, pos, portal) and the README. With thin evidence mark it `(guess)`.
- `<stack>`: for Tauri, `Tauri 2, bundled` or `Tauri 2, remote`: a URL in `frontendDist` of `src-tauri/tauri.conf.json` is `remote`, a folder is `bundled`. For Electron, `Electron`. When `src-tauri/Cargo.toml` names another major version of `tauri`, write `Tauri` without the number and tell the user that `desktop-app` covers Tauri 2 only.

The `agents:` line is the present list with `desktop` added at the end. Remove and reorder nothing. When the list already has `desktop`, keep the line and leave the `Replace:` part out of the message. With no `agents:` line at all, stop and tell the user to run `/project-profile`. When the list has no `designer`, say in the message that desktop screens then get no design spec; do not add it yourself.

## 4. Ask once, write after the yes

1. Build the proposed file in memory: the present `AGENTS.md`, each new role line added as the last entry under `repos:`, and the `agents:` line replaced. Run the profile review on that text: read `<plugin-root>/skills/review-standards/modes/profile.md` and do its checks yourself (no sub-agent). Fix a fail in a line you add. A fail in any other line, or the 30-line limit, is not yours to fix: quote it in the message.
2. Send one message in this form, then end the turn:

```
AGENTS.md does not profile the desktop app. Found: <shell> in <folder>.
Add under repos:
  <the role line>
Replace:
  <the present agents: line>
with:
  <the new agents: line>
verify from: <each command and its source>
note opening from: <evidence, or (guess)>. Allowed: customer app | staff back office | public self-serve | official service | mixed: <which screens>
Profile review: <pass, or each failed check in one line>
Write these lines to AGENTS.md? Reply yes, or name what to change.
```

   When section 2 asks for the `agents:` line only, leave out the `Add under repos:` part and the `verify from:` and `note opening from:` lines.
3. A reply that names a change (another opening, another command) is a yes to the lines with that change. Any other reply that is not a yes is a no.
4. After the yes, run `cp AGENTS.md "${TMPDIR:-/tmp}/AGENTS.before"`, make the edit, then run `diff "${TMPDIR:-/tmp}/AGENTS.before" AGENTS.md`. The diff must show the new role lines and the `agents:` line, and nothing else. If it shows more, copy the saved file back and report what went wrong.
5. When the reply changed a value, run the profile checks again on the written file and show the result. Otherwise the file is the text already reviewed: no second review.
6. Say in one line what was written. Then go back to where you came from: `/plan-desktop` step 1, which now notes the role's `verify:`, `/plan-contract` step 3b, or `agent-workflow` section 1, where you run the plan command it names.
7. After a no, write nothing and stop: there is no desktop plan without a desktop role. Tell the user the role line can also be added by hand in the form of section 3.

## 5. No shell yet

The command printed nothing, so no folder has a Tauri or Electron shell. Read `<plugin-root>/skills/plan-desktop/references/no-shell.md` and follow it.
