# Tool names on Claude Code

| Action in these skills | Claude Code |
|---|---|
| invoke a skill or plan command | `Skill` tool, or the slash command `/arnfar-workflow:<name>` (`/<name>` when unambiguous) |
| dispatch a sub-agent for a plan task | `Agent` tool with `subagent_type` `arnfar-workflow:<agent>` (`designer`, `contract`, `database`, `backend`, `frontend`, `mobile`) |
| run ready tasks in parallel (`references/parallel.md`) | several `Agent` calls in one message; each reports back on its own |
| run ready tasks as separate sessions (skill `parallel-sessions`) | desktop app: `start_session`; terminal: background `claude -p --agent arnfar-workflow:<agent>` |
| fresh read-only reviewer (`review-standards`) | `Agent` tool, `subagent_type` `general-purpose` |
| choose the model of a sub-agent (`references/models.md`) | the `model` argument of the `Agent` call (`sonnet`, `opus`, `fable`, `haiku`), plus `effort` where that file says so; it overrides the agent's own default |
| read a file, search, run a command | `Read`, `Grep`/`Glob`, `Bash` |
| ask the user a question | `AskUserQuestion` |

Status: run (this plugin loads and validates here).
