---
name: team-status
description: Read-only status of a feature per role, who must sign and what blocks whom. Use when someone asks "can I start yet", "what is waiting on me" or "team status", or wants the state of a feature in a project whose AGENTS.md has a team block.
---

# Team status

Read only. Changes no file.

1. Run `bash <plugin-root>/tools/handoff-status.sh <workspace> [feature]` (the workspace is the folder of `AGENTS.md`). Each line is `feature|file|status|signed-by|owner|unsigned`; a status `approved!MISMATCH` means the file says approved but the roles in `unsigned` have not signed: report it as draft and say who must sign.
2. For each feature build a table `role | file | status | signed | waiting on`, using `<plugin-root>/skills/agent-workflow/references/team.md`: a role waits on `02-contract.md` (and `01-design.md` for UI) being `approved`; a file is `approved` only when every role listing it in `approves:` has signed; open change requests that list a role block that role's new tasks.
3. End with one line per role owner: `<owner>: <what you can start now | what you are waiting on>`.
4. Show the tables in chat. Only when the user asks for a page to share, publish it as an Artifact: call the Artifact tool's quickstart first, build one self-contained HTML page from the same tables, and say that it is a snapshot that must be published again after a status changes. The repo files stay the source of truth.
