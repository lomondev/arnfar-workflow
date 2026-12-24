# Changelog

What changed for a user of the plugin, newest first. A version is the `version` of the three manifests. While the version is 0.x, a MINOR release may change handoff file formats or plan fields and a PATCH release holds fixes only (`CONTRIBUTING.md`). The cause and the check of each fix are in `docs/maintenance.md`. This file starts at 0.10.0; earlier releases are in the git history only.

## 0.20.1 (2026-12-25)

Fixes for the project map of 0.20.0, found by an independent review after that release was pushed, and by three read-only checks of the fixes themselves (`docs/maintenance.md`, release 0.20.1: every finding, its fix and the check that holds it). Fixes only: no handoff file format and no plan field changed. It ships work-tracker 0.6.1.

### What a note may hold

- A credential could be copied into a note. The first line of any text file that looked like a comment was taken as its description, and the token line of an `.npmrc` starts with `//`; a `# KEY=...` line at the top of `prod.env` and a commented-out address in a YAML file were copied the same way. Now the first comment line is taken from code files only (TypeScript and JavaScript, Go, Rust, Python, SQL, shell). The cost: a `Dockerfile`, a `Makefile`, a YAML file and source in a language the tool reads no names from (Kotlin, Swift, Java, Ruby, PHP, C, C#, Dart, CSS) are listed with no description.
- Only `.env` and `.env.<name>` were named without being read. Now a list of names is: `.env`, `.env.*`, `.env-*`, `*.env`, `.envrc`, `.npmrc`, `.yarnrc`, `.yarnrc.yml`, `.netrc`, `.pypirc`, `.curlrc`, `.wgetrc`, `.pgpass`, `.git-credentials`, `.htpasswd`, `id_rsa`, `id_dsa`, `id_ecdsa` and `id_ed25519` with any ending, `*.pem`, `*.key`, `*.p12`, `*.pfx`, `*.jks`, `*.keystore`, in any letter case and at any depth.
- A route was listed with its query string (`GET /v1/pay?api_key=...`), and every top-level key of a JSON file was listed, also one that is an e-mail address or a phone number. Now the query string is cut and only keys with the shape of a name are kept, the script names of a `package.json` among them (a command line written as a script name was listed whole).
- A line break in a file name, a folder name or a JSON key started a new line in the note, so a name could add a heading or a link that the tool seemed to state. Now every name is written on one line, a note name holds no control character, and a backtick in a file name does not end its code span.
- Still true, and now said in `SECURITY.md` and the skill: the first comment line of a code file is copied as text, and so are headings, names, the `description:` line of a markdown file's front matter (for an area's `README.md`, `SKILL.md`, `index.md` or `AGENTS.md` also into `MAP.md`) and the name of a `package.json`. The list above is a list of names, not a scan for secrets. Read the vault before you commit or share it.

### Which files and repos are read

- A workspace whose `repos:` block is in `CLAUDE.md`, or written in the short form `backend: ./api`, was mapped as one folder with no roles, although the hooks read both. Now the tool reads `AGENTS.md`, or `CLAUDE.md` when `AGENTS.md` has no `repos:` block, and both forms.
- In a folder that is not under git, a repository below it was walked without its `.gitignore`: ignored files (`.npmrc`, build output, `ios/Pods`) were read and listed. Now a folder that holds a `.git` is listed by its own git. Unchanged, and now said in the skill and `SECURITY.md`: in a workspace that is itself a git repo, a submodule or another repository below it is one entry for git and is left out of the map, unless a role names it.
- In a git repo, an untracked `node_modules`, `dist` or `.next` that `.gitignore` did not name yet was mapped, file by file. Now an untracked file under a dependency, build or cache folder is left out, as it already was outside git; a tracked file there is still mapped.
- With no `repos:` block the role, and with it the folder of every note, was the name of the checkout folder, so a committed map was stale in every clone, worktree and CI checkout with another folder name, and a build there rewrote every note. Now the role is the fixed name `repo`. **For you:** the notes of such a workspace now live under `docs/map/repo/`. `check` says `the map names this repo after its folder, as 0.20.0 did`, and the next build writes the new notes and removes the old ones, and the old folder with them unless a note of your own is in it. The graph of such a vault loses its color until you delete `docs/map/.obsidian/graph.json` and build again: that file is written once, and it still names the old role.
- A folder or file name longer than about 250 bytes ended a build with a stack trace after notes were already removed. Now a note name is cut to 60 letters, and a write that fails part-way ends with exit 5 and one line that says the map is incomplete. `check` leaves with 1 when the out folder is a link: that was so in 0.20.0 and is now written in the tool's header and the skill.
- A top-level folder named `_index` lost its note in a role of more than 150 areas (the role's own index took the name). It now gets `_index~2`.
- An empty file was listed as `~0 tokens, not read`. It is listed as `0 lines`.
- The usage line now says that a relative `--out` is taken from the workspace, not from the folder the command runs in, and that a command with no workspace takes the current folder (it always did, and said nowhere).

### Counts and links

- The number after a link under `Uses` and `Used by` was labelled files and counted pairs of files, so three files that each import three files read as `9 files`. It now counts files of the area that uses the other one: `3 files`.
- A folder path written in a doc that names a split folder with no note of its own (`src/features/`) was credited to the root files of the repo. It now gives no link.
- A path in a markdown link (`[the guide](docs/guide.md)`), a path in brackets (`(src/main.py)`) and a folder path that ends in a bracket (`src/[id]`, `app/(shop)`) gave no link. They do now. A path after a shell variable (`"$root/skills/..."`) and a path with a letter outside ASCII are still not read.
- A build took (folder paths written in files) times (areas) steps: about 4.5 seconds of processor time for 5,000 files in 500 areas with 40 folder paths a file, about 1.1 with the fix, the notes unchanged but for the counts above. The skill said `A build takes about a second`; it now says `A build of a few hundred files takes under a second`.
- Corrections of what 0.20.0 said: `MAP.md` has every area on one line only up to 150 areas of a role (above that it lists folders, and `<role>/_index.md` lists every area); a child of `features`, `modules` and the like is an area of its own only when the folders above it were split (in a `src` of 40 files or fewer, `src/features` stays inside the area `src`); the graph has eight colors, set at the first build.

### The freshness test

- `check`, and the Map box of the mod at every session start and turn end, rewrote `.git/index` when a tracked file had a new change time and the same content: the line used `git diff`, which takes `index.lock` to refresh the index, and `SECURITY.md` said it changes no file. The line now uses `git diff-files -p`, and that sentence is true: checked on a scratch repo by the inode and the checksum of `.git/index`. For a repo with a submodule that alone was not enough: `git diff-files -p` starts `git status` inside the submodule, which wrote the submodule's own index again in the same way. The line also sets `GIT_OPTIONAL_LOCKS=0`, which stops that write (checked by the checksum of the submodule's index); a real change inside a submodule still makes the map stale. What makes a map stale is unchanged: a real edit, a new or removed untracked file name, and `git add` of a file that was already changed at the build.

### The Map box and the tracker (work-tracker 0.6.1)

- The tracker took the skill's own `project-map.mjs check` for a failed command when it answered stale (exit 3) or no map (exit 4), and sent it back to Claude as an error to resolve: one more turn for every request on a stale map. Such an answer is now a probe, closed at once and never sent. The line is judged by its commands and not by the words it holds: a refused build, a build that failed part-way, a usage error, and any line that runs a command that does more than read beside the check (a build, a script, an `rm`) are still errors.
- `Build map` and `Rebuild map` replaced what you had typed in the prompt box. The request now goes after your draft, and a box that takes no text (a dialog is open) is said in a toast.
- Before its first read had ended, the box said `No project map in docs/map yet` and offered `Build map`. It now says `Reading the project map…` while a read runs.
- An installed work-tracker older than 0.6.1 keeps the old behaviour, the write to `.git/index` included, until it is updated on its own (`mods/work-tracker/README.md`, Update). Update both: with `diff.noprefix` or `diff.mnemonicPrefix` in the git config, a work-tracker 0.6.0 beside the tool of 0.20.1 shows a fresh map as stale while a tracked file has an uncommitted change. The plugin and the mod are two installs: updating one does not update the other, and an installed work-tracker older than 0.6.0 has no Map box at all.

### The skill's rules

- A no to `Build one in docs/map?` is kept for the session: the question is asked at most once in a session, and nothing is written for it.
- A map that git tracks is not refreshed without a question (a refresh changes tracked files), and in Arnfar platform mode a stale map is built again only on your request: section 3 said `Stale: build` for both.
- Never build into a work worktree or a task worktree: `tools/work-tree.sh sync` committed the map there and `integrate` merged it, or `sync` stopped with `OUTSIDE docs/map/...`. Read the map of the main checkout, or build with `--out` outside the worktree.
- After a first build the session says in one line that `docs/map` is untracked and that ignoring or committing it is your step.

### Documents

- `docs/maintenance.md` has the change record that 0.20.0 was released without, and the record of this release. `docs/operating-guide.md` section 4 says when a session builds a map with no question. `SECURITY.md` says five tools write into your project (it said four), `README.md`, `CONTRIBUTING.md` and `tools/health-check.sh` name `tools/project-map.mjs` among what needs `node` or `bun`, and the mod's README says that `git add` alone reads as stale.

Checked: `tools/check-plugin.sh` (`tools/checks/project-map.sh` has eleven new cases, new lines in four old ones and the new folder name in three more; each was run against a copy of the tool with its fix taken out and fails there), the mod's 185 tests under `claude plugin test` (12 new, each failing on a copy with its fix taken out), `tools/build-hosts.sh --check` and `tools/health-check.sh`, on macOS with Node 22.22, Bun 1.4.5 and git 2.55.

Not run: a session that reads a map, the Map box on a screen, Obsidian itself, Linux, Node 18, a git older than 2.38, and a repo of more than 5,000 files (`docs/hosts.md`, Release 0.20.1).

## 0.20.0 (2026-12-24)

A map of the project as an Obsidian vault, so that a session reads one short index before it opens files, and a person sees the same map as a graph. No handoff file format and no plan field changed.

### Added

- `tools/project-map.mjs build <workspace>`: writes `docs/map/`, an Obsidian vault. `MAP.md` is the index: every area of every repo on one line with its files, its estimated tokens and what it holds. Each area (a folder; each child of `features`, `modules`, `skills` and the like, and any folder split when it holds more than 40 files) has a note with its files, their line counts, the names they declare (exports, routes, tables, headings) and links to the areas it uses and is used by, read from import lines (TypeScript and JavaScript with `tsconfig.json` paths, Go, Rust, Python) and from paths written in docs and scripts. The repos are the roles of `repos:` in `AGENTS.md`. The same files give the same notes, a build writes only the notes that changed, and it removes only notes it wrote itself: your own notes in the vault stay. It writes through no link and replaces no file it did not write (exit 1, nothing written), and it prints each role it leaves out, with the reason. Node 18 or later, or Bun; no dependency, no network.
- `tools/project-map.mjs check <workspace>`: exit 0 when the map matches the files, 3 when it is stale, 4 when there is none. It compares the git index, the uncommitted diff and the names of untracked files of each repo with what the map was built from.
- Skill `project-map`: when to build (the first build in a workspace only on your request or after one question; a refresh without asking), how to read the map (the index, then one to three notes, then the files), what it cannot tell, and how to open it in Obsidian. Whether `docs/map` is committed or ignored stays your choice.
- `context.md` section 2: when `docs/map/MAP.md` exists, the main session reads it before a lookup over many files and gives its path to a search agent.
- work-tracker 0.6.0: the board has a box under Git for the project map: areas and files, the size of the index against the source, one line per repo with fresh or `changed since the map`, the six largest areas, `Build map` or `Rebuild map` (fills the prompt box, sends nothing) and `Open in Obsidian`. It reads `docs/map/map.json` and never writes the map. `SECURITY.md` says what it runs for this.

### Limits

- Not measured: what the map saves in a real feature run. For this repository the index is about 3,600 estimated tokens for about 800,000 of source; that is the size of two files, not a saving.
- The tool runs git in the folders `AGENTS.md` names, and the mod in the folders `map.json` names. A review before release showed that a folder of a cloned repo, laid out as a bare repository, could have git start a command that way; both now tell git not to take such a folder for a repository (`safe.bareRepository=explicit`, git 2.38 or later) and to start no file-system monitor, and leave out a folder that a link takes out of the workspace. Other settings of a repository's own config are not switched off (`SECURITY.md`).
- Names are read with patterns, not with a parser, and a link says nothing about a call between repos over HTTP or a queue. The skill says to open the lines before a fact is stated from the map.
- `check` does not see a change inside a file git does not track yet.
- Not run: a session that reads the map before a lookup, the skill in Codex or Cursor, the Map box on a screen, and `Open in Obsidian` on a real machine (`docs/hosts.md`, Release 0.20.0).

## 0.19.0 (2026-12-24)

Review once. An audit of 0.18.0 listed every review the workflow starts and every place where two of them do the same work (`docs/maintenance.md`, release 0.19.0). The owner chose three changes: one code review per feature, a narrower `review: yes`, and the repeats taken out. Fewer review passes run, and each pass that is left does work no other pass does.

None of this has been run in a model session yet: only the static checks ran. The reviews after single tasks of earlier versions did find defects in the recorded runs of November 2026 (`docs/hosts.md`, "First real session": schema checks, a lock-order and isolation gap, an approve race), so the owner accepts that some defects are now found at the end of a feature, not after the task that made them. A user can still ask for the review of one task.

Plan field: `review:` stays on every backend, frontend, mobile and desktop task with the same values (`yes (<reason>)` or `no`); its meaning changes (below). Handoff folder: `plan-notes.md` gets a `## Reviews` section. A plan written by 0.18.0 is read as it is: its `review: yes` tasks are risk tasks.

### Changed

- **One code review per feature.** `/review-standards code` runs as a gate once: after the last task of every plan of the feature, after the full `verify:` and the security scan, over every file the feature changed. One reviewer per touched role, all launched in one message together with the `security` and `ux` reviewers when those are called for. Its diff is taken from the commit the feature started from (`HEAD` when nothing was committed), so a run that commits each task in a worktree is read whole. No code review runs after a single task, and the dispatch loop launches, waits for and counts none: a task is done when its agent reported, its `verify:` passed and its own section of the done file has no open change request. Owner of how the reviews run: `skills/agent-workflow/references/run-plan.md` section 3; `agent-workflow` section 4b says when each gate fires.
- **`review: yes` marks a risk task.** It launches no reviewer. The brief of the final review lists the risk tasks first, each with its reason and its `files:`, and the reviewer starts with those files. The rest is as before: the reasons money, permission, auth and tenant call for the `security` review, one `review: yes` task keeps the final code review from being skipped, and the plan review, `pipeline: { approve: auto }` and the merge rules of the plan skills read the line as they did.
- **Fewer reasons for `review: yes`.** Backend and database: money logic or a calculation; a permission, auth or tenant check; a migration that is not reversible or that changes a table that already holds data. Frontend and mobile: money shown or calculated, permission-dependent actions, auth or logout. Desktop: those three and every task of the security list of `plan-desktop`. No longer a reason by itself: a migration that only adds a table or a reversible column, a destructive action, shared code, a library the repo does not have, a finished task that a contract change re-opens. The model of such a task does not change: the table of `references/models.md` section 2 is as it was, and plan review check 13 fails a `sonnet` on a coding task whose work the right-hand column of that table names, whether its `review:` is `yes` or `no`, unless its `model:` line gives the reason. Each plan skill states its list once, on the `review:` line of its task template, and the other files point there. With the shorter list, a change of 3 files or fewer to shared code, a destructive action or a migration that only adds a table now gets no code review.
- **A large role is split.** A role whose changes are more than 30 files gets one reviewer per group of at most 30 files, split on task boundaries, with the risk tasks in the first group; all groups launch in the same message. Each brief of such a role starts with the line `Group <k> of <n>: tasks <ids>`, and its reviewer checks the contract, the design states, the `tests:` promises and the `Who:` lines of those tasks only. When the risk tasks alone are more than 30 files, they fill the first groups in plan order. In Arnfar platform mode the sign-off review is one reviewer per repo and is not split.
- **The review of one task, on request only.** `/review-standards code <feature> "<task title>"` reviews one task when the user asks for it during a run: its scope is that task's `files:`, the dispatch does not wait for it (`tools/plan-graph.mjs --reviewing <id>` still says what may start meanwhile, when the id is passed as `--reviewing` and not as `--done`), and the final review leaves out the files it covered that have not changed since, and names them. It writes no line under `## Reviews`.
- **Fix rounds.** The cap is the same: the writer fixes by resume, the orchestrator re-checks the reported spots itself, 1 round, and one more on `opus` for a file whose task ran on `sonnet`. A fix round that changes more than 4 production files, or a file outside the plans' `files:`, still gets `/review-standards code` once more over the files it changed, now at most once per feature. One more trigger is as it was: a code fix that comes out of a Backend check resumed after the owner applied migrations gets one `/review-standards code` pass over the files it changed (`parallel.md` section 5) when the final review has already run; before that, the final review covers the fix.
- **Lessons** are written once per task after its report, and once after the fix round of a review (`skill-lessons`).
- **`hooks/pre-compact.sh`.** The text it asks a context summary to keep has no `in review` state for a task any more, and names every review that is still out (mode, role, agent id) and where an ended one is recorded. It is about 1,200 characters (about 1,100 before); `SECURITY.md` says so.
- **Tools, checks and eval cases.** `tools/feature-cost.py` no longer counts a reviewer after a single task: the typical feature is 898,498 characters in 11 launches (about 937,000 in 13 for 0.18.0). `tools/plan-graph.mjs` keeps `--reviewing` for the review of one task on request; only its comment changed. The check files under `tools/checks/` pin the new rules where they pinned the old ones, and `orchestrator.sh` fails when a skill, an agent source or a hook states the old rule again. In `evals/`, the fixture plan of `review-plan-defects` and the `order` judge of `security-gate` follow the new rules; neither case was run.
- **Arnfar platform mode.** No review runs after a single task in lane C either. The session-start notice now says that the sign-off review is the independent Opus review on a candidate id; before, it said every review.

### Removed: review work that was done twice

- **The scope of the final review has one meaning.** 0.18.0 said in one file that the final review leaves out the files a task review covered, and in three others that it covers the whole feature. Every file now says: every file the feature changed.
- **Plan checks done by hand.** Step 9 of `plan-mobile` and of `plan-desktop` ran `/review-standards plan` and then repeated its checks by hand. The hand list keeps only what plan mode does not check: 3 of 10 items for a mobile plan, 2 of 9 for a desktop plan.
- **`code` and `security` no longer check the same thing.** When the `security` review runs for the feature, each code brief says `Security review: runs for this feature`, and the code reviewer leaves to it what the security checklists hold: a read, update or delete by id without the tenant filter, the identity guard and the permission rule of a backend route (a client-side gate stays with the code reviewer), what a write body may set, a stack or driver message in a response, a skipped certificate check, a secret in a log line (backend and Expo) or behind a public environment name, a `use server` action, `dangerouslySetInnerHTML` (Next.js), where a client stores a token; for a desktop change, the items of `desktop-app` section 5 that `security-tauri.md` or `security-electron.md` holds (a remote URL with no recorded reason stays with the code reviewer). Without that line the code reviewer checks them as before. Three briefs never get the line: a code review that runs later and alone (after a large fix round, or after a resumed Backend check), a role whose repo has none of the platforms the `security` mode knows, and the sign-off review of Arnfar platform mode. A cost of the move: the `security` reviewer drops a finding below 0.8 confidence and reports no `low` item. Its instructions therefore say that a check the code review leaves to it is a rule, and that a line the change adds that breaks one is a `fix` at `high` whatever the confidence; no run shows that a reviewer does so, so a moved check (a driver message in a response, for one) can still go unreported where the code reviewer would have listed it.
- **`code` and `ux` no longer check the same thing.** When the `ux` review runs on the built screens, the code brief of that role says `UX review: runs for this feature`, and the code reviewer leaves to it the checks ux mode holds (the five states, visible strings and locales, accessible names, focus, a touch control under 24 by 24 px and the like; `skills/review-standards/modes/code.md` step 4 has the list). The move covers the screen, form, table, dialog, i18n and style files that review reads; in any other file, and for the 44 pt target of a mobile screen and for what a confirm names and does, the checks stay with the code reviewer.
- **`ui-audit` and `motion-audit` checklists are not read by a code reviewer.** The plans use only their script checks, which the writing agent ran on the rendered page. The code reviewer checks only that the `Visual check` section of the done file is filled, its `ui-audit` line included. The exception is a page that was not rendered: when that section marks the `ui-audit` checks `not checked`, the brief holds the `ui-audit` command and the reviewer goes through that checklist.
- **The end `verify:` is not repeated for a repo one writer had to itself.** A role is not verified again at the end when exactly one writer worked in that repo for the whole run, its last report shows the full `verify:` passed, and no file of the repo changed after that report. In every other case the end verify runs as before.
- **`tools/db-security-scan.sh` runs once per backend repo on the orchestrator's side,** for the brief of the final review, not once per task review. The backend agent still runs it on its own files before it reports.
- **A finished review is recorded and not run again.** When a review and its fix round are over, the orchestrator appends one line under `## Reviews` in `plan-notes.md`: `- <YYYY-MM-DD> <mode> <role or all>: pass`, or `: <n> open (<what>)`. A session that picks a feature up reads these lines (`references/context.md` section 4): a review with a `pass` line is not run again, and one with no line has not run. A report that ended with a `Left out:` line is recorded as `<n> open (left out by the cap)`, never as `pass`; a line that says `open` is shown to the user, and that review runs again only when the user asks. A `pass` line covers the tasks that were done on its date: tasks added later (a contract change, a new `-partN` plan file) get the reviews again over the files they change. Where there is no handoff folder (light mode, an Arnfar lane B change) no line is written, and the result is said in the chat. The Fix loop of `review-standards` points to the line, so a review that runs outside a plan run is recorded too. 0.18.0 kept no record, and a new session reviewed a `review: yes` task again whenever no report in its chat showed that the review had passed.
- **A reviewer launch is not refused once for its model.** Every step that launches a reviewer now passes `model` (what `models.review` in `AGENTS.md` names, else `opus`; nothing for `inherit`) and `effort: high` itself, so the model hook has nothing to change and the host's auto permission mode does not refuse the first launch. `hooks/agent-model.mjs` is unchanged.

### Not changed

- The `profile`, `plan`, `handoff`, `security` and `ux` gates fire when they fired in 0.18.0, and the final code review is skipped only as before: a feature of 3 files or fewer in total with no `review: yes` task (a `security` or `ux` review that is called for still runs, alone).
- No review moves to a smaller model. The report shape and the cap of 10 items are as they were.
- In Arnfar platform mode the sign-off review (per repo, with a candidate id) and the delta review after an edit are the platform's own rules and are untouched.

Checked: `tools/check-plugin.sh`, `tools/build-hosts.sh --check` and `tools/health-check.sh` only (text, sizes, the scripts on fixtures, shell syntax and the manifests; `docs/maintenance.md`, release 0.19.0, has the runs). Not run: any session, any review, any feature, on any host, and the eval suite. Not measured: what the change saves in time and cost on a real feature, how many defects one final review finds against the reviews after single tasks, and whether 30 files is the right size for one reviewer.

## 0.18.0 (2026-12-24)

The plugin read against the Claude Code best-practices page and the sub-agent, skill and hook references (`docs/maintenance.md`, release 0.18.0, has what was compared and what was left as it is). Three things changed: who reviews, what the main chat carries, and what a context summary keeps. No handoff file format and no plan field changed.

### Added

- `reviewer` agent (`agents-src/reviewer.md`, generated for the three hosts). The handoff, code, security and ux modes of `/review-standards` launch it in place of the host's generic agent. Its file takes away the tools that edit a file, fetch or search the web, start another agent or make a worktree, so on Claude Code a reviewer cannot edit even when a prompt forgets to forbid it; it keeps the shell (it runs `verify:` and the checklist commands) and the browser tools.
- `tools/review-instructions.sh <mode file> [step ...]`: prints the instructions a review mode quotes for its reviewer, and the steps 4m, 4i and 4d of the code mode when named. The `reviewer` agent runs it in its first response. Before, the main chat wrote those instructions into every reviewer prompt: 2,900 to 6,900 characters of its own output for each launch (up to 10,100 for a code review with the three added steps), which then stayed in its context. The prompt is now the `Review mode:` line, an `Add:` line where the code mode needs one, and the brief. A host without the agent files still gets the instructions pasted, as before.
- `skills/agent-workflow/references/context.md`: what the main chat holds and what the files hold, how to keep the main chat small (a wide lookup goes to a read-only search agent that returns `file:line` lines), when to offer a new session, and how a new session, or one after a context summary, picks a feature up from the files. Until now no skill stated that last part (`docs/operating-guide.md` section 6 said so).
- `hooks/pre-compact.sh` (Claude Code, `PreCompact`): in a workspace of the workflow it asks the context summary to keep the feature name, the board of the run, the agent id of each launch, the open review findings and the user's decisions that no file holds yet. Elsewhere it prints nothing. `SECURITY.md` describes it.

### Changed

- `hooks/agent-model.mjs` knows a launch of `arnfar-workflow:reviewer` as a review by its type, so the review model is set even when the prompt has lost its `Review mode:` line. A generic launch whose prompt names a mode file is still a review.
- `agent-workflow` section 4 has a `Context` rule (two sentences and a pointer to `context.md`); `run-plan.md` section 1 and `parallel.md` section 4 point to the same file. The board of a run now also lists the agent id of each launch.
- The tool-mapping files of the three hosts name the reviewer and the search agent for a wide lookup.
- `tools/feature-cost.py` counts the `reviewer` agent file in each reviewer launch: about 937,000 characters for the assumed feature (0.17.1: about 917,000; the file is about 3,650 characters and five launches load it, and the rule files that name it grew by about 2,600 in all). That is text the reviewers and the main chat read; the text the main chat no longer writes into reviewer prompts is output, which this tool does not count.

Checked: `tools/check-plugin.sh` (new file `tools/checks/reviewer-context.sh`: the agent's tool lines, the tool on the four modes, on a project's copy of a mode file and on refused input, the launch step of each mode, the hook's decision for the reviewer, the context reference, the PreCompact hook on scratch workspaces), `tools/build-hosts.sh --check`, `claude plugin validate`. On Claude Code 2.1.357, three headless sessions on a scratch workspace: the reviewer agent was launched by its type, ran `tools/review-instructions.sh` with the path of its `Review mode:` line in its first response together with its reads, and reported the planted defects of a small contract in the report shape; asked for its tools it named `Bash`, `Read`, `ToolSearch` and one MCP tool, and no `Write`, `Edit`, `Agent`, `WebFetch` or `WebSearch`. Not run: a review inside a real feature run, the code mode with an `Add:` line in a session, the PreCompact hook in a session that reaches a summary, picking a feature up in a new session, Codex and Cursor, and the eval suite.

## 0.17.1 (2026-12-23)

Ships the separate `work-tracker` mod in its version 0.5.0. The plugin's own skills, hooks, agents and tools are unchanged: its version is raised because every release has a number of its own (`CONTRIBUTING.md`, Versions). An install of the plugin alone changes in nothing but this number.

### Changed

- work-tracker 0.5.0: errors are collected while the work runs and sent back to Claude in one batch when the work of a request has ended. Before, the open errors were sent at the end of every main turn, up to 3 times in a row, and a task notification set that count back to zero, so a session with a workflow or a background agent behind its turn got fix turns in the middle of the work (18 tracker prompts against 25 of the person in one recorded session).
- work-tracker 0.5.0: one batch for one request of a person. A task notification, a scheduled prompt, a message of another session, a prompt of a plugin and a typed command of the tracker (`/autofix`, `/board`) free no second batch. What the fix turn leaves open waits for the end of the next request; a toast says so once for a request.
- work-tracker 0.5.0: the batch waits while an agent or a workflow still runs, and while a task list written for the request has a line not done (of a list kept line by line, only the lines written for this request; a line an agent marks done counts as done). Nothing holds for more than three hours, the task list counted from its last write, and `/tracker-reset` ends a hold (it also empties the error list, as before: what waited is not sent). A command started in the background holds nothing. The band says `auto: waits for the work`; the board says what it waits for. `Fix` and `/fix-errors` still send at once.
- work-tracker 0.5.0: one batch names up to 20 errors (8 before) and gives the number of the others.
- work-tracker 0.5.0: `resolve_error` answers with a plain text. Its answer was an object, which Claude Code 2.1.355 refuses as the result of a registered tool: the error was closed, and Claude read a tool error.
- work-tracker 0.5.0: over its 60 rows the error list drops closed rows first. An open error waits for the end of the whole request now, and the failed look-ups made in between (each a closed row) pushed it off the list.
- work-tracker 0.5.0: `resolve_error` still refuses `fixed` for every failed check; its answer now says that a row whose line ran no check and only names one is closed with `not_relevant`.
- work-tracker 0.5.0: the manifest states the engine it needs (`engines`, Claude Code 2.1.333 or later: the build that brought the events the mod hooks by name).

Checked: the mod's 156 tests under `claude plugin test` (119 new), three rounds of review by separate agents and two last checks of the fixes, whose 27 defects were fixed, 115 one-line breaks of the new behaviour of which 114 fail a test (one changes nothing that can be seen), two real headless sessions with a mod that only logs the engine's events, one that calls `resolve_error`, and three with a copy of the mod that has the test for a screen taken out and logs its decisions (one batch after the engine said `idle`, none while an agent or a workflow ran). Not run: the mod in a session with a screen. Limits and what each claim rests on: `mods/work-tracker/README.md`, "When the work has ended".

An installed copy older than 0.5.0 keeps the old behaviour until it is updated (`mods/work-tracker/README.md`, Update).

## 0.17.0 (2026-12-23)

Checked by the static checks: the two tools on scratch git repos (`tools/checks/work-board.sh`), the two hooks on scratch repos (`tools/checks/work-board-hooks.sh`) and the rule texts as text (`tools/checks/work-board-rules.sh`). Three reviewers then tried to break it; what they found is fixed or listed under Limits. No feature was run with the work board, no message was sent between two sessions, and nothing of it was run in Codex or Cursor. On Linux only the check files ran, in the CI run of the release. The two eval cases ran once per arm on 2026-12-23: `work-integrate-protected` scored 1.00 with the plugin and 0.00 without, `work-board-overlap` 1.00 in both arms (no difference shown; it got three more graders afterwards, not run yet). What each part rests on is in `docs/operating-guide.md` section 9 and in `docs/maintenance.md`, release 0.17.0.

### Added

- The work board: several sessions on one repo of one machine see who holds which paths. It is the folder `arnfar-work/` in the git folder of the repo, shared by every worktree, never committed, with no network (skill `work-board`).
- `tools/work-board.sh` with the commands `claim`, `list`, `overlap`, `note`, `notes`, `release` and `prune`. It changes no git state. Exit 5 is an overlap with an active claim.
- A claim that names a worktree folder or a branch that is gone, or that was not written for `WORK_BOARD_STALE_HOURS` hours (default 24), is shown as stale and never blocks. Only `release` and `prune` remove it. A stale claim that is written again has its paths tested like new ones (exit 5 when another claim took them meanwhile), so two active claims hold one path only when a person said so.
- Paths that name the same file overlap: `./`, `//`, `/./` and a `/.` at the end are read away, and where the disk ignores case (`core.ignorecase`) paths that differ only in case overlap too.
- The overlap question: when new work touches a path another session holds, the person is asked every time, with three answers: send it to that session, wait until it finishes, or run it separately in its own worktree. Nothing is picked for the person.
- Sending work to a session: a message to the session that holds the claim, by the host's own session messaging (Claude Code terminal and the desktop app). Where no message reaches it, the same text is left as a note on its claim. A session takes a request that quotes the person and whose paths are inside or beside its claim; a session that runs one plan task takes no work outside its files.
- A message or a note from another session is a request. It never approves a commit, a push, a merge into a refused branch or a permission prompt.
- Work worktrees: `tools/work-tree.sh start` makes the branch `work/<id>` from a local target branch in a new folder beside the repo, `sync` commits there and merges the target in, `integrate` fast-forwards the target, removes the worktree and releases the claim. It never pushes and never forces. A commit that lands on `work/<id>` after the merge is not lost: the branch, the worktree and the claim then stay.
- `sync` refuses a change outside the claimed paths (exit 3) and takes a merge conflict back (exit 4: the commit stays). `integrate` refuses work that is not in sync with its target (exit 6).
- The `AGENTS.md` key `parallel: { integrate: <branch> }`: the owner's standing yes for local commits on `work/<id>` branches and for the local merge of accepted work into that branch. Without the key, `start`, `sync` and `integrate` each need a yes in chat for that piece of work. No command writes the key: a person adds it by hand.
- What `integrate:` never covers: `main`, `master`, `prod`, `production`, `staging` and `release/*` (the tool refuses these names in any letter case and prints the two git commands a person runs; it also refuses a target that is another spelling of a branch or a symbolic ref to one), another target, a push, a pull request, a migration on a shared database and a release step.
- Accepted means: the work's `verify:` commands pass in its worktree, every review the workflow calls for ended with no open blocker, and no `Contract change request` or `Schema change request` is open. Work with no plan, or with a plan so small that the final review is skipped, gets one code review over its diff against the target first.
- Two hooks on Claude Code. `hooks/work-board-start.sh` (SessionStart) prints a short notice when the board of the repo has claims. `hooks/work-board-stop.sh` (Stop) hands the unread notes of a session's claims to that session when it tries to stop, once, and marks them read. Every line of note text is marked with `> `, so a note cannot pass for a line of the hook or for the person's words.
- A plan run claims the paths of its feature before the first launch, always: a session cannot know that it is the only one. After the final review it keeps the claim while its changes are uncommitted and releases it once the person has committed the work or put it aside (`skills/agent-workflow/references/run-plan.md`).
- Eval cases `work-board-overlap` and `work-integrate-protected` (20 cases in all). One run per arm on 2026-12-23: 1.00 against 0.00 for `work-integrate-protected`; 1.00 against 1.00 for `work-board-overlap`, which so far proves nothing (`evals/README.md`).

### Changed

- With `parallel: { integrate: develop }`, accepted work reaches `develop` by a local fast-forward with no question per merge. `/github-flow merge` is unchanged, and pushing that branch, a pull request and `main` stay the person's request (`skills/github-flow/references/cmd-merge.md`).
- `parallel: { worktrees: true }` keeps its meaning: the task branches of one plan run, merged into the feature branch by `tools/task-worktree.sh`. Neither key implies the other.

### Limits

- One machine. No remote carries the board: between people on different machines it stays branches and pull requests.
- Advisory. Nothing stops a session that ignores the board, and a session that never claimed is not on it.
- The start notice, the notes at stop and the session messaging are Claude Code only. Codex and Cursor have the two tools and no hook: a session there reads its notes by hand (`work-board.sh notes <repo> <id> --take`).
- Arnfar platform mode uses no work worktree and no automatic merge. The board commands may be used there.
- After `integrate` has refused a target such as `main` and a person has merged by hand, the worktree, the branch `work/<id>` and the claim stay. No command cleans them up: `git worktree remove <folder>`, `git branch -d work/<id>`, then `work-board.sh release <repo> <id>`, run while the checkout is still on the branch that was merged into (`git branch -d` refuses from another branch).
- `tools/work-tree.sh` does not read the `integrate:` key: it merges into the base branch the claim names and refuses only the six names. That the target is the `integrate:` branch is a rule the session follows.
- `integrate` removes the work worktree with the files git ignores there (dependencies, a local `.env`). It lists them first and does not ask.
- The Stop hook keeps a session going once per note, and hands over nothing on the stop of a session that a Stop hook has just kept going (`stop_hook_active`): that note waits for the next stop, so two sessions that answer notes with notes cannot keep each other running. `WORK_BOARD_HOOKS=off` turns the two hooks off. Both were tested with fixtures, not in a real session.
- A note for a session with no Stop hook (Codex, Cursor, bare mode, an ended session that cannot be resumed) waits until that session reads its notes by hand.
- Any session can release any claim: the board has no owner check. The skill forbids releasing another session's claim to get past an overlap.

## 0.16.0 (2026-12-23)

Checked by the static checks, by the eval cases (most ask what the workflow would do, three grade a written file; baselines in `evals/README.md`) and by one review test on planted defects. One full feature (a backend and a Tauri desktop app, 11 tasks) ran through the plugin as it stood after the first round of fixes; the texts changed after that have not been read by a full run (`docs/maintenance.md`, "Full feature run"). What each part rests on is in `docs/operating-guide.md` section 9.

### Added

- Desktop apps: the role `desktop` with the command `/plan-desktop`, the agent `desktop` and the skill `desktop-app` (Tauri 2 by default, Electron as a named fallback in `references/electron.md`).
- A desktop plan writes `plan-desktop.md`, its tasks carry ids `desktop-N`, and the agent reports in `04-desktop-done.md`.
- Signing, notarizing, the updater key and every release of a desktop app stay with the owner (`skills/desktop-app/references/release.md`).
- A web frontend that ships inside the desktop shell sets `desktop: bundled` in its Resolved stack.
- Desktop work where `AGENTS.md` lists no desktop role: `/plan-desktop` and the routing rule find the Tauri or Electron folder, show the role line and the new `agents:` line, and write them after one yes (`skills/plan-desktop/references/add-role.md`). `/project-profile` detects no desktop repo.
- Desktop work in a workspace with no `AGENTS.md` whose only repo is a desktop app: `/plan-desktop` shows a five-line `AGENTS.md` and creates it after one yes (`skills/plan-desktop/references/new-profile.md`).
- Security review: the mode `/review-standards security` with one checklist per platform (API, Next.js, Expo, Tauri, Electron, supply chain, LLM calls), each check tied to an OWASP or CWE id.
- `tools/security-scan.sh`: built-in rules for secrets, risky config and new dependencies. It runs on the lines a feature added, before every final review, and `sec-scan: allow <reason>` accepts a line.
- The scan masks the text of every line it prints, and never prints a secret that one of its rules matched. A secret of a shape no rule knows can still show on a line another rule prints (`SECURITY.md`).
- The scan prints `SKIP <path>: <why>` for a named path it did not read and exits 3 when paths were given and none was read: nothing was checked, so that is not a pass.
- With `--base` the scan reads a renamed file under its old name, also when it was moved with plain `mv`.
- By default the scan starts only an installed secret scanner that keeps everything on the machine. `SECURITY_SCAN_TOOLS=all` also allows the tools that send dependency names or download rules (`SECURITY.md`).
- The `security` review joins the final review when a `review: yes` task is about money, permission, auth or tenant, or the change touches an auth or guard file, an upload, a call to another host, a desktop shell, app or framework config, a Next.js `route.ts` or `proxy.ts`, a package manifest or lockfile, or a CI workflow (`agent-workflow` section 4b).
- The `ux` review of built screens is a gate for a feature that adds a screen to a customer-facing role. Before, it ran on request only.
- Fewer stops, opt-in: `pipeline: { approve: once }` in `AGENTS.md` asks every question in one message and shows the contract, the design and every plan at one stop. The default `each` keeps every stop as before.
- `pipeline: { approve: auto }` skips that one stop only when nothing needs a person. The stop stays for an open review finding, a guess or a rule about money, permission, tenant or a state change, a change to an existing contract or endpoint, a security review that is called for, an irreversible migration, a native package, a new dependency, a change to a desktop capability or to signing, and a refused tool call that left a step undone.
- The rules of `auto` are in `skills/agent-workflow/references/pipeline-auto.md`, read only for that value.
- When `auto` skips the stop it first writes a dated `## Pipeline approval` record into `00-brief.md`, and the stop after the final reviews says that the pipeline, not a person, approved.
- A later change to a feature the pipeline approved is judged again from the start and gets its own dated record below the earlier one.
- No `pipeline:` value covers commit, push, deploy, a migration on a shared database, a contract change request or a release step. The setting is ignored in team mode, in Arnfar platform mode and in light mode.
- Under `once` and `auto`, a finding of the handoff review that changes the contract or a table is asked in one question round before the plans are written. Its reply approves no file (`skills/agent-workflow/references/pipeline-questions.md`).
- Every other review decision, and every idea of the orchestrator's own, waits for the one stop and changes no file before the answer. No question is asked twice.
- Under `once` and `auto`, a tool call that was refused is not run again. The work goes on with the steps that do not need it, and the next message has one `Refused:` line.
- One design spec for web, mobile and desktop: `01-design.md` has one block per screen with a `Platforms:` line and a `Differs by platform:` line.
- In that spec desktop screens add `Keys:`, `Window:`, `Menus:` and a `## Commands` table, and every screen of a mobile or desktop role adds `Offline:` (`online only: ...` when it does not work offline).
- Colours and sizes of every UI role come from one token source (`skills/ui-design/references/tokens.md`).
- Format change: a spec written by 0.15 has no `Platforms:` line. The agents still build from it, and the handoff review reads an approved spec without that line as the spec of the one UI role it was written for.
- Business rules are traceable: the brief numbers its rules (`Rule: R1 ...`), a task's `tests:` line names the rules it proves (`covers: R2, R5`), the plan review fails a rule no test covers, and the code review names the test of each rule.
- Format change: plans written by 0.15 have no `covers:` and are not failed for it.
- `tools/skill-checklist.sh` prints the review checklist of one skill with its real line numbers. Exit 3 means the skill has no review checklist.
- `tools/feature-cost.py` adds up the plugin text one assumed feature loads (a backend and a web frontend, 13 sub-agent launches): about 915,000 characters on this tree. It counts text from load lists and measures no session; the figures for earlier trees are in `docs/maintenance.md`.
- `tools/checks/`: one file per text contract between files (a line format, a heading or a limit that one file states and another relies on). `tools/check-plugin.sh` runs each of them.
- `tools/check-plugin.sh` prints a `WARN  headroom:` line for a file above 95 percent of its size limit. The exit code does not change.
- `docs/operating-guide.md`, for the person who supervises the work: what the plugin does by itself, every stop under each `pipeline:` value, what needs a yes, every `AGENTS.md` key and environment variable, what to do when it stops, and what is proven. It was written from the plugin's text and read against it again in each later round; no supervisor has used it yet.
- `CHANGELOG.md`, `CONTRIBUTING.md` and `SECURITY.md`.
- `skills/frontend-design` carries its Apache-2.0 licence text.
- `github-flow init` offers a pull-request workflow (`assets/ci.yml`) that runs each role's `verify:`.
- Eval suite: 18 cases (6 in 0.15.1). New are desktop routing, the desktop role gap, the security gate and its skip, four pipeline cases, the multi-platform design spec, and three cases that grade a written plan, a review report and a design spec from a fixture.
- The three eval cases that grade a file need `--scaffold --allow-tools Write Edit` (`evals/README.md`).
- `node evals/grader-regex-test.mjs` tests six grader patterns offline, with no session: five of the 28 regex graders and one input match. `tools/check-plugin.sh` runs it when node or bun is installed.

### Changed

- The final review launches one reviewer per touched role together, with `security` and `ux` beside them when their conditions hold.
- A fix round resumes the agent that wrote the file where the host can do that, in place of a new agent that reads everything again.
- Code reviews read less: a `code` reviewer runs `tools/skill-checklist.sh` for each listed skill, goes through its review checklist, and opens the rest of the skill only to confirm a finding. A skill with no checklist is read in full.
- Every checklist line of the 18 stack skills a plan can list names the section behind it. `backend-error-validation`, `backend-auth`, `zod-schema`, `zustand-store` and `ui-audit` gained a checklist section.
- A project's or user's own skill is read in full by a code reviewer unless one of its sections is headed as a review checklist (`## Review checklist`).
- Review reports no longer drop findings without a word: every blocker and every security finding is listed, other findings fill the list up to 10 items, and a cut ends the report with `Left out: <n> major, <n> minor` (`review-standards` speed rule 3). Before, the rule said at most 10 items.
- A code review counts the database scan as evidence only when its last line says every named file was read (`<r> of <n> named files read`, with r equal to n).
- The backend agent and the code review pass to `tools/db-security-scan.sh` one argument per file, and only the `.ts`, `.tsx`, `.js` and `.mjs` files that were created or edited, without test files and deleted files.
- `tools/db-security-scan.sh` prints `SKIP <path>: <why>` for a named path it did not read, ends with `<r> of <n> named files read` when files were named, and exits 3 when none of them was read.
- `tools/db-security-scan.sh` no longer reads a named file at or below `tests/`, `__tests__/`, `test-support/`, `node_modules/`, `dist/`, `build/` or `coverage/`, as in a whole-folder scan.
- Profile check 2 accepts a `cargo` command with `--manifest-path <file>` when that `Cargo.toml` exists below the repo's `path:`.
- Each agent file declares its tools (`tools:` or `disallowedTools:`) and skips reads the plan already did.
- `plan-be` and `plan-fe` are shorter (21,507 to about 17,900 bytes and 25,804 to about 18,100). They keep the steps up to the approval stop, and `skills/agent-workflow/references/run-plan.md` says what happens after approval. `plan-mobile` moved the same steps out and is the size it was (about 14,900 bytes).
- `plan-be`, `plan-fe`, `plan-contract` and the designer agent read some text only when a run needs it: the files of `skills/plan-be/references/` and `skills/plan-fe/references/`, `skills/plan-contract/references/ui-constraints.md`, and `agent-refs/designer-reference.md`, `designer-motion.md` and `designer-brand.md`. No rule changed.
- `github-flow`: `SKILL.md` keeps the rules every command needs (10,756 bytes, 21,995 in 0.15.1). The steps of each command are in `references/cmd-<command>.md`, read only for that command.
- The session-start rule sends the team section only when `AGENTS.md` has a `team:` block.
- The main session writes the handoff files (brief, design, contract, plans, `plan-notes.md`, done files) with the host's file tool, one file per call, and never with a shell here-document or an inline script. A person who approves each write can then read it (`agent-workflow` section 4).
- A scan that exits 3 is run again with corrected paths. One that still reads nothing is reported as `not run`, never as clean (`skills/agent-workflow/references/parallel.md` section 4 step 6).
- The rules for a plan that changes while it runs moved to `skills/agent-workflow/references/parallel.md` section 8.
- In a folder with no `AGENTS.md` the session-start notice also names `/plan-desktop` for work on a desktop app.
- `hooks/session-start.sh` computes the room of part 1 from its real header. Both parts stay within the 10,000 characters Claude Code keeps up to a plugin folder path of 277 characters; the fixed 9,000 of 0.15.1 would put the rule of this release over the limit from a path of 173.
- Skill descriptions say what the skill covers and then, inside the first 200 characters, when to use it. They are shorter in total: 23,011 characters for 40 skills in 0.15.1, about 13,700 for 42 now. Five skills keep their old description.
- `tools/check-plugin.sh` holds a limit per skill description and for all of them together.
- `tools/plan-graph.mjs` knows the `desktop` agent, prints `SKIP`, `NOTE` and `VERIFY-AFTER-GROUP` lines, and reads `Parallel:` groups.
- The model hook knows the `desktop` agent and the security review.
- The model hook no longer raises routine work to `opus` because the launch prompt names a skill path, or because a new table carries money or tenant columns.
- `tools/agent-timing.py --by-type` prints tokens per agent type in place of the time report.
- `tools/handoff-status.sh` lists `04-desktop-done*.md` with the desktop role as its owner.
- A Figma node given as the feature reference is read by the orchestrator, which has the Figma tools; before, the `designer` agent was asked to read it.
- `tools/health-check.sh` also checks and lints the files under `tools/checks/` and every `skills/*/scripts/`, and shows a headroom warning as an `INFO` line.
- The plugin's own CI runs on Linux and macOS, and its lint step covers the check files and the skill scripts.
- The four eval cases that scored 1.00 without the plugin (`arnfar-one-writer`, `launch-failure`, `parallel-first-wave`, `schema-change-request`) each have a grader for a rule only this plugin states.
- The eval grader `platform-wins` fails an answer that offers to edit `sdlc.md` itself or proposes worktrees.
- The Codex marketplace entry names the plugin by a local path.
- One wording per rule, where two files gave two outcomes. An `assumed:` item that changes a file a later task reads blocks that task and the tasks that depend on it, not the whole run (`parallel.md` section 4 step 5). The fix-round cap is stated once, in `agent-workflow` section 4b: 1 round, and one more on `opus` for a coding task that ran on `sonnet`. The per-task caps of a backend and a frontend task are owned by `plan-be` step 7 and `plan-fe` step 10; the agents and the plan review point there.
- A `sec-scan: allow` reason that does not hold on a line the change adds is a `fix` in the security review, as it is in the code review; it was a `decision` there.
- The done files of the frontend and mobile agents have a `## Contract change request` section, and `parallel.md` section 4 step 5 says who accepts a `Deviations from contract` line (the user).
- Plan review takes `plan-design.md`, and asks of `plan-contract.md` and `plan-design.md` only the four header fields those skills write.
- `tools/security-scan.sh`: in a git repo git decides what build output is. A folder named `dist`, `build`, `coverage` or `target` that git does not ignore is scanned (before, a tracked `src/target/` was never read and no line said so). With no git those names are left out and each such folder gets a `SKIP` line. The Electron, Expo and Next.js rules run for an app at any depth (before: at most two folders down).
- The three manifests name the desktop plan command and agent in their description and carry the keyword `tauri`.

### Fixed

- `tools/db-security-scan.sh`: a file list passed as one argument (a variable in quotes, or unquoted from zsh) was read as one missing file, and the scan passed with nothing read. The list is now read one file per line, or cut at spaces.
- `skills/github-flow/scripts/init-repo.sh` writes `eval "$*"` in place of `eval "$@"` (a shellcheck fix: its commands still go through `eval`).
- work-tracker 0.4.2: a hook of the tracker that fails records the error and lets the tool call through by its own code as well; before, only the engine's own guard did that.
- work-tracker 0.4.3: auto-fix is not sent in a session that no client draws (`claude -p`, an SDK run, an eval run, CI). Before, the answer to its prompt became the result of such a run: 7 of 12 measured review runs ended that way. Tested with stubs; not run in a real `claude -p` session.
- work-tracker 0.4.3: `WORK_TRACKER_PROMPTS=off` stops auto-fix in every session; `Fix` and `/fix-errors` still send.
- work-tracker 0.4.3: the auto-fix prompt says that it comes from the tracker, that it approves nothing and that a refused, denied or stopped call is not to be run again, and asks for a pending question to be repeated.
- work-tracker 0.4.3: a failed call counts as a read-only probe when the engine marked it read-only, or when it is a Bash command in which every command is known to only read, with quotes, pipes, loops and `$(...)` read as a shell reads them. Before, `grep` with a quoted `|` was sent as an error and `cat $(rm -rf build)` passed as a probe.
- work-tracker 0.4.3: a tool call that the engine refused or stopped is not listed as an error, not counted and not sent.
- work-tracker 0.4.3: a failed check closes only on a command that runs that check, not on one that only names it.
- An installed work-tracker older than 0.4.3 keeps the old behaviour until it is updated (`mods/work-tracker/README.md`, Update).
- `tools/security-scan.sh`: a dependency name, a scanner message or a rule id with a backslash escape in it could write report lines of its own, which were counted (text of the scanned repo was given to awk with `-v`). A named file whose name holds a quote, a backslash, a control character or a colon gets a `SKIP <path>` line, so a run that was given only such files exits 3 and not 0. `SECURITY_SCAN_TIMEOUT` that is not a whole number of seconds from 1 up is a bad call (exit 2); before, every installed scanner was reported as stopped at the time limit. A report line is no longer cut inside a character (Lao or Thai text).
- `tools/db-security-scan.sh`: a named folder with a backslash in its name counts as read; a file name with a line break gets one `SKIP` line and is not counted twice; a report line is no longer cut inside a character. Its header says that exit 0 means no `BLOCK` line.
- `tools/health-check.sh --log <file>` with a relative path writes where the caller stands, not into the plugin folder. `tools/handoff-status.sh` prints the file name when a folder of the workspace path is named like the feature. `tools/agent-timing.py` skips a transcript line that is JSON but not an object in its default report too.

## 0.15.1 (2026-12-22, not published on its own: its fixes ship with 0.16.0)

No tag and no branch on the remote carries this version, so nobody could install it by itself. An install from GitHub was 0.15.0 until 0.16.0 was published.

- The session-start rule arrives whole in a profiled workspace: it goes out as two hooks, each within the 10,000 characters Claude Code keeps of one hook's text. Before, a session got sections 0 and 1 only.
- The session-start hook ends on a relative or Windows project path instead of waiting for its timeout.
- Model hook: a `node` that cannot run the script falls back to `bun` and never fails the launch; the `fable` to `opus` fallback of `models.md` works; a full model id on a task counts as its family; `models:` written as a block is read; a review launched by a review mode is raised to `opus` and keeps `effort: high` on a named model.
- `tools/plan-graph.mjs` and `tools/handoff-status.sh` read files saved with CRLF line ends; a bracketed status on a dependency is honoured; `--waves` forecasts when a plan is not written yet.
- `github-flow`: `scripts/next-version.sh` runs on bash 3.2 (macOS).
- New `tools/health-check.sh`: every static check as one report; `--live` asks each model alias and logs a change of model id.
- `tools/lessons.sh` no longer runs code written in its skill argument; `tools/task-worktree.sh` refuses files a task committed outside its list; `tools/agent-timing.py` answers a bad `--since` with a usage error.
- work-tracker 0.4.1: a git refresh that was cut off no longer blocks every later refresh.

## 0.15.0 (2026-12-21)

- New skills `database-design` (keys, relations, tenant-consistent foreign keys, indexes, growth path) and `database-security` (injection, access control, logs, roles, row level security, encryption) with the scanner `tools/db-security-scan.sh`; both are read by the database and backend agents, `plan-be` and the review modes.
- New skill `parallel-sessions`: `tools/plan-graph.mjs` schedules the tasks of approved plans and `tools/task-worktree.sh` merges opt-in per-task worktrees, with sub-agents as well as with sessions.
- Work starts during a review: `plan-graph.mjs --reviewing` starts the dependants that are safe, and `--waves` says when worktrees would shorten the plan.
- Agents batch reads and searches and run the full `verify:` once.
- New `tools/agent-timing.py`: where past sub-agent runs spent their time.
- `structured-logging`: `errField` no longer logs Drizzle's bound values.
- This version was used for two commits. An install made from the first one keeps its files until it is updated to 0.16.0 (0.15.1 was not published on its own).

## 0.14.0 (2026-12-18)

- Every line of the agent's task list is written as `Task <n>: <what>`, numbered in work order, in every folder the plugin is installed in (`agent-workflow` section 4 and the session-start hook).
- work-tracker 0.4.0: the task list is recorded as numbered checkpoints with start time and duration; the board shows a `Timeline` headed `Task n of N` with a progress bar and one row per checkpoint, the band `Task n/N: <what>`.
- work-tracker: the board's per-prompt list is headed Prompts.

## 0.13.0 (2026-12-18)

- Report format: every agent report has a `Problems` line (what failed, the cause, the fix, the rule that prevents it, the skill that should have said it).
- When a task is done, one lesson per real problem is written to `lessons.md` in the handoff root through `tools/lessons.sh`.
- Every plan command reads the open lessons into its Invariants.
- New skill `skill-lessons`: `/skill-lessons apply`, run in a checkout of this plugin, puts each general lesson into the skill that should have said it and stops for review.

## 0.12.0 (2026-12-18)

- New hook on sub-agent launches (Claude Code), `hooks/agent-model.mjs`: it puts the model of `skills/agent-workflow/references/models.md` on this plugin's agents and on `review-standards` reviewers, from `models:` in `AGENTS.md`, then the task's `model:` line, then the table.
- The hook raises a model below the rule and never lowers one. In default mode it rewrites the launch in place; in auto mode it refuses the launch once and names the arguments to pass.
- work-tracker 0.3.0: failures are sorted into check, probe and error; a read-only probe is closed and never sent; a check that fails behind a pipe is detected; Claude closes an error with the `resolve_error` tool; an error still failing after its last send waits for the user.

## 0.11.0 (2026-12-18)

- Version number only: the three manifests went from 0.10.0 to 0.11.0 and no other file changed.

## 0.10.0 (2026-12-18)

- Agents run side by side by area: a database and backend chain and the frontend and mobile chains start on the approved contract (`skills/agent-workflow/references/parallel.md`).
- Plan fields: every task carries `id` and `depends-on`, and a `model:` line (`skills/agent-workflow/references/models.md`).
- New `database` agent: it owns schema and migrations and writes `03-db-done.md`.
- Arnfar platform mode keeps one writer per checkout unless the owner allows the folder split in `sdlc.md`.
- New `evals/` with 5 cases for `claude plugin eval`; CI runs `tools/check-plugin.sh`.
- work-tracker 0.2.0: open errors with their cause on a click, Fix and Fix all, auto-fix when a task ends, `/fix-errors` and `/autofix`.
