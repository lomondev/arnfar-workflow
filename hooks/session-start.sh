#!/usr/bin/env bash
# Inject the workflow rule at session start. One JSON shape per host (a host that reads
# two shapes would inject twice): Cursor wants additional_context; Claude Code and Codex
# want hookSpecificOutput.additionalContext.
root="$(cd "${0%/*}/.." && pwd -P)"
f="$root/skills/agent-workflow/SKILL.md"
[ -f "$f" ] || exit 0
# The workflow runs only in a workspace profiled by /project-profile (an AGENTS.md with repos:).
# Elsewhere the full rule (about 2.4K tokens) would never be used, so inject one line instead.
ws="${CLAUDE_PROJECT_DIR:-$PWD}"
# Arnfar ERP platform: the workspace root (or a parent of a repo checkout) has docs/platform/sdlc.md,
# or a standalone repo's AGENTS.md carries the generated SDLC section. The platform's lifecycle wins there.
arnfar=""; d="$ws"
while [ -n "$d" ] && [ "$d" != "/" ]; do
  [ -f "$d/docs/platform/sdlc.md" ] && { arnfar="$d"; break; }
  d="${d%/*}"
done
[ -z "$arnfar" ] && grep -qs '^## Agent workflow (SDLC)' "$ws/AGENTS.md" && arnfar="standalone repo"
if [ -n "$arnfar" ]; then
  ctx="Plugin root: $root. Arnfar platform mode (workspace: $arnfar). The platform SDLC (docs/platform/sdlc.md and the repo's own CLAUDE.md/AGENTS.md) wins over this plugin's flow. Before planning, delegating or reviewing, load the skill arnfar-workflow:arnfar-platform: it maps the lanes onto plan-* and review-standards, puts handoffs in <workspace>/plans/<date>-<feature>/, makes every review an independent Opus review on a candidate id, and lists which stack skills apply (Bun + Elysia backend, Next.js frontend and Expo skills)."
elif grep -qs '^repos:' "$ws/AGENTS.md" "$ws/CLAUDE.md"; then
  body="$(awk 'BEGIN{n=0} /^---$/ && n<2 {n++; next} n>=2' "$f")"
  # Section 0 defines the placeholder, so only the text after it gets the real path.
  head="${body%%$'\n'## 1.*}"; rest="${body#"$head"}"
  ctx="Plugin root: $root"$'\n\n'"$head${rest//<plugin-root>/$root}"
else
  ctx="Plugin root: $root. arnfar-workflow is installed but this folder has no AGENTS.md with repos:, so the workflow rule was not loaded. For feature work here run /arnfar-workflow:project-profile first (then /arnfar-workflow:project-scaffold for an empty repo); the full rule is the skill arnfar-workflow:agent-workflow."
fi
# The repos: branch carries the task-list rule in the skill text (section 4); the short branches get it here.
case "$ctx" in *"**Task list.**"*) ;; *) ctx="$ctx Task list: when you keep a task list for the user (the host's plan or todo tool), write every line as 'Task <n>: <what>', numbered from 1 in work order, even where the tool's own text asks for no numbering; a number never changes once shown, and you refer to steps by number." ;; esac
# JSON string escape with bash substitutions (no python or node needed)
ctx="${ctx//\\/\\\\}"; ctx="${ctx//\"/\\\"}"; ctx="${ctx//$'\n'/\\n}"; ctx="${ctx//$'\r'/\\r}"; ctx="${ctx//$'\t'/\\t}"
if [ -n "${CURSOR_VERSION:-}" ]; then
  printf '{"additional_context":"%s"}\n' "$ctx"
else
  printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$ctx"
fi
