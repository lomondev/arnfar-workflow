# arnfar-workflow

A planning and review workflow for coding agents, with the stack skills it relies on.
You describe a feature; the workflow writes a checked plan, waits for your approval, and only then runs the work, one sub-agent per task, with review gates along the way.

Supported stacks: Bun + Elysia + Drizzle + PostgreSQL backends on the Arnfar platform (CIAM, Organization, Subscription, RabbitMQ), Next.js frontends (Untitled UI on react-aria, next-intl, TanStack Query), Expo apps for web, iOS and Android, and desktop apps on Tauri 2 (Electron as a named fallback; new in 0.16.0: run once on a scratch Tauri 2 project whose app was never started, not yet on a real desktop project).

| Host | Status |
|---|---|
| Claude Code | Validated, and installs and uninstalls cleanly (`--scope local` test). One real session ran on a throwaway test project: the hook, plan skills, Grill, review gates and the backend agent worked; the web frontend agent has not run a task yet. One headless run took a feature (a backend and a Tauri desktop app, 11 tasks) from the first request to the final stop on a scratch workspace, on the plugin as it stood after the first round of fixes of 0.16.0: 2 h 42 min and about 116 USD (`docs/maintenance.md`, "Full feature run"). |
| Codex | Manifest and hook files are in place. **Untested.** |
| Cursor | Manifest and hook files are in place. **Untested.** |

Test results and the facts each host setup rests on are in [`docs/hosts.md`](docs/hosts.md).

## What is included

| Part | Contents |
|---|---|
| Plan skills | `plan-fe`, `plan-be`, `plan-mobile`, `plan-desktop`, `plan-contract`, `project-profile`, `project-scaffold`, `plan-design`, `team-status`, `skill-lessons`, `review-standards` (they were slash commands; as skills the same files sit in the `skills/` folder that the Codex and Cursor manifests name too; none has run on either host, and on Claude Code not every one has run yet, `docs/hosts.md`) |
| Workflow rule | `agent-workflow`: routes requests to the plan skills, defines review gates and skill lookup. A SessionStart hook injects it into every session whose workspace has an `AGENTS.md` or `CLAUDE.md` with `repos:` (a short notice elsewhere; in Arnfar platform mode a pointer to the skill `arnfar-platform` in its place) |
| Database | `database-design` (keys, relations, indexes, growth, other stores, a read-only audit query) and `database-security` (SQL injection, leaks, roles, row level security, encryption), with `tools/db-security-scan.sh` run on the backend files a change touches: by the backend agent on its own files before it reports, and once per backend repo for the final code review (its last line says how many of the named files it read; exit 3 means it read none, which is not a pass). They lower the risk of a leak; they cannot rule one out |
| Security review | `/review-standards security`: a fresh read-only reviewer that traces input to sink in the changed code against one checklist per platform (API, Next.js, Expo, Tauri, Electron, supply chain, LLM calls), nearly every check tied to an OWASP id. `tools/security-scan.sh` runs first on the lines the feature added: secrets, risky config, new dependencies, and an installed secret scanner (it installs none; tools that send dependency names or download rules run only with `SECURITY_SCAN_TOOLS=all`, which a feature run sets only for a repo whose `conventions:` in `AGENTS.md` has a line that allows the dependency audits: write that line and do not export the variable, [`docs/operating-guide.md`](docs/operating-guide.md) section 4). Exit 3 means paths were named and none was read, so it is not a pass. Same limit as above: it lowers risk, it proves nothing |
| Stack skills | `backend-*`, `frontend-*`, `nextjs-standard`, `tanstack-query`, `expo-app`, `desktop-app`, `zod-schema`, `zustand-store`, `structured-logging`, `github-flow`, `ponytail`, `ponytail-review` and others (44 skills in total) |
| Work board | `work-board`: several sessions on one repo of one machine see who holds which paths, hand work to the session that holds them, and run separate work in a worktree of its own that merges into the integration branch once it is accepted (Usage 4g). `tools/work-board.sh` keeps the claims and notes under the repo's `.git` folder; `tools/work-tree.sh` makes the worktree and merges locally, never a push and never into `main`. New in 0.17.0: checked on scratch repos and as text, reviewed once, not yet run on a feature |
| Project map | `project-map`: a map of the workspace as an Obsidian vault in `docs/map` (Usage 4h). `tools/project-map.mjs build <workspace>` writes `MAP.md` (a short index), one note per area with the names its files declare, and links by what uses what; `check` says whether the map still matches the files. An agent reads the index and one to three notes before it opens files, and a person opens the same folder in Obsidian and sees the graph. It reads names with patterns, not with a parser, and it cannot see a call from one repo to another. New in 0.20.0, with fixes from a review in 0.20.1 (what a note may hold, which files are read, `check` changes no file): checked on sample workspaces, not yet used in a feature run, and the tokens it saves were not measured |
| Sub-agents | `designer`, `contract`, `database`, `backend`, `frontend`, `mobile`, `desktop`, one per kind of file (who writes what: [`parallel.md`](skills/agent-workflow/references/parallel.md) section 1), and `reviewer`, which the handoff, code, security and ux review modes launch: its file leaves it no tool that edits a file, and it reads the instructions of its mode itself (`tools/review-instructions.sh`), so the main chat does not write them into every review launch. Bundled for Claude Code; for Codex and Cursor they are installed once with `tools/install-agents.sh` (see Install). Without them plans run with `Execution: inline` |
| Tools | `tools/resolve-skill.sh` (finds a skill, nearest copy first), `tools/check-plugin.sh` (static checks), `tools/build-hosts.sh` (generates per-host agent files), `tools/install-agents.sh` (opt-in install of agents for Codex and Cursor), `tools/handoff-status.sh` (status of handoff files for `/team-status`), `tools/skill-checklist.sh` (prints a skill's review checklist for a code reviewer; exit 3 when the skill has none, and for a project's own skill with no section headed as a review checklist), `tools/review-instructions.sh` (prints the instructions a review mode quotes for its reviewer; the `reviewer` agent runs it), `tools/work-board.sh` and `tools/work-tree.sh` (the work board and its worktrees, Usage 4g), `tools/plan-graph.mjs` (which plan tasks can start now, or the whole schedule with `--waves`), `tools/project-map.mjs` (the project map: `build` writes the Obsidian vault in `docs/map`, `check` exits 3 when it is stale), `tools/task-worktree.sh` (one worktree per parallel task of a plan run, merged back into the feature branch; only when you turned worktrees on, Usage 4a), `tools/lessons.sh` (the project's lessons file, Usage 4d), `tools/feature-cost.py` (how many characters of plugin text one typical feature loads), `tools/agent-timing.py` (where past sub-agent runs on this machine spent their time, Usage 4f), `tools/health-check.sh` (one maintenance report: every check, and with `--live` which model each alias runs on today; [`docs/maintenance.md`](docs/maintenance.md)) |
| Mods | `mods/work-tracker`: a separate Claude Code plugin in the same marketplace (`work-tracker@arnfar`). Status band above the prompt and a `/board` pane: tasks and their steps, tokens per task, git branches and PRs. It sends failed commands back to Claude by itself only in a session that a client draws, not in `claude -p` or CI (from 0.4.3; `WORK_TRACKER_PROMPTS=off` stops it everywhere), and from 0.5.0 in one batch when the work of a request has ended, not at every turn. It needs Claude Code 2.1.333 or later (`engines` in its manifest). 0.5.0 as released was not run in a session with a screen, the only kind where it sends by itself: it rests on its 156 tests with the engine stubbed and on headless sessions with a copy that has the test for a screen taken out (`CHANGELOG.md`, 0.17.1). From 0.6.0 the board has a box under Git for the project map: areas, files, fresh or stale, and a button that opens the vault in Obsidian (it reads `docs/map/map.json` and never writes the map). 0.6.1 holds fixes for that box: its git line changes no file, the tracker no longer takes the skill's `project-map.mjs check` for a failed command, and `Build map` keeps what you typed (185 tests with the engine stubbed, not seen on a screen). `PROMPT.md` beside it rebuilds it from scratch. See `mods/work-tracker/README.md` |

Skill lookup order: project folders (`.cursor/skills`, `.claude/skills`, `.agents/skills`, walking up from the repo), then `~/.cursor/skills`, `~/.agents/skills`, `~/.claude/skills`, then this plugin's `skills/`. The nearest copy wins whole, with no merging, so a project can override any skill. A code reviewer reads a project's own skill in full; to have only its checklist read, head that section `## Review checklist`.

## Lifecycle coverage

What runs by itself once a plan is approved, and what stays with you. "New" marks what 0.16.0 added; those rows are checked by the static checks (`tools/check-plugin.sh`: text, sizes and the scripts on fixtures; no model reads the rules there) and, where a case exists, by eval cases (questions about what the workflow would do, and three cases that grade a written plan, review report or design spec, each answered with and without the plugin; baselines in [`evals/README.md`](evals/README.md); one or two runs each, a smoke test). No eval case asks about the CI workflow or the review checklists (the checklists rest on one review test on planted defects, Usage 5), and the `ux` gate is asked only where it is skipped. One full feature (a backend and a Tauri desktop app, on a scratch workspace) ran through the plugin as it stood after the first round of fixes of 0.16.0; the texts changed in the three later rounds, and what 0.17.0 added, were not part of that run (`docs/maintenance.md`, "Full feature run"). What each claim rests on is in [`docs/operating-guide.md`](docs/operating-guide.md) section 9.

| Stage | Covered by | You do |
|---|---|---|
| Requirements | routing rule, `plan-contract`, the Grill questions, `00-brief.md` with rule ids (`R1`, `R2`) (new) | answer the questions, approve |
| UX and UI design | `designer` agent with `ui-design`, `ux-heuristics`, `frontend-design`: one spec for web, mobile and desktop (one block per screen, `Differs by platform`, one token source) (new) | approve `01-design.md` |
| API contract | `contract` agent, handoff review | approve `02-contract.md`, decide change requests |
| Database | `database` agent with `database-design`, `database-security` | apply migrations to a shared database |
| Backend, web, mobile | `backend`, `frontend`, `mobile` agents, in parallel by dependency | approve the plans |
| Desktop (new) | `plan-desktop`, `desktop` agent, `desktop-app` (Tauri 2) | sign, notarize, release, keep the updater key |
| Tests | each task's `tests:` with `covers: R<n>` (new); `verify:` per task and once at the end (from 0.19.0 not repeated for a repo that one writer had to itself, whose last report shows the full `verify:` passed and where no file changed since); the review names the test of each rule (new) | end-to-end, device and load tests |
| Code review | `review-standards code`: once per feature after the last task, one reviewer per role (new), the risk tasks (`review: yes`) read first; no review after a single task (0.19.0, checked as text only, Usage 5); a reviewer reads each listed skill's review checklist, not the whole skill (new) | decide the `decision` items |
| Security (new) | `tools/security-scan.sh` on every feature; `review-standards security` when the feature touches a sensitive area | decide pinning, limits, new dependencies |
| UX and accessibility review | handoff review of the spec; `ux` review of built screens for a new customer-facing screen (new); `ui-audit` script checks in the web agent, and in the mobile agent on the Expo web build (new) | contrast by eye, real devices |
| Performance | review criteria only | measure |
| CI | `github-flow init` offers a pull-request workflow that runs each role's `verify:` (new) | accept it, add the runtime setup |
| Commit, release | `github-flow`, on request only. Two opt-ins, both local and never pushed: with `parallel: { worktrees: true }` the tasks of a plan run are committed on local task branches and merged into your feature branch (Usage 4a); with `parallel: { integrate: <branch> }` the work board commits accepted work on a local `work/<id>` branch and merges it into that branch (Usage 4g; added in 0.17.0, not yet run on a feature) | everything else: agents never commit or push, and `main`, every push and every pull request stay with you |
| Lessons | `skill-lessons`: a solved problem becomes a rule for later plans | review applied general lessons |

## Install

### Claude Code

From GitHub (or a local folder):

```bash
claude plugin marketplace add lomondev/arnfar-workflow
claude plugin install arnfar-workflow@arnfar
```

The repository is private today: the first command works only for a GitHub account that has access to it.

Needs: bash, git, and `node` or `bun` (without one of them the model hook, `tools/plan-graph.mjs` and `tools/project-map.mjs` do nothing). `python3` is needed only for `tools/agent-timing.py` and `tools/feature-cost.py`, and for the checks under Development. `effort` on an agent launch needs Claude Code 2.1.292 or later (`docs/hosts.md`).

Update or remove the installed copy (the command forms are those of `claude plugin --help` on Claude Code 2.1.355; install and uninstall were run with `--scope local`, `docs/hosts.md`; `update` was run once, by the owner for 0.17.1: it reported 0.17.0 to 0.17.1 and asked for a restart):

```bash
claude plugin update arnfar-workflow@arnfar      # then start a new session: a running one keeps the old copy
claude plugin uninstall arnfar-workflow@arnfar
```

`--scope user` (default) installs for every project on your machine, `--scope project` shares it through the repository's `.claude/settings.json`, and `--scope local` limits it to one repository on your machine.

The plugin ships a SessionStart hook. On Claude Code four more hook commands run: a `PreToolUse` hook that sets the model when one of this plugin's agents or a reviewer is launched (Usage 4c), a `PreCompact` hook that asks a context summary to keep the board of a run, the agent ids and the decisions no file holds yet (only in a workspace of the workflow; [`context.md`](skills/agent-workflow/references/context.md)), and two for the work board (Usage 4g): a notice at session start when the repo's board has claims, and a Stop hook that hands a session the notes other sessions left for it; `WORK_BOARD_HOOKS=off` turns those two off for a session started with it (`SECURITY.md`). A `user` install applies the workflow rule in every workspace whose `AGENTS.md` (or `CLAUDE.md`) has a `repos:` line (`/project-profile` writes it into `AGENTS.md`); any other folder gets a short notice per session instead of the rule (it names `/project-profile`, and `/plan-desktop` for a desktop app; in Arnfar platform mode the notice names the skill `arnfar-platform` instead, see Usage). On Claude Code the rule is sent as two hooks (`session-start.sh --part 1` and `--part 2`): the host keeps at most 10,000 characters of one hook's text and shows only a preview of a longer one ([`docs/hosts.md`](docs/hosts.md)).

If you used the earlier setup that loaded `~/.cursor/rules/agent-workflow.mdc` from `~/.claude/CLAUDE.md`, remove that import after installing; otherwise the rule is loaded twice.

### Codex and Cursor

Untested. The manifests are `.codex-plugin/plugin.json` with `.agents/plugins/marketplace.json` (Codex) and `.cursor-plugin/plugin.json` (Cursor). Both load `skills/` and a SessionStart hook. Follow your host's own instructions for installing a local plugin, then report the result in `docs/hosts.md`.

Sub-agents are not loaded from a plugin on these hosts, so install them separately. Run from the folder where the plugin is installed or cloned, and keep that folder in place (the copied files point back to its `tools/`, `agent-refs/` and `skills/`):

```bash
bash tools/install-agents.sh codex            # dry run: lists what would be copied to ~/.codex/agents/
bash tools/install-agents.sh codex --apply
bash tools/install-agents.sh cursor --apply   # copies to ~/.cursor/agents/
```

Agents are installed as `arnfar-database`, `arnfar-backend`, `arnfar-frontend`, `arnfar-designer`, `arnfar-contract`, `arnfar-mobile`, `arnfar-desktop`. The script never overwrites a file and never edits `config.toml`. Codex also needs this in `~/.codex/config.toml`, which you add yourself:

```toml
[features]
multi_agent = true
```

## Usage

Work in the project you are building (the workspace), not in this repository. If you supervise the work and do not read the skills, start with [`docs/operating-guide.md`](docs/operating-guide.md).

**Arnfar ERP platform.** In `~/arnfar-erp-platform` or any repo checked out under it (detected by `docs/platform/sdlc.md` in a parent folder, or by the generated `## Agent workflow (SDLC)` section of a repo's `AGENTS.md`), session start switches to Arnfar platform mode and the skill `arnfar-platform` applies. The platform's lifecycle wins: pick lane A, B or C first; `/project-profile` and `/project-scaffold` do not run; plan commands write to `plans/<YYYY-MM-DD>-<feature>/` at the workspace root; every code review is an independent Opus review, and the sign-off review names a candidate id and ends with an `APPROVE`, `CHANGES-REQUIRED` or `BLOCKED` verdict. The steps below describe the plugin's own flow for other projects.

**1. Once per workspace, run `/project-profile`.** It scans the repos (Elysia backend, Next.js frontend, Expo app), proposes an `AGENTS.md` (repo roles, `verify:` commands, conventions, `Domain:`, `Sector:`), checks it, and writes the file only after you confirm. It detects no desktop app: `/plan-desktop` finds a Tauri 2 or Electron repo and adds the role to `AGENTS.md` after your yes.

**1b. Only for a new app, run `/project-scaffold`.** It starts the repo from `arnfar-dev-template` (Bun + Elysia + Drizzle backend, Next.js frontend, CIAM login): it asks for the repo name, ports, service code, database name, menus and languages, writes a checklist, and after your approval copies the template, renames it and runs its checks. Creating the database, the GitHub repo and the CIAM and Organization registrations stays with you.

**2. Ask for a feature.** The workflow rule routes the request, or you can run the command yourself:

| Request | Command | Writes |
|---|---|---|
| Frontend only | `/plan-fe` | `docs/handoffs/<feature>/plan-fe.md` |
| Backend only | `/plan-be` | `docs/handoffs/<feature>/plan-be.md` |
| Expo app only | `/plan-mobile` | `docs/handoffs/<feature>/plan-mobile.md` |
| Desktop app only (Tauri 2) | `/plan-desktop` | `docs/handoffs/<feature>/plan-desktop.md` |
| Design only (own step, or a Figma frame) | `/plan-design` | `plan-design.md`, then `01-design.md` |
| Several scopes | `/plan-contract` first, then `/plan-be` and `/plan-fe` (one `/plan-fe` per frontend role; `/plan-mobile` and `/plan-desktop` for those roles) | `00-brief.md`, `plan-contract.md`, then `01-design.md` and `02-contract.md`, then one plan each |
| Small single-scope change (at most 2 files, no contract) | `/plan-be light: <request>`, `/plan-fe light: <request>`, `/plan-mobile light: <request>` or `/plan-desktop light: <request>` | one task block in chat, no file |

For a feature that involves money, permissions, a state change with rules, a multi-step flow, a calculation or a limit, `/plan-contract` (or `/plan-be`, `/plan-fe`, `/plan-mobile`, `/plan-desktop` for a single-scope change; the last three ask only about what the screen or the app itself decides) first asks business-rule questions before it writes the plan: in numbered rounds (at most 3 rounds and 8 questions), each question with a recommended answer you can accept with "ok". A recommendation marked `(guess)` for money, permission or state needs your own answer to each question ("ok Q2, Q4" naming the numbers counts; a bare "ok" does not). Answers go into `00-brief.md`; anything skipped stays under `Open questions`, and agents never guess a missing rule. Open questions from every agent are collected in that one section of the brief.

**3. Read the plan.** Each plan is checked by `/review-standards plan` before its path is shown. The turn ends there and no application code is written yet.

**4. Approve in a new message.** The plan header says `Execution: inline` (light mode, or one task touching at most 3 files) or `sub-agent` (one agent per task). After `/review-standards handoff` you approve `01-design.md` and `02-contract.md` in chat, and the session then sets them to `approved`; agents only ever write `draft`. The brief, the plans and the other handoff files are written with the host's file tool, one file per call, never by a shell command, so each write can be read before it is allowed.

**Fewer stops, optional.** By default every plan and handoff stops for its own approval, which is 5 approvals and 2 to 8 question rounds on a feature with a backend and a frontend. `pipeline: { approve: once }` in `AGENTS.md` asks every question in one numbered message, then writes the contract, the design and every plan without stopping, and shows them at one stop for one approval. In between it asks only two things: a later Grill round (the cap of 3 rounds and 8 questions holds), and what every plan rests on: a review finding that changes the contract or a table, in one question round that approves nothing ([`pipeline-questions.md`](skills/agent-workflow/references/pipeline-questions.md)). A tool call that was refused is not run again; the next message names it in one `Refused:` line. `auto` skips that stop only when nothing needs a person (no open review finding, no guess and no rule about money, permission, tenant or state, no change to an existing contract or endpoint, no security review called for, no irreversible migration, native package, new dependency, desktop capability or signing change, no refused tool call that left a step undone). When it skips the stop it writes a dated `## Pipeline approval` record into `00-brief.md` before it approves a file, and the stop after the final reviews says first that the pipeline, not a person, approved. A later change to such a feature is judged again from the start and gets its own dated record below the earlier one. No value covers commit, push, deploy, a migration on a shared database, a contract change request or a release step, and every review still runs. The setting is ignored, with one line that says why, when `AGENTS.md` has a `team:` block, in Arnfar platform mode and in light mode. Rules: [`pipeline.md`](skills/agent-workflow/references/pipeline.md); those of `auto` are in [`pipeline-auto.md`](skills/agent-workflow/references/pipeline-auto.md), read only when `AGENTS.md` says `approve: auto`. New in 0.16.0. One full feature ran under `approve: once`, on the plugin as it stood after the first round of fixes (`docs/maintenance.md`, "Full feature run"); the question round and the `Refused:` line came after that run and are checked as text only, and no feature has run under `approve: auto`.

**4b. Agents run side by side.** After approval the coding tasks launch by their `depends-on:` graph, not one plan after another. `database` builds the tables first and the backend slices follow it, while the frontend, mobile and desktop chains start on the approved contract at the same time; each frontend, mobile or desktop plan ends with a Backend check against `03-be-done.md`. One writer per area (a repo's backend folder, its frontend folder, another repo), at most 3 at once (`parallel: { max_writers: N }` in `AGENTS.md`). Rules: [`skills/agent-workflow/references/parallel.md`](skills/agent-workflow/references/parallel.md).

```
designer || contract --> approve 01 + 02 --+-- backend area:  database --> backend slices
                                           +-- frontend area: screens --> Backend check
                                           +-- mobile area:   screens --> Backend check
                                           +-- desktop area:  shell, commands --> Backend check

when every area is done: verify all --> security scan --> final reviews
```

**4f. Speed.** In 3,000 measured sub-agent runs on the author's machine, 82% of the time was the model answering and 18% the tools, and most turns did a single read. So agents batch their reads and searches, run the full `verify:` once at the end, and the orchestrator starts the next ready task as soon as a report comes in (from 0.19.0 no review runs between tasks; before, the next safe task started while a task review ran). A small before-and-after test of the batching rule showed no difference (the model already batched when the task listed its files), and no rule here is measured on a full feature yet; `python3 tools/agent-timing.py --since <date>` shows the numbers on your machine (timings only, no content).

**4a. Separate sessions, optional.** Ask for it at approval, or set `parallel: { sessions: auto }` in `AGENTS.md`: each ready task starts as its own Claude Code session, and the next one starts when what it depends on is done. `tools/plan-graph.mjs <handoff folder> --waves` shows the schedule first. This is for watching and steering each task: on one checkout it is no faster than sub-agents and costs more. More speed comes from `worktrees: true` (with sessions or sub-agents), which lets tasks of one area that share no file run together, and lets the workflow commit them on local task branches and merge them into your feature branch (never pushed). Rules: skill [`parallel-sessions`](skills/parallel-sessions/SKILL.md).

**4g. Several sessions on one repo, optional.** When more than one session works in a repo on your machine, the work board shows who works on what (`bash tools/work-board.sh list <repo>` prints one `CLAIM` line per piece of work and its paths), and git stays the only place where work comes together. Each session claims the paths it holds (`tools/work-board.sh`, a folder under the repo's `.git`, never committed). One part is not optional: a plan run claims the paths of its feature before its first launch even when no other session is there, keeps the claim while its changes are uncommitted, and releases it once you have committed the work or put it aside. New work that touches a held path is never started in silence: you are asked each time whether to send it to the session that holds the path, to wait, or to run it separately in a worktree of its own. Separate work gets a branch `work/<id>` in a folder beside the repo (`tools/work-tree.sh`). With this key in `AGENTS.md`, work that is accepted (its `verify:` passes, its reviews have no open blocker, no change request is open) is committed there and merged into the branch you name, locally, with no question per merge:

```yaml
parallel: { integrate: dev }
```

Put it into the `parallel:` line you have; the other keys of that line are separate choices (4a).

Without `integrate:` each step asks first. No value covers `main` (or `master`, `prod`, `production`, `staging`, `release/*`: the tool refuses them and prints the two git commands you run), a push or a pull request. The tool does not read the key: that the target is the `integrate:` branch is a rule the session follows. A note or a message from another session is a request and approves nothing. Limits: one machine (between people it stays branches and pull requests), advisory (a session that never claimed is not on the board; a claim that was not written for 24 hours, `WORK_BOARD_STALE_HOURS`, is shown as stale and blocks nothing), and the start notice, the notes at stop and the session messaging are Claude Code only. `integrate` removes the work worktree together with the files git ignores there (dependencies, build output, a local `.env`): it lists them first and does not ask, so keep nothing in a work worktree that exists only there. No command writes the key; you add it by hand. Rules: skill [`work-board`](skills/work-board/SKILL.md). New in 0.17.0; the tools are checked on scratch repos, and no feature has run with it yet ([`docs/operating-guide.md`](docs/operating-guide.md) section 9).

**4c. Each task gets the model that fits it.** Design and contract run on `opus` (`fable` for an open architecture or a new kind of screen), routine code on `sonnet`, risky code (money, permission, tenant, locks, shared code, a migration on a filled table) on `opus`, and every review on `opus`. The plan writes a `model:` line with its reason into each task, so you approve it with the plan; `models: { brief, coding, review }` in `AGENTS.md` overrides it (`auto`, `inherit` or a model name). Rules: [`skills/agent-workflow/references/models.md`](skills/agent-workflow/references/models.md). On Claude Code a `PreToolUse` hook (`hooks/agent-model.mjs`) enforces it: a launch of one of this plugin's agents, or of a reviewer, with no model or a model below the rule gets the right one, also for work with no plan. In the host's auto permission mode the hook does not rewrite the launch: it refuses it once and names the arguments, and the launch is issued again (`references/models.md` section 4). From 0.19.0 every step that launches a reviewer passes the model and `effort: high` itself, so the hook has nothing to change on a reviewer launch and that first refusal does not happen there.

**4e. Numbered tasks and a timeline.** Claude writes every line of its task list as `Task <n>: <what>` (rule in `agent-workflow` section 4, given at session start in every folder), and the `work-tracker` mod records each of those lines with the time it started and how long it took: the mod's `/board` pane shows a `Timeline` headed `Task 5 of 8` with one row per checkpoint, and its band shows `Task 5/8: <what>`.

**4h. A map of the project, optional.** As a project grows, finding the right files costs more than reading them. `node tools/project-map.mjs build <workspace>` writes an Obsidian vault into `docs/map`: `MAP.md` lists every area of every repo on one line (files, estimated tokens, what it holds; for a role of more than 150 areas it lists folders, and that role's `_index.md` lists every area), and each area has a note with its files, the names they declare and links to the areas it uses and is used by. When the folder exists, the main session reads the index and the one to three notes a question is about before it opens files or launches a search agent (`context.md` section 2, skill `project-map`). For this repository the index is about 3,400 estimated tokens for about 856,000 of source, built in about a quarter of a second; what that saves in a real feature run was not measured. `check` exits 3 when files changed since the build, and a build writes only the notes that changed. The first build in a workspace is your choice (asked at most once per session), and so is whether `docs/map` is committed or ignored. A file whose name says it holds a login, a token or a key is named and never read, but the first comment line of a code file, the `description:` line of a markdown file and the names a file declares are copied, so read the vault before you commit or share it (`SECURITY.md`). In Obsidian choose "Open folder as vault" and pick `docs/map`: the graph view shows the areas, one color per role (eight colors, set at the first build). With the `work-tracker` mod the board shows the map under Git.

**4d. A problem solved once stays solved.** Each agent notes the problems it hits in the `Problems` line of its report (what failed, cause, fix, the rule that prevents it). When the task is done the orchestrator writes one lesson per real problem to `docs/handoffs/lessons.md` with `tools/lessons.sh`; every later plan reads the open lines and carries those that fit its tasks in its `Invariants` (at most 8 lines). A lesson that holds for any project on the stack is marked `general` and queued: in a checkout of this plugin, `/skill-lessons apply <handoff root>` puts it into the skill that should have said it, and you review the diff (skill `skill-lessons`).

**5. Review gates run during the work.** The plan and handoff reviews run before the code (steps 3 and 4). `/review-standards code` runs once per feature: after the last task of every plan, the full `verify:` and the security scan, over every file the feature changed, with one reviewer per touched role launched together (a role with more than 30 changed files gets one reviewer per group of at most 30). No review runs after a single task. `review: yes` on a task marks a risk task: it launches no reviewer, and the final review reads its files first. A plan sets it only for money, a permission, auth or tenant check, a migration that cannot be reversed or that changes a table with data, and the desktop security list (each plan skill has the list on the `review:` line of its task template). You can still ask for the review of one task during a run: `/review-standards code <feature> "<task title>"`. On Claude Code each reviewer is the `reviewer` agent: a fresh context, no tool that edits a file, and a prompt that holds only the `Review mode:` line and the brief. That final review is skipped only when the feature changes 3 files or fewer in total and no task says `review: yes`; a `security` or `ux` review that is called for still runs. When one of those two runs, the code brief says so in one line and the code reviewer leaves that review's checks to it, so no check has two owners. Each review that has ended is written as one line under `## Reviews` in `plan-notes.md`, and a session that picks the feature up later does not run a review with a `pass` line again, unless tasks were added after its date. These rules are new in 0.19.0 and replace the review after each `review: yes` task: they are checked as text only, no session has run them, and the reviews after single tasks did find real defects in the first real session (`docs/hosts.md`), so some defects are now found at the end of a feature and not after the task (`CHANGELOG.md`, 0.19.0). A code reviewer runs `tools/skill-checklist.sh` for each skill the plan lists, goes through that review checklist, and opens the rest of a skill only to confirm a finding; a skill with no checklist is read in full. On two fixtures with planted defects, reviewers that read checklists found what reviewers that read whole skills found (three runs each; [`docs/operating-guide.md`](docs/operating-guide.md) section 9). A report lists every blocker and every security finding; other findings fill it up to 10 items, and a cut ends it with a `Left out:` line that counts them. `tools/security-scan.sh` runs on every feature before that final review; the `security` review joins it when the feature touches money, permission, auth, tenant data, an upload, a call to another host, a desktop shell, app or framework config, a Next.js `route.ts` or `proxy.ts`, a dependency or a CI workflow (the list is `agent-workflow` section 4b); the `ux` review of the built screens joins it when the feature adds a screen to a customer-facing role. Agents never run `git add`, `git commit` or `git push`; you decide that afterwards (for example with `/github-flow`). The two exceptions are the ones you turn on yourself: the local commits of `worktrees: true` (4a) and of `integrate:` (4g), and neither is ever a push.

**Team mode (optional).** Add a `team:` block to `AGENTS.md` (role, owner, files it signs) and several people can work apart: design writes `01-design.md` (a Figma node works as the reference), frontend, mobile and desktop start once `02-contract.md` is approved (and `01-design.md` when the feature has UI), without waiting for the backend, contract changes go through `change-requests/` files, and `/team-status` shows who waits on whom (it can also publish a snapshot page as a Claude Artifact). Without `team:` everything above works unchanged. Rules: [`skills/agent-workflow/references/team.md`](skills/agent-workflow/references/team.md).

Example (in `AGENTS.md`, one key per role the project has; `approves` lists the handoff files that role must sign):

```yaml
team:
  design:   { owner: Mali,   approves: [01-design.md] }
  backend:  { owner: Somsak, approves: [02-contract.md] }
  frontend: { owner: Noy,    approves: [02-contract.md] }
```

`02-contract.md` becomes `approved` only when backend and frontend have both signed (`approved-by: [backend, frontend]` in its frontmatter, written when the owner says so). `/team-status <feature>` flags a file marked approved that is still missing a signature.

Other commands:

- `/prototype` is offered only for a new screen with no design, a complex state machine, or when you are unsure. It asks first.
- `/review-standards ux` checks UX heuristics on a spec or built screens, and `/review-standards security` runs the security review, on request at any time (both also run as gates in the cases of step 5).
- `/ui-audit` checks a running page in the browser for accessibility and mobile or responsive problems, and `/motion-audit` checks its animation and motion; both on request.

Rules that win over any skill text: the installed library versions, the `conventions:` lines in `AGENTS.md`, and the project lessons of step 4d (`docs/handoffs/lessons.md`).

On Claude Code a skill name may need the plugin prefix when it is ambiguous, for example `/arnfar-workflow:plan-fe`.

## Repository layout

```
.claude-plugin/        Claude Code manifest and marketplace
.codex-plugin/         Codex manifest
.agents/plugins/       Codex marketplace
.cursor-plugin/        Cursor manifest
.github/workflows/     CI: check-plugin.sh and the shell syntax check on Linux and macOS, shellcheck on Linux
skills/                all skills, including the plan skills and agent-workflow
  review-standards/modes/   the six review modes (references/ holds the security checklists)
  agent-workflow/references/   parallel runs, models, team mode, the pipeline setting, the run after approval, the context of the main chat
                               (what a summary or a new session must not lose, picking a feature up), tool names per host
agents-src/            the agents, edited here only
agents/                generated: Claude Code format
codex/agents/          generated: Codex role files (.toml)
cursor/agents/         generated: Cursor agent files
agent-refs/            files the designer and desktop agents read, each on a stated condition
hooks/                 SessionStart hook, the model hook for sub-agent launches, the PreCompact hook and the two work board hooks (Claude Code),
                       and one hook file per host
mods/work-tracker/     separate Claude Code mod (status band + /board pane with the project map under Git), own plugin.json, tests and PROMPT.md
tools/                 resolve-skill.sh, check-plugin.sh (with checks/), health-check.sh, build-hosts.sh, install-agents.sh, handoff-status.sh,
                       plan-graph.mjs, project-map.mjs, task-worktree.sh, work-board.sh, work-tree.sh, lessons.sh, skill-checklist.sh, review-instructions.sh, security-scan.sh,
                       db-security-scan.sh,
                       feature-cost.py, agent-timing.py
evals/                 behaviour cases for `claude plugin eval` (20 cases), and grader-regex-test.mjs, an offline test of six grader patterns
docs/hosts.md          host facts and test status
docs/maintenance.md    health check, model policy, change record
docs/operating-guide.md   for the person who supervises the work: what runs by itself, where a person decides, configuration,
                       what to do when it stops, what is proven
docs/archive/          earlier plans, kept as a record
CHANGELOG.md           what changed per version
CONTRIBUTING.md        how to change the plugin and number a release
SECURITY.md            how to report a problem, what the hooks run, what the tools write
AGENTS.md              for an agent that works in this repo: what to read first
LICENSE                MIT
```

`<plugin-root>` in any skill is this repository's root folder; the session-start hook prints its real path.

## Development

```bash
bash tools/build-hosts.sh       # regenerate agents/, codex/agents/, cursor/agents/ after editing agents-src/
bash tools/check-plugin.sh      # checks: skill names, referenced paths, JSON, stale generated files, and the hooks and tools on sample input
bash tools/health-check.sh      # check-plugin.sh plus shell syntax, shellcheck, both manifests and the work-tracker tests, as one report; it changes nothing in the repo
claude plugin validate .        # Claude Code manifest check
```

Edit agents only in `agents-src/`; `check-plugin.sh` fails when the generated files are stale. The checks also need `python3`; what else they need and what `health-check.sh` skips is in `CONTRIBUTING.md`. A `WARN  headroom:` line of `check-plugin.sh` is not a failure: the file it names is above 95 percent of its size limit. The multi-host plan and its progress notes are in [`plan-multi-host.md`](docs/archive/plan-multi-host.md).

## Versioning

While the version is 0.x, a MINOR release may change handoff file formats or plan fields and a PATCH release holds fixes only (0.17.1 changed no skill, agent, hook or tool of the plugin: it ships version 0.5.0 of the separate `work-tracker` mod under a new number; 0.18.0 adds the `reviewer` agent, the context reference and the `PreCompact` hook, and changes no handoff file or plan field; 0.19.0 runs the code review once per feature, keeps the plan field `review:` with its values and changes what `yes` means, and adds a `## Reviews` section to `plan-notes.md`; 0.20.0 adds the project map (`tools/project-map.mjs`, the skill `project-map`, one rule in `context.md` section 2), ships version 0.6.0 of the `work-tracker` mod and changes no handoff file or plan field; 0.20.1 holds fixes for that map from a review and ships `work-tracker` 0.6.1). `CHANGELOG.md` lists every release from 0.10.0 (earlier ones are in the git history only), `CONTRIBUTING.md` says how to raise the version, and `SECURITY.md` says how to report a problem and what the hooks run.

## Not included

`CLAUDE.md` rules (for example the package manager choice), the codebase-memory MCP and its agents, and the `ponytail-audit` and `ponytail-debt` skills.

## Credits

The question method in `skills/plan-contract/references/grill.md` is adapted from the `grilling` skill in [mattpocock/skills](https://github.com/mattpocock/skills) (MIT License, Copyright (c) 2026 Matt Pocock), rewritten for this workflow.

The craft checks in `skills/ui-audit` (step 9) and `skills/ui-design/references/craft.md` are adapted from the detector rules of [Impeccable](https://github.com/pbakaus/impeccable) (Apache-2.0), rewritten for this workflow.

`skills/frontend-design` is modified from Anthropic's `frontend-design` skill (Apache-2.0); the licence text is `skills/frontend-design/LICENSE.txt`.

## License

MIT, Copyright (c) 2026 Arnfar. The full licence text and the notices it requires are in `LICENSE`. `skills/frontend-design` carries its own `LICENSE.txt`.
