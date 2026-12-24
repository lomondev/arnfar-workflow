---
name: project-map
description: A map of the workspace as an Obsidian vault (docs/map), a short index and one note per area. Use before a lookup over many files, in a codebase you do not know, or on "build the map", "refresh the map", "open the map in Obsidian".
---

# Project map

A map says where to read. What a file says is read in the file.

## 1. What it is

`<workspace>/docs/map/` is an Obsidian vault that a tool writes:

- `MAP.md`: the index. Every area on one line: files, estimated tokens, what it holds.
- One note per area: its files with their line counts and the names they declare (exports, routes, tables, headings), then `Uses` and `Used by` as links to other areas. The number after such a link counts files of the area that uses the other one.
- `map.json`: the same numbers for tools. The work board of the mod `work-tracker` shows them in a box under Git.

An area is a folder: at first each top-level folder. A folder that holds more than 40 files is split into its sub-folders. A unit folder (`features`, `modules`, `skills`, `packages`, `apps`, `services` and the like) is split into its children at any size when it lies at the top or in a folder that was split; in a `src` of 40 files or fewer, `src/features` stays inside the area `src`. The repos are the roles of `repos:` in `AGENTS.md`, or in `CLAUDE.md` when `AGENTS.md` has no such block; without that block the workspace is one repo, named `repo`.

## 2. Build and check

```bash
node <plugin-root>/tools/project-map.mjs check <workspace>   # exit 0 fresh, 3 stale, 4 no map
node <plugin-root>/tools/project-map.mjs build <workspace>   # writes docs/map, prints one line that starts with MAP
```

`bun` runs it too. Options of `build`: `--out <dir>` (another folder; a relative one is taken from the workspace, not from the folder the command runs in), `--max-files <n>` (split at another size than 40), `--no-obsidian` (write no `.obsidian/graph.json`).

- **The first build needs the person.** A workspace with no map (exit 4) gets one only when the person asks for it or says yes to one question: `No project map here. Build one in docs/map?`. Ask at most once in a session: a no holds for that session and is written nowhere, so look up without a map. A map that exists is refreshed without a question: the person chose to have it. A map that git tracks (`git ls-files docs/map` prints a line) is the exception: a refresh changes tracked files, so say that it is stale and ask first.
- **Stale.** `check` compares each repo with what the map was built from: the git index, the uncommitted diff and the names of untracked files. Exit 3: build again before you rely on it. A build of a few hundred files takes under a second and writes only the notes that changed. `check` changes no file, `.git/index` and the index of a submodule included.
- **What a build touches.** It reads files and runs git. It writes only inside the out folder, and removes there only notes it wrote itself (their second line is `generated-by: project-map`) and folders it emptied by that. A person's own notes in the vault stay. The same files give the same notes: there is no date in them (`map.json` also holds the state of the git index, so `git add` alone makes the map stale).
- **A refused build (exit 1) wrote nothing.** It refuses when a part of the out folder is a link (`check` leaves with 1 for that too), and when `MAP.md`, `map.json` or a note it would write exists and was not written by this tool. Show the person the line it printed; do not move or delete the file yourself. `--out` may not be the workspace, a repo of it, or a folder above it (exit 2). Exit 5 is another case: a write failed part-way and the map is incomplete. Show the line, and build again when its cause is gone.
- **`SKIP role` and `NOTE` lines.** A role of `AGENTS.md` (or `CLAUDE.md`) that the tool leaves out is printed with the reason (a line it cannot read, no path, no folder, a folder outside the workspace). Tell the person: the map does not cover that role. `NOTE` names a role folder that git ignores: it is listed without git.
- **Commit or ignore** is the person's choice. Never add `docs/map` to `.gitignore` and never commit it yourself. A committed map is stale after the next change to the code, so most projects ignore it and build when needed. After a first build say in one line that `docs/map` is untracked and that ignoring it (`docs/map/` in `.gitignore`) or committing it is the person's step.
- **Sub-agents never build.** The main session builds before it launches them and gives them the path. Never build into a work worktree or a task worktree: `tools/work-tree.sh sync` commits every file git does not ignore or stops with `OUTSIDE docs/map/...`, and `tools/task-worktree.sh finish` stops on a path outside the task. There, read the map of the main checkout as a hint for where to look, or build with `--out <a folder outside the worktree>`.
- **Arnfar platform mode.** Build only on the person's request, in the folder they name.

## 3. Reading it

1. Run `check`. Fresh: go on. Stale: build, then go on (in Arnfar platform mode only on the person's request, and a map that git tracks only after you asked: section 2). No map and no yes for one: look up as `<plugin-root>/skills/agent-workflow/references/context.md` section 2 says.
2. Read `MAP.md` once, whole. For a role with more than 150 areas it lists folders, and `<role>/_index.md` in the vault lists every area.
3. Read the notes of the one to three areas the question is about. Follow `Uses` and `Used by` only when the question is what depends on what.
4. Read the files those notes name. For a large file, search it for the name the note gave and read that part.

When you can already name the file or the symbol, read it: the map would cost more than it saves.

What the map cannot tell: anything inside a function, a call from one repo to another over HTTP or a queue, wiring done at run time. A line under `Uses` or `Used by` comes from an import, or from a path written in a file. Names are read with patterns and not with a parser, so one can be missing. Open the lines before you state any of it as a fact, and before a plan's `touch:`, `reuse:` or `files:` line relies on it.

In a brief for a search agent or a sub-agent, give the absolute path of `MAP.md` and say that it is read first.

## 4. Obsidian

In Obsidian choose "Open folder as vault" and pick `docs/map`. The graph view then shows the areas and what uses what, one color per role (eight colors, so a ninth role repeats the first): the first build writes `.obsidian/graph.json` for that, and never again once the vault has one, so a role added or renamed later has no color until you delete that file (so the one role of a vault that 0.20.0 built for a workspace with no `repos:` block, which is now named `repo`). After the vault is known to Obsidian, this opens the index (macOS; `xdg-open` on Linux):

```bash
open "obsidian://open?path=<absolute path of the workspace>/docs/map/MAP.md"
```

Opening an app on the person's machine is their step: give them the line, or run it when they ask for it.

## 5. Limits

- Token counts are estimates: bytes divided by 4.
- A change inside a file git does not track yet is not seen by `check`; a new or removed file name is. A repo that is not under git, and a role folder that git ignores, is compared by file names, sizes and change times.
- A workspace is someone's files: the tool tells git not to take a plain folder for a repository and to start no file-system monitor (git 2.38 or later knows the first setting), and it follows no link out of the workspace. It is still a tool for a workspace you would run `git status` in.
- A file over 400,000 bytes is listed and not read. Images, fonts, archives and other binary files are counted only. Lock files are left out. In a git repo an untracked file under `node_modules`, `dist`, `build`, `.next`, `vendor` or another dependency, build, cache or editor folder is left out until git tracks it. In a folder that is not under git, a folder below it that holds a `.git` is listed by its own git, so what it ignores is not read. In a git repo a submodule, or another repository below it, is one entry for git and is left out: name it as a role to map it.
- Named and never read, in any letter case and at any depth, because the name says the file holds a login, a token or a key: `.env`, `.env.*`, `.env-*`, `*.env`, `.envrc`, `.npmrc`, `.yarnrc`, `.yarnrc.yml`, `.netrc`, `.pypirc`, `.curlrc`, `.wgetrc`, `.pgpass`, `.git-credentials`, `.htpasswd`, `id_rsa`, `id_dsa`, `id_ecdsa` and `id_ed25519` with any ending, `*.pem`, `*.key`, `*.p12`, `*.pfx`, `*.jks`, `*.keystore`.
- What a note can still hold of a file's text: the first comment line of a code file, copied as text, and the names a file declares (an export, a route without its query string, a table, a heading, a key of a JSON, YAML or TOML file that has the shape of a name). A code file ends in ts, tsx, js, jsx, mjs, cjs, mts, cts, vue, svelte, astro, go, rs, py, sql, sh, bash or zsh: no comment is taken from any other file, so Kotlin, Swift or Java source is listed with no description. Also the `description:` line of a markdown file's front matter (copied as text, also into `MAP.md` for an area's `README.md`, `SKILL.md`, `index.md` or `AGENTS.md`), and the name of a `package.json` with its script names that have the shape of a name. A secret written in one of those places is in the note: say so before the person commits or shares the vault.
- Not run in Codex or Cursor (`docs/hosts.md`).
