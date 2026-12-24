# shellcheck shell=bash
# reviewer-context: the reviewer agent and what launches it, the context reference, and the PreCompact hook (0.18.0).
# Runs from the repo root on bash 3.2. Calls bad "<message>" on failure.
#   1 agents-src/reviewer.md: a denylist that takes the editing and web tools away and keeps the browser tools, the command
#     that reads the mode's instructions, and no git
#   2 tools/review-instructions.sh: the four modes, the steps that add to the code mode, a full copy of the skill
#     in another folder, CRLF line ends, the refusals and their exit codes
#   3 every mode with a reviewer names the agent, the tool and the pasted form for a generic sub-agent; the three
#     tool-mapping files name the reviewer; the review skill says who carries the speed rules
#   4 the model hook knows the reviewer agent as a review, with or without the Review mode line (needs node or bun)
#   5 references/context.md: its four sections, the commands it names, and the three files that point to it
#   6 hooks/pre-compact.sh: text only in a workspace of this workflow, within the size a host keeps, an end for a
#     project folder that is no absolute POSIX path; hooks.json runs it, the Codex and Cursor hook files do not
rvc_a=agents-src/reviewer.md; rvc_t=tools/review-instructions.sh; rvc_m=skills/review-standards/modes
rvc_tmp="$(mktemp -d)"

# 1 the agent file
if [ -f "$rvc_a" ]; then
  grep -qx 'disallowedTools: Write, Edit, NotebookEdit, Agent, Skill, Artifact, WebFetch, WebSearch, EnterWorktree, ExitWorktree' "$rvc_a" \
    || bad "$rvc_a: disallowedTools: must take away Write, Edit, NotebookEdit, Agent, Skill, Artifact, WebFetch, WebSearch, EnterWorktree and ExitWorktree (a reviewer that can edit is not read-only, and it reads text it must not act on)"
  grep -q '^tools:' "$rvc_a" && bad "$rvc_a: a tools: allowlist removes the host's browser tools, which the ux mode and a probe of browser behaviour need"
  grep -qx 'model: inherit' "$rvc_a" || bad "$rvc_a: model: must be inherit (the model hook sets the review model at launch)"
  # shellcheck disable=SC2016
  grep -qF 'run `bash {{PLUGIN_ROOT}}/tools/review-instructions.sh <the path of the Review mode line>' "$rvc_a" \
    || bad "$rvc_a: the Start section no longer runs tools/review-instructions.sh with the path of the Review mode line"
  grep -qF 'no git command' "$rvc_a" || bad "$rvc_a: rule 1 no longer says that the reviewer runs no git command (review-standards speed rule 1)"
  grep -qF 'Do not open the mode file itself' "$rvc_a" || bad "$rvc_a: the reviewer must not open the mode file (its other steps are the orchestrator's)"
  for rvc_w in '`Mode:`, `Checked:`, `Not checked:`' '`fix`, `decision` and `note`'; do
    grep -qF -- "$rvc_w" "$rvc_a" || bad "$rvc_a: the Report section lost $rvc_w (the report shape of skills/review-standards/SKILL.md)"
  done
else
  bad "$rvc_a is missing: the review modes launch the reviewer agent"
fi

# 2 the tool
if [ -f "$rvc_t" ]; then
  for rvc_n in handoff code security ux; do
    rvc_want="$(sed -n 's/.*these instructions: "\(.*\)"$/\1/p' "$rvc_m/$rvc_n.md" | head -1)"
    rvc_got="$(bash "$rvc_t" "$PWD/$rvc_m/$rvc_n.md" 2>/dev/null | sed -n 2p)"
    [ -n "$rvc_want" ] || { bad "$rvc_m/$rvc_n.md quotes no reviewer instructions on one line (these instructions: \"...\")"; continue; }
    [ "${#rvc_got}" -gt 500 ] || bad "review-instructions.sh: mode $rvc_n printed no instructions"
    case "$rvc_got" in *'<plugin-root>'*) bad "review-instructions.sh: mode $rvc_n still prints <plugin-root> where the reviewer needs the real folder";; esac
    # the same text as the mode file, but for the placeholder
    [ "$(printf '%s' "$rvc_want" | sed 's|<plugin-root>|X|g')" = "$(printf '%s' "$rvc_got" | sed "s|$PWD|X|g")" ] \
      || bad "review-instructions.sh: mode $rvc_n does not print the text its mode file quotes"
    [ "$(bash "$rvc_t" "$rvc_n" 2>/dev/null)" = "$(bash "$rvc_t" "$PWD/$rvc_m/$rvc_n.md" 2>/dev/null)" ] \
      || bad "review-instructions.sh: the bare mode name $rvc_n and the path of this plugin's mode file print different text"
  done
  [ "$(bash "$rvc_t" code 4m 4i 4d 2>/dev/null | grep -c '^Added by step 4[mid]: ')" = 3 ] \
    || bad "review-instructions.sh: code 4m 4i 4d must print the added part of each of the three steps"
  bash "$rvc_t" code 4d 2>/dev/null | grep -qF 'Added by step 4d: `desktop-app` replaces the backend-only checks' \
    || bad "review-instructions.sh: step 4d must print the text after \"add to the reviewer's instructions: \""
  # a full copy of the skill in a project folder (nearest copy wins), saved with CRLF line ends
  mkdir -p "$rvc_tmp/proj/.claude/skills/review-standards/modes"
  printf '1. Launch a reviewer with these instructions: "Check only <plugin-root>/x and say PROJECT-COPY."\r\n4z. For a z diff add to the reviewer'"'"'s instructions: also z.\r\n' > "$rvc_tmp/proj/.claude/skills/review-standards/modes/code.md"
  rvc_got="$(bash "$rvc_t" "$rvc_tmp/proj/.claude/skills/review-standards/modes/code.md" 4z 2>/dev/null)"
  case "$rvc_got" in *"Check only $PWD/x and say PROJECT-COPY."*"Added by step 4z: also z."*) ;; *) bad "review-instructions.sh: a project's copy of the mode file (CRLF line ends) was not read: $rvc_got";; esac
  rvc_x() { bash "$rvc_t" "$@" >/dev/null 2>&1; echo $?; }
  [ "$(rvc_x)" = 2 ] || bad "review-instructions.sh: no argument must be a usage error (exit 2)"
  [ "$(rvc_x plan)" = 2 ] || bad "review-instructions.sh: plan has no reviewer, exit 2"
  [ "$(rvc_x /etc/passwd)" = 2 ] || bad "review-instructions.sh: a path that is no mode file must be refused (exit 2)"
  printf 'x these instructions: "secret"\n' > "$rvc_tmp/code.md"
  [ "$(rvc_x "$rvc_tmp/code.md")" = 2 ] || bad "review-instructions.sh: a file named code.md outside review-standards/modes/ must be refused (exit 2)"
  [ "$(rvc_x code '4m;ls')" = 2 ] || bad "review-instructions.sh: a step id with other characters must be refused (exit 2)"
  [ "$(rvc_x code 5)" = 1 ] || bad "review-instructions.sh: a step that does not add to the instructions must exit 1 (code step 5 is the orchestrator's)"
  [ "$(rvc_x handoff 2m)" = 1 ] || bad "review-instructions.sh: handoff step 2m is passed by the orchestrator, not read by the reviewer (exit 1)"
  : > "$rvc_tmp/proj/.claude/skills/review-standards/modes/ux.md"
  [ "$(rvc_x "$rvc_tmp/proj/.claude/skills/review-standards/modes/ux.md")" = 1 ] || bad "review-instructions.sh: a mode file that quotes no instructions must exit 1"
else
  bad "$rvc_t is missing: the reviewer agent runs it in its first response"
fi

# 3 the files that launch the reviewer
for rvc_n in handoff code security ux; do
  rvc_l="$(grep -F 'Launch one fresh read-only reviewer sub-agent' "$rvc_m/$rvc_n.md")"
  for rvc_w in 'the `reviewer` agent of this plugin, or the generic one on a host that has no such agent' '<plugin-root>/tools/review-instructions.sh' 'you do not write the instructions into it' 'A generic sub-agent reads no such file: paste the instructions'; do
    case "$rvc_l" in *"$rvc_w"*) ;; *) bad "$rvc_m/$rvc_n.md: the launch step does not say '$rvc_w'";; esac
  done
done
# shellcheck disable=SC2016
grep -F 'Launch one fresh read-only reviewer sub-agent' "$rvc_m/code.md" | grep -qF 'a line `Add: <ids>` with those of the steps 4m, 4i and 4d that apply' \
  || bad "$rvc_m/code.md: the launch step does not name the Add: line for steps 4m, 4i and 4d"
for rvc_n in 4m 4i 4d; do
  grep -E "^$rvc_n\. " "$rvc_m/code.md" | grep -qF "add to the reviewer's instructions: " || bad "$rvc_m/code.md: step $rvc_n lost the words \"add to the reviewer's instructions: \" (tools/review-instructions.sh reads what follows them)"
done
grep -qF 'carries rules 2, 3, 4 and 7 in its own file' skills/review-standards/SKILL.md || bad "skills/review-standards/SKILL.md: the speed rules no longer say that the reviewer agent carries rules 2, 3, 4 and 7"
grep -qF '`subagent_type` `arnfar-workflow:reviewer`' skills/agent-workflow/references/claude-code-tools.md || bad "claude-code-tools.md: the reviewer row must name arnfar-workflow:reviewer"
grep -qF '`general-purpose`' skills/agent-workflow/references/claude-code-tools.md && bad "claude-code-tools.md: still sends a review to the generic agent"
for rvc_n in codex cursor; do
  grep -F 'fresh read-only reviewer' "skills/agent-workflow/references/$rvc_n-tools.md" | grep -F 'arnfar-reviewer' | grep -qF "mode's instructions pasted" \
    || bad "$rvc_n-tools.md: the reviewer row must name arnfar-reviewer and the pasted form for a host without the agent files"
done
[ -f codex/agents/reviewer.toml ] && [ -f cursor/agents/reviewer.md ] && [ -f agents/reviewer.md ] || bad "the reviewer agent is not generated for every host (bash tools/build-hosts.sh)"

# 4 the model hook
if command -v node >/dev/null 2>&1 || command -v bun >/dev/null 2>&1; then
  printf 'repos:\n  backend: ./be\n' > "$rvc_tmp/AGENTS.md"
  rvc_hm() { rvc_got="$(printf '{"tool_name":"Agent","permission_mode":"default","tool_input":{"subagent_type":"%s","prompt":"%s"%s}}' "$1" "$2" "$3" | CLAUDE_PROJECT_DIR="$rvc_tmp" bash hooks/agent-model.sh --explain)"
    case "$rvc_got" in *"$4"*) ;; *) bad "model hook: $1 '$2' gave $rvc_got, wanted $4";; esac; }
  rvc_hm arnfar-workflow:reviewer 'Review mode: /p/skills/review-standards/modes/code.md\nAdd: 4i\nthe brief' ''                  '"action":"set","agent":"review","stage":"review","given":null,"model":"opus","effort":"high"'
  rvc_hm arnfar-workflow:reviewer 'look at this diff'                                                          ''                  '"agent":"review","stage":"review","given":null,"model":"opus","effort":"high"'
  rvc_hm arnfar-workflow:reviewer 'Review mode: /p/skills/review-standards/modes/ux.md'                        ',"model":"sonnet"' '"action":"raise","agent":"review"'
  rvc_hm arnfar-workflow:reviewer 'Review mode: /p/skills/review-standards/modes/ux.md'                        ',"model":"opus"'   '"action":"keep"'
fi

# 5 the context reference
rvc_c=skills/agent-workflow/references/context.md
if [ -f "$rvc_c" ]; then
  for rvc_n in '## 1. Files hold the feature, the chat holds the board' '## 2. Keep the main chat small' '## 3. A new session at a boundary' '## 4. Picking a feature up'; do
    grep -qxF -- "$rvc_n" "$rvc_c" || bad "$rvc_c: section '$rvc_n' is missing (other files name its sections by number)"
  done
  for rvc_w in '<plugin-root>/tools/handoff-status.sh <workspace> <feature>' '<plugin-root>/tools/work-board.sh list <repo>' '<plugin-root>/tools/plan-graph.mjs <handoff folder> --done <ids>' 'continue from what is on disk' 'No file records that a plan was approved' '`file:line` with one line each' 'Never start a new session while agents are running' 'hooks/pre-compact.sh'; do
    grep -qF -- "$rvc_w" "$rvc_c" || bad "$rvc_c: no longer says '$rvc_w'"
  done
  [ "$(wc -c < "$rvc_c")" -le 9000 ] || bad "$rvc_c is over 9,000 bytes: a session reads it right after a context summary, so it stays short"
else
  bad "$rvc_c is missing: agent-workflow, run-plan.md, parallel.md and hooks/pre-compact.sh point to it"
fi
grep -F '**Context.**' skills/agent-workflow/SKILL.md | grep -qF '`agent-workflow/references/context.md`' || bad "skills/agent-workflow/SKILL.md: section 4 has no Context rule that names agent-workflow/references/context.md"
grep -qF '<plugin-root>/skills/agent-workflow/references/context.md` section 3' skills/agent-workflow/references/run-plan.md || bad "run-plan.md: section 1 no longer points to context.md section 3 before the first launch"
grep -qF '<plugin-root>/skills/agent-workflow/references/context.md` section 4' skills/agent-workflow/references/parallel.md || bad "parallel.md: section 4 no longer says how a lost board is built again (context.md section 4)"

# 6 the PreCompact hook
rvc_h=hooks/pre-compact.sh
if [ -f "$rvc_h" ]; then
  mkdir -p "$rvc_tmp/plain" "$rvc_tmp/prof" "$rvc_tmp/plat/docs/platform" "$rvc_tmp/plat/repo/app" "$rvc_tmp/sdlc"
  printf 'repos:\n  backend: ./be\n' > "$rvc_tmp/prof/AGENTS.md"; : > "$rvc_tmp/plat/docs/platform/sdlc.md"
  printf '# x\n\n## Agent workflow (SDLC)\n' > "$rvc_tmp/sdlc/AGENTS.md"
  rvc_out="$(CLAUDE_PROJECT_DIR="$rvc_tmp/plain" bash "$rvc_h" 2>&1)"; rvc_rc=$?
  { [ "$rvc_rc" = 0 ] && [ -z "$rvc_out" ]; } || bad "pre-compact.sh: a folder with no profile must get no text and exit 0 (exit $rvc_rc, text: $rvc_out)"
  for rvc_n in prof plat/repo/app sdlc; do
    rvc_out="$(CLAUDE_PROJECT_DIR="$rvc_tmp/$rvc_n" bash "$rvc_h" 2>&1 </dev/null)"; rvc_rc=$?
    [ "$rvc_rc" = 0 ] || bad "pre-compact.sh: exit $rvc_rc in $rvc_n (any exit but 0 is shown as an error, and exit 2 blocks the summary)"
    for rvc_w in 'The board of the run' 'its agent id, its task id and its model' 'decisions of the user that no file holds yet' "$PWD/skills/agent-workflow/references/context.md section 4"; do
      case "$rvc_out" in *"$rvc_w"*) ;; *) bad "pre-compact.sh: in $rvc_n the text does not say '$rvc_w'";; esac
    done
    case "$rvc_out" in '{'*) bad "pre-compact.sh: prints JSON; a PreCompact hook gives its instructions as plain text";; esac
  done
  # the text plus a plugin folder path of 250 characters (the longest path desktop-plan-agent.sh holds) stays far
  # below the 10,000 characters a host keeps of one hook's text
  rvc_len="$(CLAUDE_PROJECT_DIR="$rvc_tmp/prof" bash "$rvc_h" | wc -c | tr -d ' ')"
  [ $((rvc_len - ${#PWD} + 250)) -le 2000 ] || bad "pre-compact.sh: the text is $rvc_len characters; keep it under 2,000 with a long plugin path (it is added to every summary)"
  for rvc_n in rel 'C:/Users/x/proj' 'C:\Users\x\proj'; do
    ( CLAUDE_PROJECT_DIR="$rvc_n" bash "$rvc_h" >/dev/null 2>&1 & rvc_p=$!
      ( sleep 10; kill -9 "$rvc_p" 2>/dev/null ) >/dev/null 2>&1 & rvc_k=$!
      wait "$rvc_p"; rvc_rc=$?; kill "$rvc_k" 2>/dev/null; exit "$rvc_rc" ) 2>/dev/null \
      || bad "pre-compact.sh: did not end with exit 0 for the project folder '$rvc_n'"
  done
  python3 - <<'PY' 2>/dev/null || bad "hooks/hooks.json: PreCompact must run hooks/pre-compact.sh once, with a timeout of 5 and no matcher; hooks/codex-hooks.json and hooks/hooks-cursor.json must not name it"
import json, sys
h = json.load(open('hooks/hooks.json'))['hooks'].get('PreCompact') or []
cmds = [(g.get('matcher'), c.get('command'), c.get('timeout')) for g in h for c in g.get('hooks', [])]
assert cmds == [(None, '"${CLAUDE_PLUGIN_ROOT}/hooks/pre-compact.sh"', 5)], cmds
for f in ('hooks/codex-hooks.json', 'hooks/hooks-cursor.json'):
    assert 'pre-compact' not in open(f).read(), f
PY
else
  bad "$rvc_h is missing: hooks/hooks.json runs it before a context summary"
fi
rm -rf "${rvc_tmp:?}"
