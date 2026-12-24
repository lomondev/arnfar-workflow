#!/usr/bin/env bash
# PreCompact hook (Claude Code): says what a context summary must keep while a feature of this workflow is planned
# or run. The board of a run (which task is done, running, blocked or ready) and the agent id of each launch
# live only in the chat (skills/agent-workflow/references/parallel.md section 4), and a fix round resumes an agent
# by that id: a summary that drops them leaves the session to build the board again from the files.
# Claude Code adds the plain text a PreCompact hook prints, with exit 0, to the instructions of the summary
# (hooks reference; docs/hosts.md has the status of this fact). The text is fixed: it holds the plugin folder path
# and nothing read from the project. The hook reads no input, writes no file and never blocks a summary.
# It prints nothing outside a workspace of this workflow (an AGENTS.md or CLAUDE.md with repos:, or the Arnfar
# platform), so other sessions get no extra text. Runs on bash 3.2.
root="$(cd "${0%/*}/.." && pwd -P)"
ws="${CLAUDE_PROJECT_DIR:-$PWD}"
on=""
grep -qs '^repos:' "$ws/AGENTS.md" "$ws/CLAUDE.md" && on=1
grep -qs '^## Agent workflow (SDLC)' "$ws/AGENTS.md" && on=1
# The Arnfar ERP workspace: this folder or a parent has docs/platform/sdlc.md. The walk stops when the path no
# longer changes (a relative path, a Windows drive), as in hooks/session-start.sh.
d="$ws"
while [ -z "$on" ] && [ -n "$d" ] && [ "$d" != "/" ]; do
  [ -f "$d/docs/platform/sdlc.md" ] && on=1
  up="${d%/*}"; [ "$up" = "$d" ] && break
  d="$up"
done
[ -n "$on" ] || exit 0
cat <<EOF
arnfar-workflow: when this conversation plans or runs a feature of the workflow, keep the following in the summary, in the words and ids the conversation uses.
1. The feature name and its handoff folder, and which plan files the user has approved (no file records a plan's approval).
2. The board of the run: every task id as done, running, blocked or ready, with the reason for each blocked one.
3. For every sub-agent launched: its agent id, its task id and its model. A fix round resumes the agent by that id.
4. Every review that is still out (its mode, its role and its agent id), and the review findings that are not fixed yet, each with its file:line and the task it belongs to. A review that has ended is in plan-notes.md under "## Reviews".
5. Open questions, assumed: items and decisions of the user that no file holds yet, in the user's own words.
6. Commands and servers that are still running, and which task started each.
Leave out the text of skills, plans, handoff files, diffs and tool output: they are read again from disk.
After the summary, before the next launch, read $root/skills/agent-workflow/references/context.md section 4 if any of the above is missing.
EOF
