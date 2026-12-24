# Tool names on Cursor

Status: open. The superpowers porting guide lists Cursor as having a Claude Code compatible tool surface; this plugin has not been run on Cursor yet, so confirm each row in the host spike (`docs/hosts.md`).

| Action in these skills | Cursor |
|---|---|
| invoke a skill or plan command | the skill's own name or `/<name>`; confirm in the spike |
| dispatch a sub-agent for a plan task | Cursor's sub-agent tool with the agent `arnfar-<agent>` (`arnfar-backend` and so on). The agent files exist only after `bash <plugin-root>/tools/install-agents.sh cursor --apply` (copies to `~/.cursor/agents/`); without them set the plan to `Execution: inline` |
| run ready tasks in parallel (`references/parallel.md`) | several sub-agent calls in one step when the host allows it; otherwise one by one in the same order |
| choose the model of a sub-agent (`references/models.md`) | open: the generated agent files say `model: inherit`; pick a model per call only when the sub-agent tool allows it |
| fresh read-only reviewer | the agent `arnfar-reviewer` where the agent files are installed (the prompt is then the `Review mode:` line, the `Add:` line and the brief); otherwise Cursor's generic sub-agent (`generalPurpose`) with the mode's instructions pasted. Pass the review model and high effort where the sub-agent tool takes them (`references/models.md` section 3) |
| wide lookup before planning (`references/context.md` section 2) | Cursor's generic sub-agent (`generalPurpose`), asked for `file:line` and one line each |
| read a file, search, run a command | the host's file and shell tools |
| write or change a handoff file (`agent-workflow` section 4, **Handoff files**) | the host's file-write or edit tool, one file per call; never the shell tool with a here-document or an inline script |
