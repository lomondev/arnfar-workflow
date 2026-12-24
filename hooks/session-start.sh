#!/usr/bin/env bash
# Inject the workflow rule at session start. One JSON shape per host (a host that reads
# two shapes would inject twice): Cursor wants additional_context; Claude Code and Codex
# want hookSpecificOutput.additionalContext.
# bash 5.2 and later replace an "&" in the new text of ${var//old/new} with the matched text, so a
# plugin folder with "&" in its path came out as "<plugin-root>" again. Older bash has no such option.
shopt -u patsub_replacement 2>/dev/null
# --part 1 | 2 (Claude Code, hooks.json): Claude Code keeps at most 10,000 characters of one hook's text and
# replaces a longer one by a 2,000 character preview and a file path it does not tell the model to read
# (measured on 2.1.355, docs/hosts.md). The rule has been longer than that since 0.8.0, and a session then got
# sections 0 and 1 only. Each hook's text is measured on its own, so the rule goes out as two hooks: part 1 the
# sections that fit in $limit together with the header of part 1, part 2 the rest. Without --part the whole rule
# is printed (Cursor, Codex).
part=""; [ "${1:-}" = "--part" ] && part="${2:-}"
limit=10000
root="$(cd "${0%/*}/.." && pwd -P)"
f="$root/skills/agent-workflow/SKILL.md"
[ -f "$f" ] || exit 0
# The workflow runs only in a workspace profiled by /project-profile (an AGENTS.md with repos:).
# Elsewhere the full rule (about 14,000 characters) would never be used, so inject one line instead.
ws="${CLAUDE_PROJECT_DIR:-$PWD}"
# Arnfar ERP platform: the workspace root (or a parent of a repo checkout) has docs/platform/sdlc.md,
# or a standalone repo's AGENTS.md carries the generated SDLC section. The platform's lifecycle wins there.
arnfar=""; d="$ws"
while [ -n "$d" ] && [ "$d" != "/" ]; do
  [ -f "$d/docs/platform/sdlc.md" ] && { arnfar="$d"; break; }
  # A path with no "/" left (a relative CLAUDE_PROJECT_DIR, a Windows drive such as "C:") stays as it is
  # under ${d%/*}: without this stop the loop never ended and every session start waited for the hook timeout.
  up="${d%/*}"; [ "$up" = "$d" ] && break
  d="$up"
done
[ -z "$arnfar" ] && grep -qs '^## Agent workflow (SDLC)' "$ws/AGENTS.md" && arnfar="standalone repo"
short=1
if [ -n "$arnfar" ]; then
  ctx="Plugin root: $root. Arnfar platform mode (workspace: $arnfar). The platform SDLC (docs/platform/sdlc.md and the repo's own CLAUDE.md/AGENTS.md) wins over this plugin's flow. Before planning, delegating or reviewing, load the skill arnfar-workflow:arnfar-platform: it maps the lanes onto plan-* and review-standards, puts handoffs in <workspace>/plans/<date>-<feature>/, makes the sign-off review an independent Opus review on a candidate id, and lists which stack skills apply (Bun + Elysia backend, Next.js frontend and Expo skills)."
elif grep -qs '^repos:' "$ws/AGENTS.md" "$ws/CLAUDE.md"; then
  body="$(awk 'BEGIN{n=0} /^---$/ && n<2 {n++; next} n>=2' "$f")"
  # Section 0 defines the placeholder, so only the text after it gets the real path.
  head="${body%%$'\n'## 1.*}"; rest="${body#"$head"}"
  text="$head${rest//<plugin-root>/$root}"; short=""
  # Section 7 (team mode) says of itself that it applies only with a team: block, so without one it is not sent.
  grep -qs '^team:' "$ws/AGENTS.md" "$ws/CLAUDE.md" || text="$(printf '%s\n' "$text" | awk '/^## /{skip = ($0 ~ /^## 7\. /)} !skip')"
  if [ -z "$part" ]; then
    ctx="Plugin root: $root"$'\n\n'"$text"
  else
    names() { printf '%s\n' "$1" | sed -n 's/^## \([0-9][0-9a-z]*\)\..*/\1/p' | tr '\n' ' ' | sed 's/ $//'; }
    # Room for the sections of part 1: $limit less the header of part 1. The header holds the plugin folder path
    # and names every section once, whichever part a section lands in, so its length is known before the split
    # (this form is one character longer than the real one). A fixed 9,000 left part 1 short under a long path:
    # section 3 then moved to part 2, which went over the limit from a path of 173 characters on.
    hdr="Plugin root: $root"$'\n\n'"arnfar-workflow rule, part 1 of 2: sections $(names "$text"). Sections  are in a second session-start note; the two notes together are the rule, in whatever order they arrive."$'\n\n'
    max=$((limit - ${#hdr}))
    # Whole sections only: a section goes to part 1 while the total stays within $max, every later one to part 2.
    # length() counts bytes in some awks, and so does ${#hdr} in a C locale. For a plain ASCII path that is the
    # same number. A path with letters of several bytes is counted too long: part 1 stays within the limit, but
    # section 3 moves to part 2 sooner, and part 2 then goes over the limit. With the rule text of 0.16.0 that
    # happens from a path of 278 characters (or bytes, as above) on: sections 0 to 3 no longer fit in one part.
    cut() { printf '%s\n' "$text" | awk -v max="$max" -v want="$1" '
      function flush() { if (sec == "") return; if (!late && used > 0 && used + length(sec) > max) late = 1
        if (late) b = b sec; else { a = a sec; used += length(sec) }; sec = "" }
      /^## / { flush() } { sec = sec $0 "\n" } END { flush(); printf "%s", (want == 1 ? a : b) }'; }
    one="$(cut 1)"; two="$(cut 2)"
    case "$part" in
      1) if [ -n "$two" ]; then
           ctx="Plugin root: $root"$'\n\n'"arnfar-workflow rule, part 1 of 2: sections $(names "$one"). Sections $(names "$two") are in a second session-start note; the two notes together are the rule, in whatever order they arrive."$'\n\n'"$one"
         else ctx="Plugin root: $root"$'\n\n'"$one"; fi ;;
      2) [ -n "$two" ] || exit 0
         ctx="arnfar-workflow rule, part 2 of 2: sections $(names "$two"). Sections $(names "$one") and the meaning of <plugin-root> are in the other session-start note. Plugin root: $root"$'\n\n'"$two" ;;
      *) exit 0 ;;
    esac
  fi
else
  ctx="Plugin root: $root. arnfar-workflow is installed but this folder has no AGENTS.md with repos:, so the workflow rule was not loaded. For feature work here run /arnfar-workflow:project-profile first (then /arnfar-workflow:project-scaffold for an empty repo); the full rule is the skill arnfar-workflow:agent-workflow. project-profile detects no desktop repo: for work on a desktop app (a folder with src-tauri/tauri.conf.json, or electron in package.json) run /arnfar-workflow:plan-desktop instead, which finds the app and writes AGENTS.md only after the user's yes."
fi
# The short notices are one hook's text: part 2 has nothing to add to them.
[ -z "$short" ] || [ -z "$part" ] || [ "$part" = 1 ] || exit 0
# The repos: branch carries the task-list rule in the skill text (section 4); the short branches get it here.
[ -z "$short" ] || case "$ctx" in *"**Task list.**"*) ;; *) ctx="$ctx Task list: when you keep a task list for the user (the host's plan or todo tool), write every line as 'Task <n>: <what>', numbered from 1 in work order, even where the tool's own text asks for no numbering; a number never changes once shown, and you refer to steps by number." ;; esac
# JSON string escape with bash substitutions (no python or node needed)
ctx="${ctx//\\/\\\\}"; ctx="${ctx//\"/\\\"}"; ctx="${ctx//$'\n'/\\n}"; ctx="${ctx//$'\r'/\\r}"; ctx="${ctx//$'\t'/\\t}"
if [ -n "${CURSOR_VERSION:-}" ]; then
  printf '{"additional_context":"%s"}\n' "$ctx"
else
  printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$ctx"
fi
