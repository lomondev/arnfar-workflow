# arnfar-workflow

A planning and review workflow for coding agents, with the stack skills it relies on.
You describe a feature; the workflow writes a checked plan, waits for your approval, and only then runs the work, one sub-agent per task, with review gates along the way.

Supported stacks: Bun + Elysia + Drizzle + PostgreSQL backends on the Arnfar platform (CIAM, Organization, Subscription, RabbitMQ), Next.js frontends (Untitled UI on react-aria, next-intl, TanStack Query), Expo apps for web, iOS and Android, and desktop apps on Tauri 2 (Electron as a named fallback; new in 0.16.0 and not yet run on a real desktop project).

| Host | Status |
|---|---|
| Claude Code | Validated, and installs and uninstalls cleanly (`--scope local` test). One real session ran on a throwaway test project: the hook, plan skills, Grill, review gates and the backend agent worked; frontend execution is not finished and whole-run cost is not measured. |
| Codex | Manifest and hook files are in place. **Untested.** |
| Cursor | Manifest and hook files are in place. **Untested.** |

Test results and the facts each host setup rests on are in [`docs/hosts.md`](docs/hosts.md).

## What is included

| Part | Contents |
|---|---|
| Plan skills | `plan-fe`, `plan-be`, `plan-mobile`, `plan-desktop`, `plan-contract`, `project-profile`, `project-scaffold`, `plan-design`, `team-status`, `skill-lessons`, `review-standards` (they were slash commands; as skills the same files work on every host) |
| Workflow rule | `agent-workflow`: routes requests to the plan skills, defines review gates and skill lookup. A SessionStart hook injects it into every session whose workspace has an `AGENTS.md` with `repos:` (a short notice elsewhere) |
| Database | `database-design` (keys, relations, indexes, growth, other stores, a read-only audit query) and `database-security` (SQL injection, leaks, roles, row level security, encryption), with `tools/db-security-scan.sh` run on the files of each backend change (its last line says how many of the named files it read; exit 3 means it read none, which is not a pass). They lower the risk of a leak; they cannot rule one out |
| Security review | `/review-standards security`: a fresh read-only reviewer that traces input to sink in the changed code against one checklist per platform (API, Next.js, Expo, Tauri, Electron, supply chain, LLM calls), each check tied to an OWASP or CWE id. `tools/security-scan.sh` runs first on the lines the feature added: secrets, risky config, new dependencies, and an installed secret scanner (it installs none; tools that send dependency names or download rules run only with `SECURITY_SCAN_TOOLS=all`). Exit 3 means paths were named and none was read, so it is not a pass. Same limit as above: it lowers risk, it proves nothing |
| Stack skills | `backend-*`, `frontend-*`, `nextjs-standard`, `tanstack-query`, `expo-app`, `desktop-app`, `zod-schema`, `zustand-store`, `structured-logging`, `github-flow`, `ponytail`, `ponytail-review` and others (43 skills in total) |
| Work board | `work-board`: several sessions on one repo of one machine see who holds which paths, hand work to the session that holds them, and run separate work in a worktree of its own that merges into the integration branch once it is accepted (Usage 4g). `tools/work-board.sh` keeps the claims and notes under the repo's `.git` folder; `tools/work-tree.sh` makes the worktree and merges locally, never a push and never into `main`. New in 0.17.0: checked on scratch repos and as text, reviewed once, not yet run on a feature |
| Sub-agents | `designer`, `contract`, `database`, `backend`, `frontend`, `mobile`, `desktop`, one per kind of file (who writes what: [`parallel.md`](skills/agent-workflow/references/parallel.md) section 1). Bundled for Claude Code; for Codex and Cursor they are installed once with `tools/install-agents.sh` (see Install). Without them plans run with `Execution: inline` |
| Tools | `tools/resolve-skill.sh` (finds a skill, nearest copy first), `tools/check-plugin.sh` (static checks), `tools/build-hosts.sh` (generates per-host agent files), `tools/install-agents.sh` (opt-in install of agents for Codex and Cursor), `tools/handoff-status.sh` (status of handoff files for `/team-status`), `tools/skill-checklist.sh` (prints a skill's review checklist for a code reviewer; exit 3 when the skill has none, and for a project's own skill with no section headed as a review checklist), `tools/work-board.sh` and `tools/work-tree.sh` (the work board and its worktrees, Usage 4g), `tools/health-check.sh` (one maintenance report: every check, and with `--live` which model each alias runs on today; [`docs/maintenance.md`](docs/maintenance.md)) |
| Mods | `mods/work-tracker`: a separate Claude Code plugin in the same marketplace (`work-tracker@arnfar`). Status band above the prompt and a `/board` pane: tasks and their steps, tokens per task, git branches and PRs. It sends failed commands back to Claude by itself only in a session that a client draws, not in `claude -p` or CI (from 0.4.3; `WORK_TRACKER_PROMPTS=off` stops it everywhere), and from 0.5.0 in one batch when the work of a request has ended, not at every turn. `PROMPT.md` beside it rebuilds it from scratch. See `mods/work-tracker/README.md` |

Skill lookup order: project folders (`.cursor/skills`, `.claude/skills`, `.agents/skills`, walking up from the repo), then `~/.cursor/skills`, `~/.agents/skills`, `~/.claude/skills`, then this plugin's `skills/`. The nearest copy wins whole, with no merging, so a project can override any skill. A code reviewer reads a project's own skill in full; to have only its checklist read, head that section `## Review checklist`.

## Lifecycle coverage

What runs by itself once a plan is approved, and what stays with you. "New" marks what 0.16.0 added; those rows are checked by the static checks (`tools/check-plugin.sh`, text only) and by eval cases (questions about what the workflow would do, and three cases that grade a written plan, review report or design spec, each answered with and without the plugin; baselines in [`evals/README.md`](evals/README.md); one or two runs each, a smoke test), and one full feature (a backend and a Tauri desktop app) ran through the plugin before the last two rounds of fixes (`docs/maintenance.md`, "Full feature run"). What each claim rests on is in [`docs/operating-guide.md`](docs/operating-guide.md) section 9.

| Stage | Covered by | You do |
|---|---|---|
| Requirements | routing rule, `plan-contract`, the Grill questions, `00-brief.md` with rule ids (`R1`, `R2`) (new) | answer the questions, approve |
| UX and UI design | `designer` agent with `ui-design`, `ux-heuristics`, `frontend-design`: one spec for web, mobile and desktop (one block per screen, `Differs by platform`, one token source) (new) | approve `01-design.md` |
| API contract | `contract` agent, handoff review | approve `02-contract.md`, decide change requests |
| Database | `database` agent with `database-design`, `database-security` | apply migrations to a shared database |
| Backend, web, mobile | `backend`, `frontend`, `mobile` agents, in parallel by dependency | approve the plans |
| Desktop (new) | `plan-desktop`, `desktop` agent, `desktop-app` (Tauri 2) | sign, notarize, release, keep the updater key |
| Tests | each task's `tests:` with `covers: R<n>` (new); `verify:` per task and once at the end; the review names the test of each rule (new) | end-to-end, device and load tests |
| Code review | `review-standards code`: each `review: yes` task, then one reviewer per role (new); a reviewer reads each listed skill's review checklist, not the whole skill (new) | decide the `decision` items |
| Security (new) | `tools/security-scan.sh` on every feature; `review-standards security` when the feature touches a sensitive area | decide pinning, limits, new dependencies |
| UX and accessibility review | handoff review of the spec; `ux` review of built screens for a new customer-facing screen (new); `ui-audit` script checks in the web and mobile agents | contrast by eye, real devices |
| Performance | review criteria only | measure |
| CI | `github-flow init` offers a pull-request workflow that runs each role's `verify:` (new) | accept it, add the runtime setup |
| Commit, release | `github-flow`, on request only. Opt-in: with `parallel: { integrate: <branch> }` the work board commits accepted work on a local `work/<id>` branch and merges it into that branch, locally (Usage 4g) | everything else: agents never commit or push, and `main`, every push and every pull request stay with you |
| Lessons | `skill-lessons`: a solved problem becomes a rule for later plans | review applied general lessons |

## Install

### Claude Code

From GitHub (or a local folder):

```bash
claude plugin marketplace add lomondev/arnfar-workflow
claude plugin install arnfar-workflow@arnfar
```

The repository is private today: the first command works only for a GitHub account that has access to it.

Needs: bash, git, and `node` or `bun` (without one of them the model hook and `tools/plan-graph.mjs` do nothing). `effort` on an agent launch needs Claude Code 2.1.292 or later (`docs/hosts.md`).

Update or remove the installed copy (the command forms are those of `claude plugin --help` on Claude Code 2.1.355; `update` was not run for this page, install and uninstall were, with `--scope local`: `docs/hosts.md`):

```bash
claude plugin update arnfar-workflow@arnfar      # then start a new session: a running one keeps the old copy
claude plugin uninstall arnfar-workflow@arnfar
```

`--scope user` (default) installs for every project on your machine, `--scope project` shares it through the repository's `.claude/settings.json`, and `--scope local` limits it to one repository on your machine.

The plugin ships a SessionStart hook. Two more hook commands on Claude Code serve the work board (Usage 4g): a notice at session start when the repo's board has claims, and a Stop hook that hands a session the notes other sessions left for it (`SECURITY.md`). A `user` install applies the workflow rule in every workspace that has an `AGENTS.md` with `repos:` (written by `/project-profile`); any other folder gets a short notice per session instead of the rule (it names `/project-profile`, and `/plan-desktop` for a desktop app). On Claude Code the rule is sent as two hooks (`session-start.sh --part 1` and `--part 2`): the host keeps at most 10,000 characters of one hook's text and shows only a preview of a longer one ([`docs/hosts.md`](docs/hosts.md)).

If you used the earlier setup that loaded `~/.cursor/rules/agent-workflow.mdc` from `~/.claude/CLAUDE.md`, remove that import after installing; otherwise the rule is loaded twice.

### Codex and Cursor

Untested. The manifests are `.codex-plugin/plugin.json` with `.agents/plugins/marketplace.json` (Codex) and `.cursor-plugin/plugin.json` (Cursor). Both load `skills/` and a SessionStart hook. Follow your host's own instructions for installing a local plugin, then report the result in `docs/hosts.md`.

Sub-agents are not loaded from a plugin on these hosts, so install them separately. Run from the folder where the plugin is installed or cloned, and keep that folder in place (the copied files point back to its `tools/` and `agent-refs/`):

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

**Arnfar ERP platform.** In `~/arnfar-erp-platform` or any repo checked out under it (detected by `docs/platform/sdlc.md` in a parent folder, or by the generated `## Agent workflow (SDLC)` section of a repo's `AGENTS.md`), session start switches to Arnfar platform mode and the skill `arnfar-platform` applies. The platform's lifecycle wins: pick lane A, B or C first; `/project-profile` and `/project-scaffold` do not run; plan commands write to `plans/<YYYY-MM-DD>-<feature>/` at the workspace root; every code review is an independent Opus review on a candidate id with an `APPROVE`, `CHANGES-REQUIRED` or `BLOCKED` verdict. The steps below describe the plugin's own flow for other projects.

**1. Once per workspace, run `/project-profile`.** It scans the repos (Elysia backend, Next.js frontend, Expo app), proposes an `AGENTS.md` (repo roles, `verify:` commands, conventions, `Domain:`, `Sector:`), checks it, and writes the file only after you confirm.

**1b. Only for a new app, run `/project-scaffold`.** It starts the repo from `arnfar-dev-template` (Bun + Elysia + Drizzle backend, Next.js frontend, CIAM login): it asks for the repo name, ports, service code, database name and menus, writes a checklist, and after your approval copies the template, renames it and runs its checks. Creating the database, the GitHub repo and the CIAM and Organization registrations stays with you.

**2. Ask for a feature.** The workflow rule routes the request, or you can run the command yourself:

| Request | Command | Writes |
|---|---|---|
| Frontend only | `/plan-fe` | `docs/handoffs/<feature>/plan-fe.md` |
| Backend only | `/plan-be` | `docs/handoffs/<feature>/plan-be.md` |
| Expo app only | `/plan-mobile` | `docs/handoffs/<feature>/plan-mobile.md` |
| Desktop app only (Tauri 2) | `/plan-desktop` | `docs/handoffs/<feature>/plan-desktop.md` |
| Design only (own step, or a Figma frame) | `/plan-design` | `plan-design.md`, then `01-design.md` |
| Several scopes | `/plan-contract` first, then `/plan-be` and `/plan-fe` (one `/plan-fe` per frontend role; `/plan-mobile` and `/plan-desktop` for those roles) | `00-brief.md`, `01-design.md`, `02-contract.md`, then one plan each |
| Small single-scope change (at most 2 files, no contract) | `/plan-be light: <request>` or `/plan-fe light: <request>` | one task block in chat, no file |

For a feature that involves money, permissions, a state change with rules, a multi-step flow, a calculation or a limit, `/plan-contract` (or `/plan-be`, `/plan-fe`, `/plan-mobile` for a single-scope change; the last two ask only about what the screen itself decides) first asks business-rule questions before it writes the plan: in numbered rounds (at most 3 rounds and 8 questions), each question with a recommended answer you can accept with "ok". A recommendation marked `(guess)` for money, permission or state needs your own answer to each question ("ok Q2, Q4" naming the numbers counts; a bare "ok" does not). Answers go into `00-brief.md`; anything skipped stays under `Open questions`, and agents never guess a missing rule. Open questions from every agent are collected in that one section of the brief.

**3. Read the plan.** Each plan is checked by `/review-standards plan` before its path is shown. The turn ends there and no application code is written yet.

**4. Approve in a new message.** The plan header says `Execution: inline` (light mode, or one task touching at most 3 files) or `sub-agent` (one agent per task). You set `01-design.md` and `02-contract.md` to `approved` after `/review-standards handoff`; agents only ever write `draft`. The brief, the plans and the other handoff files are written with the host's file tool, one file per call, never by a shell command, so each write can be read before it is allowed.

**Fewer stops, optional.** By default every plan and handoff stops for its own approval, which is 5 approvals and 2 to 8 question rounds on a feature with a backend and a frontend. `pipeline: { approve: once }` in `AGENTS.md` asks every question in one numbered message, then writes the contract, the design and every plan without stopping, and shows them at one stop for one approval. In between it asks only what every plan rests on: a review finding that changes the contract or a table, in one question round that approves nothing ([`pipeline-questions.md`](skills/agent-workflow/references/pipeline-questions.md)). A tool call that was refused is not run again; the next message names it in one `Refused:` line. `auto` skips that stop only when nothing needs a person (no open review finding, no guess and no rule about money, permission, tenant or state, no change to an existing contract or endpoint, no security review called for, no irreversible migration, native package, new dependency, desktop capability or signing change, no refused tool call that left a step undone). When it skips the stop it writes a dated `## Pipeline approval` record into `00-brief.md` before it approves a file, and the stop after the final reviews says first that the pipeline, not a person, approved. A later change to such a feature is judged again from the start and gets its own dated record below the earlier one. No value covers commit, push, deploy, a migration on a shared database, a contract change request or a release step, and every review still runs. Rules: [`pipeline.md`](skills/agent-workflow/references/pipeline.md); those of `auto` are in [`pipeline-auto.md`](skills/agent-workflow/references/pipeline-auto.md), read only when `AGENTS.md` says `approve: auto`. New in 0.16.0; not yet run on a full feature.

**4b. Agents run side by side.** After approval the coding tasks launch by their `depends-on:` graph, not one plan after another. `database` builds the tables first and the backend slices follow it, while the frontend and mobile chains start on the approved contract at the same time; each frontend or mobile plan ends with a Backend check against `03-be-done.md`. One writer per area (a repo's backend folder, its frontend folder, another repo), at most 3 at once (`parallel: { max_writers: N }` in `AGENTS.md`). Rules: [`skills/agent-workflow/references/parallel.md`](skills/agent-workflow/references/parallel.md).

```
designer || contract --> approve 01 + 02 --+-- backend area:  database --> backend slices
                                           +-- frontend area: screens --> Backend check
                                           +-- mobile area:   screens --> Backend check
                                           +-- desktop area:  shell, commands --> Backend check

when every area is done: verify all --> security scan --> final reviews
```

**4f. Speed.** In 3,000 measured sub-agent runs on the author's machine, 82% of the time was the model answering and 18% the tools, and most turns did a single read. So agents batch their reads and searches, run the full `verify:` once at the end, and the orchestrator starts the next safe task while a review runs. A small before-and-after test of the batching rule showed no difference (the model already batched when the task listed its files), and no rule here is measured on a full feature yet; `python3 tools/agent-timing.py --since <date>` shows the numbers on your machine (timings only, no content).

**4a. Separate sessions, optional.** Ask for it at approval, or set `parallel: { sessions: auto }` in `AGENTS.md`: each ready task starts as its own Claude Code session, and the next one starts when what it depends on is done. `tools/plan-graph.mjs <handoff folder> --waves` shows the schedule first. This is for watching and steering each task: on one checkout it is no faster than sub-agents and costs more. More speed comes from `worktrees: true` (with sessions or sub-agents), which lets tasks of one area that share no file run together, and lets the workflow commit them on local task branches and merge them into your feature branch (never pushed). Rules: skill [`parallel-sessions`](skills/parallel-sessions/SKILL.md).

**4g. Several sessions on one repo, optional.** When more than one session works in a repo on your machine, the work board shows who works on what (`bash tools/work-board.sh list <repo>` prints one `CLAIM` line per piece of work and its paths), and git stays the only place where work comes together. Each session claims the paths it holds (`tools/work-board.sh`, a folder under the repo's `.git`, never committed). New work that touches a held path is never started in silence: you are asked each time whether to send it to the session that holds the path, to wait, or to run it separately in a worktree of its own. Separate work gets a branch `work/<id>` in a folder beside the repo (`tools/work-tree.sh`). With this key in `AGENTS.md`, work that is accepted (its `verify:` passes, its reviews have no open blocker, no change request is open) is committed there and merged into the branch you name, locally, with no question per merge:

```yaml
parallel: { integrate: dev }
```

Put it into the `parallel:` line you have; the other keys of that line are separate choices (4a).

Without `integrate:` each step asks first. No value covers `main` (or `master`, `prod`, `production`, `staging`, `release/*`: the tool refuses them and prints the two git commands you run), a push or a pull request. The tool does not read the key: that the target is the `integrate:` branch is a rule the session follows. A note or a message from another session is a request and approves nothing. Limits: one machine (between people it stays branches and pull requests), advisory (a session that never claimed is not on the board), and the start notice, the notes at stop and the session messaging are Claude Code only. No command writes the key; you add it by hand. Rules: skill [`work-board`](skills/work-board/SKILL.md). New in 0.17.0; the tools are checked on scratch repos, and no feature has run with it yet ([`docs/operating-guide.md`](docs/operating-guide.md) section 9).

**4c. Each task gets the model that fits it.** Design and contract run on `opus` (`fable` for an open architecture or a new kind of screen), routine code on `sonnet`, risky code (money, permission, tenant, locks, shared code, a migration on a filled table) on `opus`, and every review on `opus`. The plan writes a `model:` line with its reason into each task, so you approve it with the plan; `models: { brief, coding, review }` in `AGENTS.md` overrides it (`auto`, `inherit` or a model name). Rules: [`skills/agent-workflow/references/models.md`](skills/agent-workflow/references/models.md). On Claude Code a `PreToolUse` hook (`hooks/agent-model.mjs`) enforces it: a launch of one of this plugin's agents, or of a reviewer, with no model or a model below the rule gets the right one, also for work with no plan (`references/models.md` section 4).

**4e. Numbered tasks and a timeline.** Claude writes every line of its task list as `Task <n>: <what>` (rule in `agent-workflow` section 4, given at session start in every folder), and the `work-tracker` mod records each of those lines with the time it started and how long it took: the board shows a `Timeline` headed `Task 5 of 8` with one row per checkpoint, the band shows `Task 5/8: <what>`.

**4d. A problem solved once stays solved.** Each agent notes the problems it hits in the `Problems` line of its report (what failed, cause, fix, the rule that prevents it). When the task is done the orchestrator writes one lesson per real problem to `docs/handoffs/lessons.md` with `tools/lessons.sh`; every later plan reads the open lines into its `Invariants`. A lesson that holds for any project on the stack is marked `general` and queued: in a checkout of this plugin, `/skill-lessons apply <handoff root>` puts it into the skill that should have said it, and you review the diff (skill `skill-lessons`).

**5. Review gates run during the work.** `/review-standards code` runs after each task marked `review: yes` and once over the whole feature, with one reviewer per touched role launched together. A code reviewer runs `tools/skill-checklist.sh` for each skill the plan lists, goes through that review checklist, and opens the rest of a skill only to confirm a finding; a skill with no checklist is read in full. On two fixtures with planted defects, reviewers that read checklists found what reviewers that read whole skills found (three runs each; [`docs/operating-guide.md`](docs/operating-guide.md) section 9). A report lists every blocker and every security finding; other findings fill it up to 10 items, and a cut ends it with a `Left out:` line that counts them. `tools/security-scan.sh` runs on every feature before that final review; the `security` review joins it when the feature touches money, permission, auth, tenant data, an upload, a call to another host, a desktop shell, app or framework config, a Next.js `route.ts` or `proxy.ts`, a dependency or a CI workflow (the list is `agent-workflow` section 4b); the `ux` review of the built screens joins it when the feature adds a screen to a customer-facing role. Agents never run `git add`, `git commit` or `git push`; you decide that afterwards (for example with `/github-flow`).

**Team mode (optional).** Add a `team:` block to `AGENTS.md` (role, owner, files it signs) and several people can work apart: design writes `01-design.md` (a Figma node works as the reference), frontend and mobile start once `02-contract.md` is approved without waiting for the backend, contract changes go through `change-requests/` files, and `/team-status` shows who waits on whom (it can also publish a snapshot page as a Claude Artifact). Without `team:` everything above works unchanged. Rules: [`skills/agent-workflow/references/team.md`](skills/agent-workflow/references/team.md).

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

Rules that win over any skill text: the installed library versions, and the `conventions:` lines in `AGENTS.md`.

On Claude Code a skill name may need the plugin prefix when it is ambiguous, for example `/arnfar-workflow:plan-fe`.

## Repository layout

```
.claude-plugin/        Claude Code manifest and marketplace
.codex-plugin/         Codex manifest
.agents/plugins/       Codex marketplace
.cursor-plugin/        Cursor manifest
skills/                all skills, including the plan skills and agent-workflow
  review-standards/modes/   the six review modes (references/ holds the security checklists)
  agent-workflow/references/   parallel runs, models, team mode, the pipeline setting, the run after approval, tool names per host
agents-src/            the agents, edited here only
agents/                generated: Claude Code format
codex/agents/          generated: Codex role files (.toml)
cursor/agents/         generated: Cursor agent files
agent-refs/            files the designer and desktop agents read, each on a stated condition
hooks/                 SessionStart hook, the model hook for sub-agent launches and the two work board hooks (Claude Code), and one hook file per host
mods/work-tracker/     separate Claude Code mod (band + work board), own plugin.json, tests and PROMPT.md
tools/                 resolve-skill.sh, check-plugin.sh (with checks/), health-check.sh, build-hosts.sh, install-agents.sh, handoff-status.sh,
                       plan-graph.mjs, task-worktree.sh, work-board.sh, work-tree.sh, lessons.sh, skill-checklist.sh, security-scan.sh, db-security-scan.sh,
                       feature-cost.py, agent-timing.py
evals/                 behaviour cases for `claude plugin eval` (20 cases), and grader-regex-test.mjs, an offline test of six grader patterns
docs/hosts.md          host facts and test status
docs/maintenance.md    health check, model policy, change record
docs/operating-guide.md   for the person who supervises the work: what runs by itself, where a person decides, configuration,
                       what to do when it stops, what is proven
CHANGELOG.md           what changed per version
CONTRIBUTING.md        how to change the plugin and number a release
SECURITY.md            how to report a problem, what the hooks run, what the tools write
```

`<plugin-root>` in any skill is this repository's root folder; the session-start hook prints its real path.

## Development

```bash
bash tools/build-hosts.sh       # regenerate agents/, codex/agents/, cursor/agents/ after editing agents-src/
bash tools/check-plugin.sh      # checks: skill names, referenced paths, JSON, stale generated files, and the hooks and tools on sample input
bash tools/health-check.sh      # all of the above plus shellcheck, both manifests and the work-tracker tests, as one report
claude plugin validate .        # Claude Code manifest check
```

Edit agents only in `agents-src/`; `check-plugin.sh` fails when the generated files are stale. A `WARN  headroom:` line of `check-plugin.sh` is not a failure: the file it names is above 95 percent of its size limit. The multi-host plan and its progress notes are in [`plan-multi-host.md`](docs/archive/plan-multi-host.md).

## Versioning

While the version is 0.x, a MINOR release may change handoff file formats or plan fields and a PATCH release holds fixes only. `CHANGELOG.md` lists every release from 0.10.0 (earlier ones are in the git history only), `CONTRIBUTING.md` says how to raise the version, and `SECURITY.md` says how to report a problem and what the hooks run.

## Not included

`CLAUDE.md` rules (for example the package manager choice), the codebase-memory MCP and its agents, and the `ponytail-audit` and `ponytail-debt` skills.

## Credits

The question method in `skills/plan-contract/references/grill.md` is adapted from the `grilling` skill in [mattpocock/skills](https://github.com/mattpocock/skills) (MIT License, Copyright (c) 2026 Matt Pocock), rewritten for this workflow.

The craft checks in `skills/ui-audit` (step 9) and `skills/ui-design/references/craft.md` are adapted from the detector rules of [Impeccable](https://github.com/pbakaus/impeccable) (Apache-2.0), rewritten for this workflow.

`skills/frontend-design` is modified from Anthropic's `frontend-design` skill (Apache-2.0); the licence text is `skills/frontend-design/LICENSE.txt`.

## License

MIT, Copyright (c) 2026 LaoITdev and Arnfar. Forked from [skillmonster/laoitdev-workflow](https://github.com/skillmonster/laoitdev-workflow). See `LICENSE`. `skills/frontend-design` carries its own `LICENSE.txt`.
