# Tool names on Codex

Status: read from the superpowers Codex notes and `~/.codex/agents/*.toml`; not run with this plugin. If your tool list disagrees with this table, trust the tool list.

| Action in these skills | Codex |
|---|---|
| invoke a skill or plan command | open: confirm the invocation name in the host spike (`docs/hosts.md`); until then read the skill's `SKILL.md` by path |
| dispatch a sub-agent for a plan task | `spawn_agent` with `agent_type` `arnfar-<agent>` (`arnfar-database`, `arnfar-backend`, `arnfar-frontend`, `arnfar-designer`, `arnfar-contract`, `arnfar-mobile`, `arnfar-desktop`); Codex 0.145+ and `[features] multi_agent = true` in `~/.codex/config.toml`. The role files exist only after `bash <plugin-root>/tools/install-agents.sh codex --apply`; without them set the plan to `Execution: inline` |
| fresh read-only reviewer | `spawn_agent {fork_turns: "none"}` so the child does not inherit this transcript: with `agent_type` `arnfar-reviewer` where the role files are installed (the prompt is then the `Review mode:` line, the `Add:` line and the brief), otherwise a generic child with the mode's instructions pasted. Pass the review model and high effort where `spawn_agent` takes them (`references/models.md` section 3) |
| wide lookup before planning (`references/context.md` section 2) | a generic read-only child (`spawn_agent {fork_turns: "none"}`) asked for `file:line` and one line each |
| run ready tasks in parallel (`references/parallel.md`) | one `spawn_agent` per ready task in the same step, then `wait_agent` on each; act on each report as it arrives |
| choose the model of a sub-agent (`references/models.md`) | open: when `spawn_agent` takes a model, map `sonnet` to the standard coding model, `opus` to the strongest general model, `fable` to the strongest reasoning model; otherwise pass none |
| wait for a child | `wait_agent` with a long timeout (5-10 minutes); do not poll |
| read a file, search, run a command | the host's file and shell tools |
| write or change a handoff file (`agent-workflow` section 4, **Handoff files**) | the host's file-write or edit tool, one file per call; never the shell tool with a here-document or an inline script |

Role files for this plugin are generated into `codex/agents/` by `tools/build-hosts.sh` and copied by `tools/install-agents.sh codex`; the plugin never writes into `~/.codex` itself. All eight roles use `sandbox_mode = "workspace-write"`: seven write files, and `arnfar-reviewer` writes none but runs `verify:` again as evidence, which writes test output and caches. Its file tells it not to edit; on Codex nothing but that text holds it to that (on Claude Code the agent file takes the editing tools away).
