# Tool names on Claude Code

| Action in these skills | Claude Code |
|---|---|
| invoke a skill or plan command | `Skill` tool, or the slash command `/arnfar-workflow:<name>` (`/<name>` when unambiguous) |
| dispatch a sub-agent for a plan task | `Agent` tool with `subagent_type` `arnfar-workflow:<agent>` (`designer`, `contract`, `database`, `backend`, `frontend`, `mobile`, `desktop`) |
| run ready tasks in parallel (`references/parallel.md`) | several `Agent` calls in one message; each reports back on its own |
| run ready tasks as separate sessions (skill `parallel-sessions`) | desktop app: `start_session`; terminal: background `claude -p --agent arnfar-workflow:<agent>` |
| fresh read-only reviewer (`review-standards`) | `Agent` tool with `subagent_type` `arnfar-workflow:reviewer`: its file takes the editing tools away, and it reads the instructions of its mode itself, so the prompt is the `Review mode:` line, the `Add:` line where the mode has one, and the brief. Pass `model` (what `models.review` in `AGENTS.md` names, else `opus`; nothing for `inherit`) and `effort: high` in the same call (`references/models.md` section 3) |
| wide lookup before planning (`references/context.md` section 2) | `Agent` tool with `subagent_type` `Explore`, `model` `haiku` or `sonnet`; ask for `file:line` and one line each |
| resume an agent for a fix round or after a failed launch | `SendMessage` to the agent id its launch result gave; it keeps what it has read |
| choose the model of a sub-agent (`references/models.md`) | the `model` argument of the `Agent` call (`sonnet`, `opus`, `fable`, `haiku`), plus `effort` where that file says so; it overrides the agent's own default |
| read a file, search, run a command | `Read`, `Grep`/`Glob`, `Bash` |
| write or change a handoff file (`agent-workflow` section 4, **Handoff files**) | `Write` for a new file, `Edit` for a change, one file per call; never `Bash` with a here-document or an inline script |
| ask the user a question | `AskUserQuestion` |

Status: run (this plugin loads and validates here).
