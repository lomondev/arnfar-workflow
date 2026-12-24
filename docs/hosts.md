# Host facts

Status of each fact. `read` = taken from another plugin's installed files or from code on this machine, not run. `run` = executed by us. `open` = not known.
Updated by Phase 1 step 1 (spike). Smoke-test results are added at the bottom in step 6.

## Plugin layout

| Host | Manifest | Marketplace | Declares | Status |
|---|---|---|---|---|
| Claude Code | `.claude-plugin/plugin.json` | `.claude-plugin/marketplace.json` | skills, commands, agents, hooks | run (`claude plugin validate`) |
| Codex | `.codex-plugin/plugin.json` | `.agents/plugins/marketplace.json` (source `{ "source": "local", "path": "./" }` since 0.16.0) | `skills`, `hooks`, `interface` | read (superpowers, ponytail); not run |
| Cursor | `.cursor-plugin/plugin.json` | open | `skills`, `hooks` | read (superpowers) |

Commands and agents are not declared by the Codex or Cursor manifests we read, so commands ship as skills.

## Hooks

| Host | Config file shape | Plugin-root variable | Output the hook must print | Status |
|---|---|---|---|---|
| Claude Code | `{"hooks":{"SessionStart":[{"matcher":"startup\|clear\|compact","hooks":[{"type":"command","command":...}]}]}}` | `CLAUDE_PLUGIN_ROOT` | plain stdout, or `{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":...}}` | run (plain stdout) |
| Codex | same file as Claude (`claude-codex-hooks.json` in ponytail) | `CLAUDE_PLUGIN_ROOT` in the hook command; `PLUGIN_DATA` marks Codex | `{"hookSpecificOutput":{...,"additionalContext":...}}` | read |
| Cursor | `{"version":1,"hooks":{"sessionStart":[{"command":"./hooks/..."}]}}` (relative path) | `CURSOR_PLUGIN_ROOT`; `CURSOR_VERSION` marks Cursor and is also set when Cursor runs a Claude-format hook | `{"additional_context":...}` only | read |

A second Claude Code hook, `PreToolUse` on `Agent|Task` (`hooks/agent-model.sh` runs `agent-model.mjs` on node or bun), sets the model of each sub-agent launch (`agent-workflow/references/models.md` section 4). Run on 2026-12-18 with `claude -p --plugin-dir`, Claude Code 2.1.348: in `default` mode `updatedInput` (the whole input, no `permissionDecision`) rewrote the launch and the designer agent ran on opus; in `auto` mode a changed input is refused by the classifier, so there the hook answers `permissionDecision: deny` with the arguments to pass, and the second launch ran on opus. Codex and Cursor: not wired, not run.

Emitting both `additional_context` and `hookSpecificOutput` injects twice on hosts that read both, so `session-start.sh` detects the host and prints one shape. Detection: Cursor (`CURSOR_VERSION`) gets `additional_context`; everything else (Codex, Claude Code) gets `hookSpecificOutput`, so the script does not need to tell those two apart. The script injects the full rule only when `${CLAUDE_PROJECT_DIR:-$PWD}/AGENTS.md` (or `CLAUDE.md`) has a `repos:` line; elsewhere it prints a one-line notice (Claude Code sets `CLAUDE_PROJECT_DIR`; Cursor and Codex are assumed to start hooks in the workspace, unverified). Since 0.16.0 that notice names `/project-profile`, and `/plan-desktop` for work on a desktop app. On Claude Code the rule goes out as two hooks, `--part 1` and `--part 2`, because of the 10,000 character limit in the audit of 2026-12-22 below; Cursor and Codex get the whole rule from one call. Since 0.16.0 section 7 of the rule is sent only when the profile has a `team:` block (rows under "Release 0.16.0" below).

Since 0.17.0 `hooks/hooks.json` names two more scripts, for the work board (skill `work-board`). `hooks/work-board-start.sh` is a third `SessionStart` command of its own, so it has its own 10,000 character limit and the two parts of the rule are not touched; it prints a notice of at most 1,500 characters when the board of the repo has claims, and nothing otherwise (it reads the first 40 claim files of a board and counts the others). `hooks/work-board-stop.sh` is a `Stop` hook: when claims of the session have unread notes it answers `{"decision":"block","reason":"<the notes>"}` once and marks the notes read; every line of note text has `> ` before it. Claude Code only: `hooks/codex-hooks.json` and `hooks/hooks-cursor.json` do not name them, so Codex and Cursor get no notice and no notes at stop. Their status is in the rows under "Release 0.17.0" below.

## Sub-agents

| Host | Where they live | Format | Status |
|---|---|---|---|
| Claude Code | plugin `agents/*.md` | markdown + frontmatter | run |
| Codex | `~/.codex/agents/*.toml` (user's home, not the plugin) | `name`, `description`, `sandbox_mode`, `developer_instructions`; needs `[features] multi_agent = true` | read (existing files in `~/.codex/agents/`) |
| Cursor | `~/.cursor/agents/*.md` (user's home; no `agents` field in the plugin manifest we read) | same markdown + frontmatter as Claude Code (`name`, `description`, `model`); the existing `~/.cursor/agents/*.md` files are identical to the Claude ones | read |

Phase 2 decision: agents for Codex and Cursor are generated from `agents-src/` by `tools/build-hosts.sh` (names `arnfar-<agent>`) and copied only by the opt-in `tools/install-agents.sh <codex|cursor> --apply`, which never overwrites a file and never edits `config.toml`.

## Skill invocation and implicit loading

| Host | Invoke by name | Stop the model loading a skill by itself | Status |
|---|---|---|---|
| Claude Code | `/arnfar-workflow:<skill>` or `/<skill>` | `disable-model-invocation: true` | read (superpowers release notes) |
| Codex | open | per-skill `agents/openai.yaml` exists; fields for this are open | open |
| Cursor | open | open | open |

Decision recorded: the plan skills are **not** set to explicit-only. The workflow rule tells the model to run `/plan-fe`, `/plan-be` and `/review-standards` itself, which `disable-model-invocation` would block.

## Not possible here

- `cursor-agent` is installed but not signed in, so no headless Cursor test.
- `codex` is not on PATH, so no Codex test. The Codex and Cursor GUI checks in step 6 need the user.

## Smoke test results (Phase 1, step 6)

| Check | Claude Code | Codex | Cursor |
|---|---|---|---|
| Manifest parses; `claude plugin validate .` | run: pass (only warnings: author, license) | JSON parses only | JSON parses only |
| `tools/check-plugin.sh` (61 skills, every `<plugin-root>` path exists, no host variable, JSON parses) | run: pass | same files | same files |
| Hook script prints the right shape | run: `hookSpecificOutput` | run: same shape, via `bash -c 'exec "$CLAUDE_PLUGIN_ROOT/..."'` | run: `additional_context` when `CURSOR_VERSION` is set |
| `resolve-skill.sh` finds a skill in the plugin (`--explain plan-fe`) | run: pass | n/a (shell) | n/a (shell) |
| Plugin installs and loads in the host | run: pass on 2026-11-26, `--scope local` from a local folder; `claude plugin details` listed 61 skills, 5 agents, 1 hook; then uninstalled and removed, settings files byte-identical to before | **not run** (`codex` not on PATH) | **not run** (`cursor-agent` not signed in) |
| `/plan-be` or `plan-be` writes a plan with resolved skill paths | run: pass on 2026-11-27 (see "First real session") | **not run** | **not run** |
| Invocation name, implicit-loading control, agents in plugin | known for Claude | open | open |

To finish step 6 the user runs, per host: install from this folder, start a session in a sample repo, check that the session shows the workflow rule, run `plan-be` on a small request, and note the result here.

## Phase 2 test results

| Check | Result |
|---|---|
| `tools/build-hosts.sh` reproduces the Claude agent files byte for byte from `agents-src/` | run: pass (5 files, `cmp`) |
| `tools/build-hosts.sh --check` exits 1 when `agents-src/` changes without a rebuild | run: pass |
| `tools/install-agents.sh codex --apply` and `cursor --apply` in a throwaway `HOME`: copies, fills `{{PLUGIN_ROOT}}` with the real path, skips existing files on a second run, detects `multi_agent = true` | run: pass |
| Dry run against the real `~/.codex/agents` and `~/.cursor/agents` | run: lists 10 files to copy, nothing written, no name clashes (`arnfar-` prefix) |
| Generated `.toml` parses with a real TOML parser | **not run** (no TOML parser on this machine: Python 3.9 has no `tomllib`); structure checked by hand: 4 keys, one literal `'''` string |
| Codex loads a `arnfar-*` role and `spawn_agent` accepts it as `agent_type` | **not run** (no `codex`) |
| Cursor lists and runs a `arnfar-*` agent | **not run** (`cursor-agent` not signed in) |
| `/review-standards plan` end to end on Codex | **not run** |

## Install and remove test (Claude Code, 2026-11-26)

- `claude plugin marketplace add <folder> --scope local`, then `claude plugin install arnfar-workflow@arnfar --scope local`, run from a throwaway folder. Both succeeded.
- `claude plugin details`: 61 skills, 5 agents, 1 SessionStart hook, 0 MCP servers. **Always-on cost about 8,455 tokens per session** (skill descriptions; the hook text is separate and not counted there). Per-skill cost on invoke is 0.7k to 5.3k.
- From the installed cache copy: `tools/check-plugin.sh` passed, the hook printed the cache path as the plugin root, and `resolve-skill.sh --explain plan-fe` returned the cache copy as the central tier.
- Agent installer, run against the real home folders: 10 files copied, content checked (no unfilled `{{PLUGIN_ROOT}}`), then deleted by exact name.
- Cleanup: `claude plugin uninstall` and `marketplace remove`, plus the orphaned cache copy under `~/.claude/plugins/cache/arnfar`. `settings.json`, `installed_plugins.json` and `known_marketplaces.json` have the same checksums as before; the marketplace, plugin and agent folder listings are identical.
- Still not run: a real session that triggers the hook and runs `plan-be`, and anything on Codex or Cursor.

### Second install and remove test (Claude Code, after the Grill changes)

- Same procedure (`--scope local`, throwaway folder), same result: installed and uninstalled cleanly; `claude plugin details` showed 61 skills, 5 agents, 1 hook, **always-on still about 8,455 tokens** (the Grill added no always-on cost). On-invoke sizes: `plan-fe` ~4.2k, `plan-be` ~3.2k, `plan-contract` ~3.4k, `plan-mobile` ~3.4k, `agent-workflow` ~1.7k.
- From the cache copy: `tools/check-plugin.sh` passed, `plan-contract/references/grill.md` and the missing-rules sentence in all 5 agents were present, the hook text contained the one-Open-questions-list rule, and `resolve-skill.sh` returned the cache copy.
- Agent installer into the real `~/.codex/agents` and `~/.cursor/agents`: 10 files, no unfilled `{{PLUGIN_ROOT}}`, the missing-rules sentence present in 5 of 5 per host; then those 10 files were deleted by name.
- After cleanup the marketplace list, plugin list, agent folders and the three settings files (checksums) matched the state before the test. The orphaned cache folder was removed by hand.
- Still not run: a real session where the hook fires and a plan command asks the Grill questions; anything on Codex or Cursor.

### Third install and remove test (Claude Code, after moving the bootstrap sections)

- Same procedure (`--scope local`, throwaway folder). Installed and removed cleanly; settings files, plugin list, marketplace list, cache folder and agent folders matched the snapshot taken before.
- `claude plugin details`: 61 skills, 5 agents, 1 hook, always-on still about 8,455 tokens. On invoke: `backend-standard` ~2.9k, `tanstack-form` ~4.5k, `plan-be` ~3.2k, `plan-fe` ~4.2k (no baseline for the first two was taken before the move).
- Cache copy: `check-plugin.sh` passed, both `references/bootstrap.md` files present, the bootstrap pointer present in `backend-standard`, `tanstack-form`, `plan-be` and `plan-fe`.
- Finding: `resolve-skill.sh --explain backend-standard` returns `~/.claude/skills/backend-standard` (user tier) before the plugin copy. The old user copies are the unmoved versions, so a real run on this machine reads them and shows no saving until those copies are moved away (decision D in `docs/archive/plan-multi-host.md`).
- Still not run: a real session.

## First real session (Claude Code, 2026-11-27)

A throwaway project (`dental-clinic-test`: Go backend, React frontend, no git), plugin installed with `--scope local` from this folder, one Claude Code session started in it with a real feature request (appointments, deposits, bills, payments). Sources: counts from the session transcript, the files it wrote under `docs/handoffs/dental-clinic-appointments-payments/`, and the session's own reports. Not re-run or checked line by line by us.

- Hook: the workflow rule and the `Plugin root:` line were in the session (56 mentions in the transcript).
- `plan-contract`: the Grill was read (`plan-contract/references/grill.md`, 7 mentions) and `00-brief.md` ends its constraints with `Grill: fired; rounds: 1; questions: 6; new rules: 13`.
- `review-standards` ran many times (90 mentions). Per the session's reports: the handoff review found 10 gaps, and code reviews of `review: yes` tasks found real defects (schema checks, a lock-order and isolation gap, an approve race that needed a contract change).
- `plan-be` wrote 4 files (28 tasks as of the last report) and `plan-fe` 3 files (20 tasks), with skill paths resolved to the plugin copy ("plugin copies, no override").
- Bootstrap move: `plan-be` listed `backend-standard/references/bootstrap.md` for 2 scaffold tasks, and the backend agent transcript shows it reading that file before it scaffolded the project. `plan-fe` listed `tanstack-form/references/bootstrap.md` in one task; no frontend agent has run yet, so that read is not confirmed.
- Backend: tasks 1 to 19 written and checked by the session (`go vet`, `go build`, `go test`); these are its reports.
- Cost (measured by us on the transcripts of the 20 backend writer agents; reviewers not measured): context at the start of a task about 60K tokens, at the end 94K to 352K; cache reads 0.3M to 18M tokens per task, 114M in total; skill text about 6 to 8% of that. The session's "100K to 290K per task" matches the end-of-task context size, not usage. Whole-run cost and the comparison with the earlier baseline are not done.
- Known issue, not reproduced: `resolve-skill.sh` printed NOT FOUND for plugin skills when sub-agents ran it from `backend/`.
- Still not run: frontend execution and its code review, `/github-flow`, `/project-profile` on a real repo, light mode, `plan-mobile`, Codex, Cursor.

## Team mode (v0.4.0, Claude Code)

New: `plan-design`, `team-status`, `skills/agent-workflow/references/team.md`, `tools/handoff-status.sh`; 65 skills. Active only when `AGENTS.md` has a `team:` block.

| Check | Result |
|---|---|
| `tools/check-plugin.sh` | run: pass (65 skills) |
| `tools/handoff-status.sh` on a fixture workspace: owner per file, `unsigned` roles, `approved!MISMATCH` when a file says approved without every signature, change requests list the affected roles that have not acked | run: pass |
| Dry run 1 and 2: a fresh sub-agent followed `plan-design` as the design owner, then `team-status`, on a fixture (Go + React, `team:` with three roles). Covered: design from scratch, supplied `01-design.md`, status table, a change request. Findings fixed (the status script missed unsigned roles; `inputs:`, `files:` of a change request and the design re-check were unclear) | run: pass; plans were written, no sub-agent launched |
| `/review-standards plan` and `/review-standards handoff` with a `team:` project | **not run** (skipped in both dry runs); the `handoff` mode does not know `approved-by` |
| `designer`, `contract`, `backend`, `frontend` agents run in team mode on a real feature | **not run** |
| Solo project (no `team:`) behaviour | read: the only edits that reach it are the `01-design.md` skip in `plan-contract` step 7 and one line in `agent-workflow`; **not run** end to end |
| Figma node as `feature reference`: read by the orchestrator through the Figma tools and saved under `docs/handoffs/<feature>/reference/` (0.16.0; before, the `designer` agent read it) | **not run** |
| `team-status` published as an Artifact page | **not run** |
| Codex, Cursor | **not run** |

Known limits: `approved-by` and `owner` are records, not access control. The status page is a snapshot that must be published again after a change.

## Audit of 2026-12-22 (Claude Code 2.1.355)

Full record: [`maintenance.md`](maintenance.md). Host facts that changed status:

| Fact | Status |
|---|---|
| `session-start.sh` on bash 5.2: an `&` in the plugin path was replaced by the matched text, so every path after section 0 came out as `<plugin-root>` again | run: reproduced on bash 5.2.15 (Debian container), fixed (`shopt -u patsub_replacement`), run again on 5.2.15 and on 3.2.57 (macOS) |
| The Agent tool's `model` argument takes an alias (`haiku`, `sonnet`, `opus`, `fable`), not a full id and not `inherit`; a sub-agent's frontmatter takes all three | read (sub-agents docs); the hook now maps a full id of a `model:` line to its family alias |
| An alias moves to the newest model of its family by itself; `ANTHROPIC_DEFAULT_<FAMILY>_MODEL` holds one on a version | read (model configuration docs); run: `health-check.sh --live` saw `haiku` = `claude-haiku-5-5`, `sonnet` = `claude-sonnet-5-6`, `opus` = `claude-opus-5-6`, `fable` = `claude-fable-5-2` |
| `updatedInput` from a `PreToolUse` hook with no `permissionDecision` | run on 2.1.348 (above) and again on 2.1.355 (`claude -p --plugin-dir`, session on `haiku`): in `default` mode a backend launch written with no model ran on `claude-sonnet-5-6`; in `auto` mode the launch was refused once with the arguments, sent again with `model: "sonnet"` and ran on `claude-sonnet-5-6`. The docs only describe `updatedInput` combined with `allow` or `ask`, so this is behaviour we rely on, not a documented contract: run it again after a Claude Code update that touches hooks |
| `permission_mode` in hook input: `default`, `plan`, `acceptEdits`, `auto`, `dontAsk`, `bypassPermissions`; not every event carries it | read (hooks docs). A launch with no `permission_mode` gets the refusal with the arguments, which works in every mode |
| SessionStart also has the matchers `resume` and `fork`; the docs say the hook runs again on resume "so they can refresh their context". Our Claude Code matcher is `startup\|clear\|compact` | run on 2.1.355 (`claude -p --resume <id>`): the hook did not run again (no new SessionStart entry in the transcript) and the text of the first start was still in the context (the resumed session quoted the plugin root from it). `resume` stays out of the matcher: adding it would inject the rule twice |
| Claude Code keeps at most 10,000 characters of one hook's text (`additionalContext`, plain stdout, `systemMessage`); a longer text is saved to a file and the model gets the first 2,000 characters and the path, with nothing that tells it to read the file. Each hook's text is measured on its own | read (hooks reference) and run on 2.1.355 with scratch hooks: 9,990 characters arrived in full, 10,010 as a preview, two hooks of 8,000 each both in full. The injected rule has been longer than 10,000 since 0.8.0 (10,442; 14,015 in 0.15.0): a session in a profiled workspace got sections 0 and 1 and a cut-off, so the sub-agent rules, review gates, skill lookup and the task-list rule were not in its context. Fixed in 0.15.1: `hooks.json` runs `session-start.sh --part 1` and `--part 2` (8,204 and 6,536 characters). Run: both arrived in full and the session listed sections 0 to 7 (0.15.1 sent section 7 to every profiled workspace; since 0.16.0 it is sent only with a `team:` block, see "Release 0.16.0" below). The two notes can arrive in either order, so each one names the other |
| The same limit on Codex and Cursor | **open**: not run. They get the whole rule from one call; if a host cuts it, give that host's hook file the two `--part` calls |
| Per-launch `effort` argument on the Agent tool | read: needs Claude Code 2.1.292 or later. On an older version the hook's `effort` is an unknown argument: **not run** |

## Release 0.16.0 (Claude Code 2.1.355)

Full record: [`maintenance.md`](maintenance.md).

| Fact | Status |
|---|---|
| `desktop` agent (`agents/desktop.md`, `codex/agents/desktop.toml`, `cursor/agents/desktop.md`), `/plan-desktop`, `desktop-app` | generated and checked by `check-plugin.sh`. Run once, on Claude Code only: in the full feature run of 2026-12-22 (`docs/maintenance.md`, "Full feature run") the plan had 8 desktop tasks and the `desktop` agent was launched 8 times on a scratch Tauri 2 repo, on the plugin as it stood after round 1; checked by hand afterwards, `bun run typecheck`, 272 tests, `cargo check` and 30 Rust tests passed. The app was never started and no release build was made. **Not run** on a real desktop project, in Codex or in Cursor. No Tauri or Electron app was built from nothing with it: the run added one feature to a Tauri 2 app that was built by hand. The agent reads `agent-refs/desktop-*.md` with `cat` on a stated condition; those four files came in round 2, so that run did not have them, and no model run has read them (`docs/maintenance.md`, "Not run, and so not shown to work") |
| A sub-agent file's `tools:` and `disallowedTools:` lines (each agent now declares its tools) | read (sub-agents docs) and run on 2.1.355 (`claude -p --plugin-dir <this repo> --allowedTools Agent`, one session that launched all seven agents with a start-up prompt): each answered. `designer`, `contract`, `database` and `backend` (allow list) reported `Read`, `Bash`, `Write`, `Edit`; `frontend`, `mobile` and `desktop` (deny list) reported those plus `ToolSearch` and the session's MCP tools, and no `Agent` or `Skill`. `Grep` and `Glob` of the allow list were not among the tools this version gave. No agent did a task in that run. It was made before the three rounds of fixes; the `backend`, `designer` and `desktop` agent files changed after it; they were launched again only in the full feature run (designer 1, backend 2, desktop 8), on the plugin as it stood after round 1 |
| The session-start rule in 0.16.0 | run by hand (the hook called on scratch workspaces, bash 3.2.57): at the repo path the parts are 8,568 and 7,346 characters with sections 0, 0a, 1, 2, 3 and 4, 4b, 5, 6; with a `team:` block 8,570 and 7,750, and part 2 also has section 7. Part 1 takes as many whole sections as fit in 10,000 characters with its header. With the plugin in a folder whose path is 250 characters the parts are 9,828 and 8,816 (9,830 and 9,430 with a `team:` block), at 277 they are 9,990 and 9,005 (9,992 and 9,646), and at 278 section 3 moves to part 2, which is then 13,532: over the limit (measured again after round 4, which added 132 characters to part 2). In a folder with no profile part 1 prints the notice (875 characters) and part 2 prints nothing |
| `claude -p --plugin-dir <this repo>` in a profiled scratch workspace while 0.15.0 is installed | run on 2.1.355 (`--permission-mode dontAsk --strict-mcp-config --output-format json --verbose`, one turn with no tool call): the session's plugin list had one `arnfar-workflow`, version 0.16.0, source `arnfar-workflow@inline`, at the repo path; the installed 0.15.0 was not loaded. 42 skills and 7 agents of the plugin were listed. Both session-start parts arrived: the session named sections 0, 0a, 1, 2, 3 and 4, 4b, 5, 6 (the workspace has no `team:` block). `--strict-mcp-config` did not drop the MCP server of another installed plugin. The turn cost 47,128 cache-write tokens before any work |
| Tool names in a headless session | run on 2.1.355 (the same turn): the tool list has `Task` (the sub-agent tool), `TaskCreate`, `TaskUpdate`, `TaskList`, `TaskGet`, `TaskStop`, `SendMessage`, `Skill`, `Glob` and `Grep`; there is no `TodoWrite`. Bash was not sandboxed (`sandbox_enabled: false`) |
| A fix round resumes the agent that wrote the file (`SendMessage` to the agent id on Claude Code) | read (the tool's own description); run on Claude Code in the full feature run of 2026-12-22, on the plugin as it stood after round 1: 18 fix rounds resumed the writing agent (`docs/maintenance.md`, "Full feature run"). **Not run** in Codex or Cursor. A host that cannot resume launches a new agent, as before |
| `pipeline: { approve: once \| auto }` | static checks (`tools/checks/pipeline.sh`), and the eval cases `pipeline-once`, `pipeline-team-ignored`, `pipeline-auto-stops` and `pipeline-auto-approves` (each run with 1 or 2 runs per arm: 1.00 with the plugin, scores in `maintenance.md`). The cases ask what the workflow would do. The rules of `auto` are in `references/pipeline-auto.md`, read only with `approve: auto`; **not run**: a feature under `approve: auto`. What is asked between the intake and the one stop is in `references/pipeline-questions.md`, which came after every one of those eval runs: `references/pipeline-questions.md` (round 3) is checked as text only |
| `tools/security-scan.sh` | run on scratch repos on bash 3.2.57 (macOS): the built-in rules, the three scan modes, the exit codes 0, 1, 2 and 3 (3: paths were given and none was read). With `SECURITY_SCAN_TOOLS=none` the same fixtures gave the same output, line for line, in three Linux images that were already on the machine (bash 5.2 and 5.3; gawk 5.2.1, mawk 1.3.4 in two builds, busybox 1.37.0 awk, grep and sed). No image has git, so `--base` ran there only against the recorded output of the macOS git (2.55.0): `--base` with a real git on Linux is **not run**. In the second round the check file `tools/checks/security-mode.sh` ran in the same images with no failure. Of the outside scanners only `bun audit` ran for real, before the rounds; gitleaks, trufflehog, osv-scanner, cargo audit, semgrep and trivy were tested with stand-in programs, since none is installed here |
| `tools/db-security-scan.sh` | run on scratch folders on bash 3.2.57 (macOS) and in the same three Linux images (GNU and busybox find, grep, xargs): a file list as separate arguments, in one argument by line and by space, wrong paths, test and build folders, the exit codes 0, 1, 2 and 3. Its check file `tools/checks/db-scan.sh` ran in those images with no failure. Both scanners gave the same lines there as on macOS on scratch fixtures (23 calls, 507 lines) |
| A host's own security review (Claude Code `/security-review`, a security plugin of the host) | may be run in addition; `review-standards security` does not depend on it and was not compared with it |
| The Codex and Cursor manifests carry the same author, homepage, repository, license and keywords as the Claude Code one | read; **not run** on either host |
| `.github/workflows/check.yml` | the form on `main` (one `ubuntu-latest` job: `bash tools/check-plugin.sh` and the shell syntax of `tools/` and `hooks/`) ran on every push to `main` from 0.10.0 to 0.15.0: 6 runs, all green (`gh run list`, read on 2026-12-22). The form of this release (a matrix with `macos-latest`, the system bash first in `PATH`, the shellcheck step) ran once, on the push of 0.16.0 to `main` on 2026-12-22 (run 51107810782, commit `0d98764`): both jobs green. `ubuntu-latest` (image ubuntu-26.04, bash 5.3.9): `check-plugin.sh` ended with `OK: plugin checks passed (42 skills)`, the shell syntax step passed, `shellcheck -S warning` ran and passed. `macos-latest` (image macos-26-arm64, bash 3.2.57): the checks and the shell syntax passed; the lint step printed `SKIP shellcheck: not installed on Darwin`. **Not run**: the `pull_request` trigger. A push to another branch starts nothing |
| `skills/github-flow/assets/ci.yml` (pull-request workflow that runs each role's `verify:`) | read; **not run** on a runner |


## Release 0.17.0 (Claude Code 2.1.355)

Full record: [`maintenance.md`](maintenance.md), release 0.17.0. The work board covers the sessions and worktrees of one repo on one machine.

| Fact | Claude Code | Codex | Cursor |
|---|---|---|---|
| `tools/work-board.sh` (claims and notes under the git folder of the repo) | run on scratch git repos on bash 3.2.57 (macOS, git 2.55.0) by `tools/checks/work-board.sh`, a part of `tools/check-plugin.sh`: every command, the exit codes 0, 1, 2 and 5, stale claims (also one that comes back), the lock, `GIT_DIR` in the environment, paths in another case under `core.ignorecase`, 500 paths against 500. By hand: two claims on one path started together, 15 rounds, one won each time. On Linux the same check file passed in the CI run of this release on `ubuntu-latest` (bash 5.3.9), which runs the GNU forms of `stat`, `date` and `find -mmin`; **not run** in a session there | a shell script, the same file: **not run** in the host | the same: **not run** in the host |
| `tools/work-tree.sh` (a worktree and a branch `work/<id>`, `sync`, `integrate`) | run on scratch git repos by the same check file: the exit codes 0 to 6, the refused targets in any letter case, a target that is another spelling of `main` or a symbolic ref to it, a conflict that is taken back, a commit that lands after the merge, the worktree and the claim gone after `integrate`. The spelling case needs a disk that ignores case (the macOS default): on another disk the same case passes because there is no such branch. **Not run**: two `integrate` calls at the same moment; a target checked out in a linked worktree other than the main checkout; a bare repo; a submodule; a git older than 2.55 | **not run** in the host | **not run** in the host |
| The skill `work-board` and the rule files that point to it | text checks (`tools/checks/work-board-rules.sh`); `tools/check-plugin.sh` counts 43 skills. The eval cases ran once per arm on 2026-12-23 (`claude plugin eval`, 2.1.355): `work-integrate-protected` 1.00 with the plugin and 0.00 without; `work-board-overlap` 1.00 in both arms, so no difference is shown. **Not run**: the three graders added to `work-board-overlap` afterwards; a session of a real feature that asks the overlap question | listed like every skill; **not run** | listed like every skill; **not run** |
| `hooks/work-board-start.sh` (notice at session start) | run on scratch repos by `tools/checks/work-board-hooks.sh`. One `claude -p` session on 2.1.355, before the review fixes (the hook engineer's run): its answer gave the notice with the claim line. On Linux its check file passed in the CI run of this release. **Not run**: an interactive session, the desktop app, the `clear` and `compact` starts, a session on Linux | no hook: not named in `hooks/codex-hooks.json` | no hook: not named in `hooks/hooks-cursor.json` |
| `hooks/work-board-stop.sh` (notes handed over when the session tries to stop) | run on scratch repos by the same check file. One `claude -p` session on 2.1.355, before the review fixes: (the hook engineer's run): a note on its claim kept it from stopping once (3 turns); it then declined the request of the note because it did not come from the person. **Not run**: the hook as it is now (note lines behind `> `) in a real session; whether the host drops a block answer after the notes were moved to `read/` | no hook. A session reads its notes by hand: `work-board.sh notes <repo> <id> --take` | no hook. The same command by hand |
| A message to another session of this machine (`ListAgents`, then `SendMessage` to a session name) | read: both tools are in the tool list of a session on 2.1.355, and their descriptions say what the skill relies on (a message is read at the receiver's next tool round; a send that succeeded is not an answer; a session in another permission mode holds the message for its user). That 2.1.224 is the first version with them is the design's figure and was not checked. **Not run**: no message was sent between two sessions | no such tool known: a note is written | no such tool known: a note is written |
| A message to a session of the desktop app | read (the tool descriptions of the app on this machine): the app has a tool that sends to a session id, and its own text prefers `SendMessage`. The same descriptions say that a session id is never taken from a file, so the skill finds the holder in the app's own session list (by its name or folder) and sends to the id that list gives, never to an id read from a claim; not listed: a note. **Not run** | n/a | n/a |
| A session name others can message (`claude --name work-<id>`; `name` of the desktop app's start tool) | read: `claude --help` on 2.1.355 lists `-n, --name <name>` and `--session-id <uuid>`; the app's start tool takes a name of at most 24 characters of `[a-z0-9-]`, so `work-<id>` fits only for an id of 19 characters or fewer. Run once on 2.1.355: `claude -p --session-id <uuid>` gave that uuid as the `session_id` of its JSON result (the model call itself ended on a usage limit). **Not run**: that `SendMessage` reaches a terminal session by its `--name` | n/a | n/a |
| An ended session continued with `claude -p --resume <session_id> "<text>"` in its worktree | `claude --help` on 2.1.355 lists `--resume`. `claude -p --resume <id>` was run once for another question (the audit of 2026-12-22 above: the session went on with its context). **Not run** for handing over work, and not with a session id read from a claim | n/a | n/a |
| A `claude -p` session in bare mode cannot receive a message | the design's statement. `claude --help` on 2.1.355 lists `--bare` as a mode that skips hooks; whether such a session receives was **not run** | n/a | n/a |
| `CLAUDE_CODE_SESSION_ID` in the environment of a shell tool call | run on 2.1.355: in a shell call of one session on this machine the variable was set, to an id of 36 characters. That session was a sub-agent of another one; whether its id is its own or its parent's was not looked at. A `claude -p` session started from another session's shell (the hook engineer's probe run): the variable was set in its `SessionStart` hook and in its `Stop` hook, to its own id, the `session_id` of the hook input. An interactive terminal session was not tried | **open**: not run | **open**: not run |
| `session_id` in the input of a `Stop` hook, and `{"decision":"block","reason":...}` as its answer | run on 2.1.355 in `claude -p` sessions (the hook engineer's runs): the Stop input held `session_id`, `stop_hook_active` and `last_assistant_message`, and after the block answer the session took another turn. The hook finds the id only within the first 64 KB of the input | n/a | n/a |

Known limits: the board is advisory and has no access control (any session can release any claim). The Stop hook hands over nothing on a stop with `stop_hook_active: true`, and `WORK_BOARD_HOOKS=off` turns both hooks off; both rules were run on fixtures only, not in a real session. Anyone who can write into the git folder of the repo can write a claim or a note (`SECURITY.md`). A claim written by `work-tree.sh start` carries the session id of the session that ran `start`, so notes for that work reach the starter until `work-board.sh claim <repo> <id> --session-id <sid>` names the work session.

## Release 0.18.0 (Claude Code 2.1.357)

Full record: [`maintenance.md`](maintenance.md), release 0.18.0. Read on 2026-12-24: the best-practices page, and the sub-agent, skill and hook references of Claude Code.

| Fact | Claude Code | Codex | Cursor |
|---|---|---|---|
| The `reviewer` agent (`agents/reviewer.md`) is launched by its type `arnfar-workflow:reviewer` | run on 2.1.357 (`claude -p --plugin-dir <this repo> --model haiku --permission-mode dontAsk --allowedTools Agent Read Grep Glob "Bash(bash:*)"`, a scratch workspace with a brief and a small contract that had planted defects): the session launched it once, with no refusal, and it answered in the report shape (`Mode`, `Checked`, `Not checked`, `fix`, `decision`, `note`) with the planted defects. The workspace named `models: { review: haiku }` and the session ran on `haiku`, so this run does not show which of the two gave the reviewer its model; the hook's decision is held by `tools/checks/reviewer-context.sh` on sample input only | generated (`codex/agents/reviewer.toml`); **not run** | generated (`cursor/agents/reviewer.md`); **not run** |
| `${CLAUDE_PLUGIN_ROOT}` in the body of a plugin agent file is the plugin folder when the agent runs | run in the same session: the reviewer's first shell command was `bash <this repo>/tools/review-instructions.sh <this repo>/skills/review-standards/modes/handoff.md`, sent in one response with its three file reads, and the tool's output was the instructions of the mode | n/a (`install-agents.sh` writes the path into the file) | n/a (the same) |
| The `disallowedTools:` line of the reviewer | read (sub-agents reference: a denylist is applied to the tools the agent inherits) and run on 2.1.357, two sessions that asked the agent for its tools and nothing else. With `Write, Edit, NotebookEdit, Agent, Skill, Artifact` it named `Bash`, `Read`, `ToolSearch`, one MCP tool, `EnterWorktree`, `ExitWorktree`, `LSP`, `Monitor`, `SendMessage`, `TaskStop`, `WebFetch` and `WebSearch`. With the line as released (also `WebFetch, WebSearch, EnterWorktree, ExitWorktree`) it named `Bash`, `Read`, `ToolSearch` and the MCP tool. An agent's own list of its tools is what it says, not a measurement; no session tried to make the reviewer edit a file | the file tells the role not to edit; nothing else holds it (`sandbox_mode = "workspace-write"`, because a rerun of `verify:` writes test output) | **open** |
| `permissionMode`, `hooks` and `mcpServers` in the frontmatter of a plugin agent are ignored; `initialPrompt` too | read (sub-agents reference). No agent file of this plugin uses them. A rule that must hold for a sub-agent whatever its prompt says therefore needs a plugin hook, not agent frontmatter | n/a | n/a |
| A sub-agent starts with its own system prompt, the project's `CLAUDE.md` files and the launch prompt, and without the conversation of the session that launched it | read (sub-agents reference; `omitClaudeMd: true` is the field that leaves the `CLAUDE.md` files out, and no agent of this plugin sets it). This is why a brief repeats the plugin folder path and the role's `verify:` and `conventions:` lines | open | open |
| Plain text a `PreCompact` hook prints with exit 0 is added to the instructions of the context summary; exit 2 blocks the summary | read (hooks reference). `hooks/pre-compact.sh` is run on scratch workspaces by `tools/checks/reviewer-context.sh` (text in a profiled workspace, in a folder below `docs/platform/sdlc.md` and with the SDLC heading; nothing elsewhere; exit 0 for a project folder that is no absolute path). **Not run**: in a session that reaches a summary, so whether a summary keeps the lines it asks for is not shown | no such hook in `hooks/codex-hooks.json` | no such hook in `hooks/hooks-cursor.json` |
| Hook input inside a sub-agent carries `agent_id` and `agent_type`, plugin hooks run for tool calls inside sub-agents, and a hook handler can carry an `if` rule such as `Bash(git *)` so that it is started only for matching calls | read (hooks reference). Not used by this release. It is what a hook that refuses `git add`, `commit`, `push` and `tag` inside this plugin's agents would be built on (`maintenance.md`, release 0.18.0, for the owner to decide) | open | open |
| A skill that is loaded stays in the context for the rest of the session, and a context summary keeps the first 5,000 tokens of each invoked skill within 25,000 tokens for all of them | read (skills reference, from a summary of the page and not its exact text). The plan skills stay under 20,000 bytes for this reason (`tools/checks/plan-skills.sh`); a session that has invoked more skills than fit loses the oldest, and `agent-workflow` section 4b already says to invoke `review-standards` again then | open | open |

Known limits: the reviewer keeps the shell, so nothing but its rules and the host's permission mode keeps it from writing a file through a command. `tools/review-instructions.sh` reads a full copy of a mode file in a project's own `review-standards` folder when the `Review mode:` line names it; a project whose copy has no line with `these instructions: "..."` gets exit 1, and the reviewer then reports that it checked nothing.

## Release 0.19.0 (no host run)

Full record: [`maintenance.md`](maintenance.md), release 0.19.0. The review rules changed (one code review per feature, no review after a single task, a shorter `review: yes` list, one owner per check). No session ran them on any host: every row below is text, or a script run by hand on sample input (bash 3.2.57, macOS, 2026-12-24).

| Fact | Claude Code | Codex | Cursor |
|---|---|---|---|
| The code review runs once per feature, after the last task, the full `verify:` and the security scan; the dispatch loop launches, waits for and counts no review of a single task (`run-plan.md` section 3, `parallel.md` section 4 steps 2, 2b and 6) | text only (`tools/check-plugin.sh`). **Not run**: no feature, no dispatch loop and no review ran on these rules. Both recorded runs of a feature (the first real session above, and the full feature run of 2026-12-22 in `maintenance.md`) ran a review after each `review: yes` task, so they show nothing about a run without them | the same rule text; **not run** | the same rule text; **not run** |
| `review: yes` marks a risk task and launches no reviewer; the four plan skills give it only for the reasons on the `review:` line of their task template | text only. **Not run**: no plan was written with the shorter list, and no plan review (check 13) read such a plan | **not run** | **not run** |
| The brief of the final review: risk tasks first, one reviewer per group of at most 30 files in a larger role, the lines `Security review: runs for this feature` and `UX review: runs for this feature`, no checklist command for `ui-audit` and `motion-audit`, except the `ui-audit` command when the done file marks those checks `not checked` because the page was not rendered (`modes/code.md` steps 3 and 4) | run by hand: `bash tools/review-instructions.sh skills/review-standards/modes/code.md` prints the instructions of the code mode with the sentence on each of the two lines, alone and with the steps 4m, 4i and 4d. **Not run**: no orchestrator wrote such a brief and no reviewer read one, so it is not shown that a code reviewer leaves the named checks out, that the `security` or `ux` reviewer then reports them, or that a group of 30 files is a size one reviewer can hold | **not run** | **not run** |
| A reviewer launch that passes `model` and `effort: high` itself is kept by the model hook, also in the host's auto permission mode (`models.md` sections 3 and 4) | run by hand on sample input (`hooks/agent-model.sh`, `permission_mode: auto`, a launch of `arnfar-workflow:reviewer` with the `Review mode:` line of the code mode): with `model: opus` and `effort: high` the hook printed nothing and `--explain` said `keep` (`already opus`); with no model it printed the refusal that names `model: "opus"` and `effort: "high"`; with `model: opus` and no effort it printed nothing, so the effort is passed only when the launch names it. **Not run**: a reviewer launch in a session in auto mode, so that the host's classifier lets the first launch through is not shown | the model hook is not wired there | the model hook is not wired there |
| The end `verify:` leaves out a role that exactly one writer had to itself, whose last report shows the full `verify:` passed and where no file changed since (`parallel.md` section 4 step 6) | text only; **not run** | **not run** | **not run** |
| One line per ended review under `## Reviews` in `plan-notes.md`, read when a feature is picked up (`run-plan.md` section 3, `context.md` section 4) | text only. **Not run**: no session wrote such a line or picked a feature up from one. Picking a feature up was not run in 0.18.0 either (`maintenance.md`, release 0.18.0, "Not run, and so not shown to work") | **not run** | **not run** |
| `tools/db-security-scan.sh` runs once per backend repo on the orchestrator's side, for the brief of the final review | text only; the script did not change (its runs: Release 0.16.0 above). **Not run** in a feature | **not run** | **not run** |
| Arnfar platform mode: the session-start notice says that the sign-off review is the independent Opus review on a candidate id | run by hand: `hooks/session-start.sh --part 1` in a scratch folder with `docs/platform/sdlc.md` printed the notice with those words. **Not run**: a session in platform mode; nothing in the platform workspace was opened | the same hook file; **not run** | the same hook file; **not run** |

Known limits: with no review after a single task, a defect in an early task is found only at the end of the feature, after later tasks were built on it; how often that happens, and what one final review finds against the task reviews it replaces, was not measured. A review of one task that the user asks for writes no line under `## Reviews` (`run-plan.md` section 3), so after a pick-up in a new session the final review covers that task's files again.
