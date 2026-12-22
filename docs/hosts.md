# Host facts

Status of each fact. `read` = taken from another plugin's installed files or from code on this machine, not run. `run` = executed by us. `open` = not known.
Updated by Phase 1 step 1 (spike). Smoke-test results are added at the bottom in step 6.

## Plugin layout

| Host | Manifest | Marketplace | Declares | Status |
|---|---|---|---|---|
| Claude Code | `.claude-plugin/plugin.json` | `.claude-plugin/marketplace.json` | skills, commands, agents, hooks | run (`claude plugin validate`) |
| Codex | `.codex-plugin/plugin.json` | `.agents/plugins/marketplace.json` | `skills`, `hooks`, `interface` | read (superpowers, ponytail) |
| Cursor | `.cursor-plugin/plugin.json` | open | `skills`, `hooks` | read (superpowers) |

Commands and agents are not declared by the Codex or Cursor manifests we read, so commands ship as skills.

## Hooks

| Host | Config file shape | Plugin-root variable | Output the hook must print | Status |
|---|---|---|---|---|
| Claude Code | `{"hooks":{"SessionStart":[{"matcher":"startup\|clear\|compact","hooks":[{"type":"command","command":...}]}]}}` | `CLAUDE_PLUGIN_ROOT` | plain stdout, or `{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":...}}` | run (plain stdout) |
| Codex | same file as Claude (`claude-codex-hooks.json` in ponytail) | `CLAUDE_PLUGIN_ROOT` in the hook command; `PLUGIN_DATA` marks Codex | `{"hookSpecificOutput":{...,"additionalContext":...}}` | read |
| Cursor | `{"version":1,"hooks":{"sessionStart":[{"command":"./hooks/..."}]}}` (relative path) | `CURSOR_PLUGIN_ROOT`; `CURSOR_VERSION` marks Cursor and is also set when Cursor runs a Claude-format hook | `{"additional_context":...}` only | read |

A second Claude Code hook, `PreToolUse` on `Agent|Task` (`hooks/agent-model.sh` runs `agent-model.mjs` on node or bun), sets the model of each sub-agent launch (`agent-workflow/references/models.md` §4). Run on 2026-12-18 with `claude -p --plugin-dir`, Claude Code 2.1.348: in `default` mode `updatedInput` (the whole input, no `permissionDecision`) rewrote the launch and the designer agent ran on opus; in `auto` mode a changed input is refused by the classifier, so there the hook answers `permissionDecision: deny` with the arguments to pass, and the second launch ran on opus. Codex and Cursor: not wired, not run.

Emitting both `additional_context` and `hookSpecificOutput` injects twice on hosts that read both, so `session-start.sh` detects the host and prints one shape. Detection: Cursor (`CURSOR_VERSION`) gets `additional_context`; everything else (Codex, Claude Code) gets `hookSpecificOutput`, so the script does not need to tell those two apart. The script injects the full rule only when `${CLAUDE_PROJECT_DIR:-$PWD}/AGENTS.md` (or `CLAUDE.md`) has a `repos:` line; elsewhere it prints a one-line notice (Claude Code sets `CLAUDE_PROJECT_DIR`; Cursor and Codex are assumed to start hooks in the workspace, unverified). On Claude Code the rule goes out as two hooks, `--part 1` and `--part 2`, because of the 10,000 character limit in the audit of 2026-12-22 below; Cursor and Codex get the whole rule from one call.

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
| Figma node as `feature reference` read by `designer` through the Figma tools | **not run** |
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
| Claude Code keeps at most 10,000 characters of one hook's text (`additionalContext`, plain stdout, `systemMessage`); a longer text is saved to a file and the model gets the first 2,000 characters and the path, with nothing that tells it to read the file. Each hook's text is measured on its own | read (hooks reference) and run on 2.1.355 with scratch hooks: 9,990 characters arrived in full, 10,010 as a preview, two hooks of 8,000 each both in full. The injected rule has been longer than 10,000 since 0.8.0 (10,442; 14,015 in 0.15.0): a session in a profiled workspace got sections 0 and 1 and a cut-off, so the sub-agent rules, review gates, skill lookup and the task-list rule were not in its context. Fixed in 0.15.1: `hooks.json` runs `session-start.sh --part 1` and `--part 2` (8,204 and 6,536 characters). Run: both arrived in full and the session listed sections 0 to 7. The two notes can arrive in either order, so each one names the other |
| The same limit on Codex and Cursor | **open**: not run. They get the whole rule from one call; if a host cuts it, give that host's hook file the two `--part` calls |
| Per-launch `effort` argument on the Agent tool | read: needs Claude Code 2.1.292 or later. On an older version the hook's `effort` is an unknown argument: **not run** |
