#!/usr/bin/env bash
# check-plugin.sh: static checks for the plugin (run from anywhere). Exit 1 on any failure.
root="$(cd "${0%/*}/.." && pwd -P)"; cd "$root" || exit 2
fail=0; bad() { echo "FAIL  $1"; fail=1; }
# 1 every skill folder has SKILL.md whose name: equals the folder
for d in skills/*/; do n="${d#skills/}"; n="${n%/}"
  [ -f "$d/SKILL.md" ] || { bad "no SKILL.md in $d"; continue; }
  grep -q "^name: $n\$" "$d/SKILL.md" || bad "name in $d/SKILL.md is not '$n'"
done
# 2 every <plugin-root>/path and ${CLAUDE_PLUGIN_ROOT}/path written in skills, agents, hooks exists
grep -rIoh '\(<plugin-root>\|\${CLAUDE_PLUGIN_ROOT}\|{{PLUGIN_ROOT}}\)/[A-Za-z0-9_./-]*' skills agents agents-src codex cursor hooks/*.json | sed 's#^[^/]*/##' | sed 's#[./]*$##' | sort -u | while read -r p; do
  [ -e "$p" ] || echo "FAIL  missing path: $p"; done | grep . && fail=1
# 3 no host variable left in skills
grep -rIn 'CLAUDE_PLUGIN_ROOT\|CLAUDE_SKILL_DIR' skills && bad "host variable in skills"
# 4 no graph-tool leftovers
grep -rIil 'codebase-memory\|search_graph\|trace_path' skills agents hooks/*.json hooks/session-start.sh >/dev/null && bad "codebase-memory leftover"
# 5 generated agent files are up to date
bash tools/build-hosts.sh --check >/dev/null || bad "generated agent files are stale (run tools/build-hosts.sh)"
# 6 JSON files parse
for f in .claude-plugin/*.json .codex-plugin/plugin.json .cursor-plugin/plugin.json .agents/plugins/marketplace.json hooks/*.json; do
  python3 -c "import json,sys;json.load(open('$f'))" 2>/dev/null || bad "bad JSON $f"; done
# 7 skill limits: description at most 1024 characters (the listing cuts at 1536), SKILL.md body under 500 lines, no skill named in a description that does not exist
python3 - <<'PY' || fail=1
import os,re,sys
bad=0; names=set(os.listdir('skills'))
for n in sorted(names):
    s=open(f'skills/{n}/SKILL.md').read(); m=re.match(r'---\n(.*?)\n---\n',s,re.S)
    if not m: print(f'FAIL  skills/{n}/SKILL.md has no frontmatter'); bad=1; continue
    d=re.search(r'^description:\s*(?:[>|]-?\s*\n)?(.*?)(?=^[\w-]+:|\Z)',m.group(1),re.S|re.M)
    desc=' '.join(d.group(1).split()) if d else ''
    if not desc: print(f'FAIL  skills/{n}: no description'); bad=1
    if len(desc)>1024: print(f'FAIL  skills/{n}: description is {len(desc)} characters (max 1024)'); bad=1
    if len(s[m.end():].splitlines())>500: print(f'FAIL  skills/{n}: SKILL.md body over 500 lines'); bad=1
    for ref in re.findall(r'\buse ([a-z]+(?:-[a-z]+)+)\b',desc):
        if ref not in names: print(f'FAIL  skills/{n}: description points to missing skill {ref}'); bad=1
# 8 every agent has name and description, and its name is its file name
for f in sorted(os.listdir('agents-src')):
    s=open(f'agents-src/{f}').read(); m=re.match(r'---\n(.*?)\n---\n',s,re.S); fm=m.group(1) if m else ''
    if not re.search(rf'^name: {re.escape(f[:-3])}$',fm,re.M) or not re.search(r'^description: \S',fm,re.M):
        print(f'FAIL  agents-src/{f}: name or description missing or wrong'); bad=1
# 9 every agent named in agent-workflow section 3 exists, and every agent file is named there
t=open('skills/agent-workflow/SKILL.md').read()
for f in os.listdir('agents-src'):
    if f'`{f[:-3]}`' not in t: print(f'FAIL  agent {f[:-3]} is not named in agent-workflow'); bad=1
sys.exit(bad)
PY
# 10 every eval case has a prompt and at least one grader, and no TODO left
for c in evals/*/; do [ -d "$c" ] || continue; case "$c" in evals/results/) continue;; esac
  [ -f "$c/prompt.md" ] && ls "$c"/graders/*.md >/dev/null 2>&1 || bad "eval case $c needs prompt.md and graders/*.md"
  grep -rqs '^TODO' "$c" && bad "eval case $c still has a TODO"
done
# 11 the model hook gives the model of references/models.md for sample launches (needs node or bun; skipped without)
if command -v node >/dev/null 2>&1 || command -v bun >/dev/null 2>&1; then
  tmp="$(mktemp -d)"; printf 'repos:\n  backend: ./be\n' > "$tmp/AGENTS.md"
  hm() { got="$(printf '{"tool_name":"Agent","permission_mode":"default","tool_input":{"subagent_type":"%s","prompt":"%s"%s}}' "$1" "$2" "$3" | CLAUDE_PROJECT_DIR="$tmp" bash hooks/agent-model.sh --explain)"
    case "$got" in *"$4"*) ;; *) bad "model hook: $1 '$2' gave $got, wanted $4";; esac; }
  hm arnfar-workflow:backend  'CRUD slice that copies suppliers'                 ''                  '"action":"set","agent":"backend","stage":"coding","given":null,"model":"sonnet"'
  hm arnfar-workflow:backend  'approve a claim, permission check and a row lock' ''                  '"model":"opus","effort":"high"'
  hm arnfar-workflow:backend  'model: opus (migration on a filled table)'        ',"model":"sonnet"' '"action":"raise"'
  hm arnfar-workflow:backend  'CRUD slice'                                       ',"model":"opus"'   '"action":"keep"'
  hm arnfar-workflow:designer 'list and form page that copies suppliers'         ''                  '"model":"opus","effort":null'
  hm arnfar-workflow:contract 'consumed by two other services'                   ''                  '"model":"fable"'
  hm general-purpose          'read skills/review-standards/modes/code.md'       ',"model":"sonnet"' '"action":"raise","agent":"review"'
  hm Explore                  'find where X is'                                  ''                  'null'
  printf 'repos:\n  backend: ./be\nmodels: { coding: inherit }\n' > "$tmp/AGENTS.md"
  hm arnfar-workflow:frontend 'list page'                                        ''                  '"action":"keep"'
  # the same setting written as a block, a model: line with a full id, a line that is not a model line
  printf 'repos:\n  backend: ./be\nmodels:\n  coding: inherit\n' > "$tmp/AGENTS.md"
  hm arnfar-workflow:frontend 'list page'                                        ''                  '"action":"keep"'
  # a block key with no value is `auto`: it must not take the next key's name as its model
  printf 'repos:\n  backend: ./be\nmodels:\n  coding:\n  review: opus\n' > "$tmp/AGENTS.md"
  hm arnfar-workflow:backend  'CRUD slice'                                       ''                  '"action":"set","agent":"backend","stage":"coding","given":null,"model":"sonnet"'
  printf 'repos:\n  backend: ./be\n' > "$tmp/AGENTS.md"
  hm arnfar-workflow:backend  '  model: claude-opus-9 (migration on a table)'    ''                  '"model":"opus","effort":"high"'
  hm arnfar-workflow:backend  '  model: Supplier (table suppliers)'              ''                  '"model":"sonnet","effort":null,"reason":"routine'
  # fable that cannot run: opus is kept only with the model-fallback line, and only opus
  hm arnfar-workflow:contract 'consumed by two other services'                   ',"model":"opus"'   '"action":"raise"'
  hm arnfar-workflow:contract 'two other services\n  model-fallback: opus (fable is not available)' ',"model":"opus"'   '"action":"keep"'
  hm arnfar-workflow:contract 'two other services\n  model-fallback: sonnet (cheaper)'              ',"model":"sonnet"' '"action":"raise"'
  hm general-purpose          'read skills/review-standards/modes/code.md\n  model-fallback: opus (x)' ',"model":"sonnet"' '"action":"raise","agent":"review"'
  # a named review model keeps the review effort; a reviewer is known by the label line the review modes prescribe
  printf 'repos:\n  backend: ./be\nmodels: { review: fable }\n' > "$tmp/AGENTS.md"
  hm general-purpose          'read skills/review-standards/modes/code.md'       ''                  '"model":"fable","effort":"high"'
  printf 'repos:\n  backend: ./be\n' > "$tmp/AGENTS.md"
  for m in code handoff ux; do
    grep -q "Review mode: <plugin-root>/skills/review-standards/modes/$m.md" "skills/review-standards/modes/$m.md" || bad "review mode $m does not tell the launch to name its mode file, so the model hook cannot know the review"
    hm general-purpose "Review mode: /p/skills/review-standards/modes/$m.md\\nRead each listed file. Do not edit any file." ',"model":"sonnet"' '"action":"raise","agent":"review"'
  done
  # the answer the host reads: refused with the arguments where a classifier reviews calls, rewritten in place elsewhere
  ans() { printf '{"tool_name":"Agent","permission_mode":"%s","tool_input":{"subagent_type":"arnfar-workflow:backend","prompt":"permission check"}}' "$1" | CLAUDE_PROJECT_DIR="$tmp" bash hooks/agent-model.sh | python3 -c "$2" 2>/dev/null || bad "model hook: the answer in $1 mode is wrong"; }
  ans auto    'import json,sys;h=json.load(sys.stdin)["hookSpecificOutput"];assert h["permissionDecision"]=="deny" and "model: \"opus\"" in h["permissionDecisionReason"]'
  ans default 'import json,sys;h=json.load(sys.stdin)["hookSpecificOutput"];assert h["updatedInput"]["model"]=="opus" and h["updatedInput"]["effort"]=="high" and "permissionDecision" not in h'
  [ -z "$(printf 'not json' | bash hooks/agent-model.sh 2>&1)" ] || bad "model hook: unreadable input must pass in silence"
  # a runtime that is there but cannot run the script (an old node): exit 0, nothing on stderr, the launch goes on
  mkdir -p "$tmp/oldnode" && printf '#!/bin/sh\necho "SyntaxError: Unexpected token" >&2\nexit 1\n' > "$tmp/oldnode/node" && chmod +x "$tmp/oldnode/node"
  err="$(printf '{"tool_name":"Agent","tool_input":{"subagent_type":"arnfar-workflow:backend","prompt":"x"}}' | PATH="$tmp/oldnode:$PATH" CLAUDE_PROJECT_DIR="$tmp" bash hooks/agent-model.sh 2>&1 >/dev/null)"
  [ $? = 0 ] && [ -z "$err" ] || bad "model hook: a runtime that cannot run the script must pass in silence (exit 0, no error text)"
  rm -rf "$tmp"
fi
# 12 lessons.sh: add, duplicate, pending, mark
lt="$(mktemp -d)"
bash tools/lessons.sh add "$lt" backend-postgres general f/B1 "Money columns are bigint." >/dev/null
bash tools/lessons.sh add "$lt" backend-postgres general f/B2 "money columns are BIGINT" | grep -q '^duplicate' || bad "lessons.sh did not refuse a duplicate"
bash tools/lessons.sh list "$lt" 'x" system("echo RAN") "' 2>&1 | grep -q RAN && bad "lessons.sh list runs text from its skill argument"
[ "$(bash tools/lessons.sh list "$lt" backend-postgres | wc -l | tr -d ' ')" = 1 ] || bad "lessons.sh list <skill> should print that skill's lesson"
bash tools/lessons.sh add "$lt" none project f/F1 "Reuse SupplierSelect." >/dev/null
[ "$(bash tools/lessons.sh pending "$lt" | wc -l | tr -d ' ')" = 1 ] || bad "lessons.sh pending should list 1 general lesson"
bash tools/lessons.sh mark "$lt" 1 applied >/dev/null
[ -z "$(bash tools/lessons.sh pending "$lt")" ] && [ "$(bash tools/lessons.sh list "$lt" | wc -l | tr -d ' ')" = 1 ] || bad "lessons.sh mark applied did not close the lesson"
rm -rf "$lt"
# 13 db-security-scan.sh: blocks injection, passes bound queries, honours the file list
st="$(mktemp -d)"
printf '%s\n' 'db.execute(sql.raw(`select ${x}`));' > "$st/bad.ts"
printf '%s\n' 'db.execute(sql`select ${x}`);' > "$st/good.ts"
bash tools/db-security-scan.sh "$st" bad.ts | grep -q '^BLOCK sql-raw bad.ts:1' || bad "db-security-scan missed sql.raw"
bash tools/db-security-scan.sh "$st" good.ts >/dev/null || bad "db-security-scan blocked a bound query"
rm -rf "$st"
# 14 plan-graph.mjs schedules by depends-on and files; task-worktree.sh merges a task and refuses stray files
if command -v node >/dev/null 2>&1 || command -v bun >/dev/null 2>&1; then
  js="$(command -v node || command -v bun)"; pg="$(mktemp -d)"
  printf -- '- task: a\n  id: be-1\n  agent: database\n  files: s/t.ts\n- task: b\n  id: be-2\n  agent: backend\n  depends-on: be-1\n  files: s/b.ts\n- task: c\n  id: be-3\n  agent: backend\n  depends-on: be-1\n  files: s/c.ts\n' > "$pg/plan-be.md"
  "$js" tools/plan-graph.mjs "$pg" --waves | grep -q '3 tasks in 3 waves' || bad "plan-graph: one writer per area"
  "$js" tools/plan-graph.mjs "$pg" --waves --worktrees | grep -q '3 tasks in 2 waves' || bad "plan-graph: worktree waves"
  "$js" tools/plan-graph.mjs "$pg" --done be-1 --running be-2 | grep -q '^HOLD be-3' || bad "plan-graph: hold"
  printf -- '- task: a\n  id: be-1\n  agent: backend\n  files: s/a.ts\n- task: b\n  id: be-2\n  agent: backend\n  depends-on: be-1\n  files: s/b.ts\n' > "$pg/plan-be.md"
  "$js" tools/plan-graph.mjs "$pg" --reviewing be-1 | grep -q '^START be-2' || bad "plan-graph: nothing starts during a review"
  sed 's|files: s/b.ts|files: s/a.ts|' "$pg/plan-be.md" > "$pg/x" && mv "$pg/x" "$pg/plan-be.md"
  "$js" tools/plan-graph.mjs "$pg" --reviewing be-1 | grep -q '^HOLD be-2' || bad "plan-graph: started on files under review"
  sed 's/depends-on: be-1/depends-on: be-9/' "$pg/plan-be.md" > "$pg/x" && mv "$pg/x" "$pg/plan-be.md"
  "$js" tools/plan-graph.mjs "$pg" >/dev/null 2>&1 && bad "plan-graph accepted an unknown id"
  # Windows line ends, a forecast during a review, an empty id list, a file given as the folder
  printf -- '- task: a\r\n  id: be-1\r\n  agent: backend\r\n  files: s/a.ts\r\n- task: b\r\n  id: be-2\r\n  agent: backend\r\n  depends-on: be-1\r\n  files: s/b.ts\r\n' > "$pg/plan-be.md"
  "$js" tools/plan-graph.mjs "$pg" --waves | grep -q '2 tasks in 2 waves' || bad "plan-graph: a plan with CRLF line ends"
  "$js" tools/plan-graph.mjs "$pg" --waves --reviewing be-1 | grep -q '^Wave 1: be-2' || bad "plan-graph: --waves with a task under review"
  "$js" tools/plan-graph.mjs "$pg" --done --running be-1 | grep -q '^RUNNING be-1' || bad "plan-graph: an empty --done list took the next flag as an id"
  "$js" tools/plan-graph.mjs "$pg/plan-be.md" >/dev/null 2>&1; [ $? = 2 ] || bad "plan-graph: a file given as the folder is a usage error (exit 2)"
  # a handoff gate reads the status of the front matter only
  printf -- '- task: a\n  id: be-1\n  agent: backend\n  depends-on: 02-contract.md approved\n  files: s/a.ts\n' > "$pg/plan-be.md"
  printf -- '---\nfeature: x\n---\n\nstatus: approved\n' > "$pg/02-contract.md"
  "$js" tools/plan-graph.mjs "$pg" | grep -q '^HOLD be-1' || bad "plan-graph: a status line in the body of a handoff opened its gate"
  printf -- '---\r\nstatus: approved\r\n---\r\n' > "$pg/02-contract.md"
  "$js" tools/plan-graph.mjs "$pg" | grep -q '^START be-1' || bad "plan-graph: an approved handoff with CRLF line ends"
  # a status in parentheses still gates; `database: in this task` (plan-be) is a field of its own; a plan that is
  # not written yet holds the task but not the forecast
  printf -- '---\nstatus: draft\n---\n' > "$pg/02-contract.md"
  printf -- '- task: a\n  id: be-1\n  agent: backend\n  depends-on: `02-contract.md` (approved)\n  files: s/a.ts\n' > "$pg/plan-be.md"
  "$js" tools/plan-graph.mjs "$pg" | grep -q '^HOLD be-1 waits for 02-contract.md approved' || bad "plan-graph: a status written in parentheses did not gate the task"
  printf -- '- task: a\n  id: be-1\n  agent: backend\n  depends-on: none\n  database: in this task\n  files: s/a.ts\n- task: b\n  id: be-2\n  agent: backend\n  depends-on: be-1, plan-fe done\n  files: s/b.ts\n' > "$pg/plan-be.md"
  "$js" tools/plan-graph.mjs "$pg" | grep -q '^START be-1' || bad "plan-graph: 'database: in this task' was read as depends-on text"
  "$js" tools/plan-graph.mjs "$pg" --done be-1 | grep -q '^HOLD be-2 waits for plan-fe (not written)' || bad "plan-graph: a plan that is not written must hold the task that waits for it"
  wv="$("$js" tools/plan-graph.mjs "$pg" --waves 2>/dev/null)"
  case "$wv" in *"Not written yet: plan-fe"*"2 tasks in 2 waves"*) ;; *) bad "plan-graph: --waves must give a forecast when a task waits for a plan not written yet" ;; esac
  rm -rf "$pg"
fi
wr="$(mktemp -d)"; wt="$PWD/tools/task-worktree.sh"
(
  cd "$wr" && git init -q -b main r && cd r && git config user.email check@example.test && git config user.name check && echo a > a && git add a && git commit -qm init
  bash "$wt" add . f be-1 >/dev/null 2>&1 && exit 1
  git switch -qc feat/f && t="$(bash "$wt" add . f be-1)" || exit 1
  echo b > "$t/b" && echo c > "$t/c"
  bash "$wt" finish . f be-1 msg b >/dev/null 2>&1; [ $? = 3 ] || exit 1
  rm "$t/c" && bash "$wt" finish . f be-1 msg b >/dev/null 2>&1 && [ -f b ] && [ ! -d "$t" ] || exit 1
  # a task that committed by itself does not get a stray file past the list
  t="$(bash "$wt" add . f be-2)" || exit 1
  echo d > "$t/d" && echo e > "$t/e" && git -C "$t" add -A && git -C "$t" commit -qm own || exit 1
  bash "$wt" finish . f be-2 msg d >/dev/null 2>&1; [ $? = 3 ] && [ ! -f e ] && [ ! -f d ]
) || bad "task-worktree.sh add/finish"
rm -rf "$wr"
# 15 session-start.sh prints valid JSON in every branch, with the real path where the rule says <plugin-root>
#    (also from a folder with "&" in its name: bash 5.2 and later put the matched text there)
ss="$(mktemp -d)"; mkdir -p "$ss/plain" "$ss/prof" "$ss/plat/docs/platform" "$ss/pl&ug/hooks" "$ss/pl&ug/skills/agent-workflow"
printf 'repos:\n  backend: ./be\n' > "$ss/prof/AGENTS.md"; : > "$ss/plat/docs/platform/sdlc.md"
cp hooks/session-start.sh "$ss/pl&ug/hooks/" && cp skills/agent-workflow/SKILL.md "$ss/pl&ug/skills/agent-workflow/"
get='import json,sys;d=json.load(sys.stdin);c=d.get("additional_context") or d["hookSpecificOutput"]["additionalContext"];t=c.split("## 1.",1)[-1];'
sj() { CLAUDE_PROJECT_DIR="$1" bash "$2" | python3 -c "$get$3" 2>/dev/null || bad "session-start.sh: $4"; }
sj "$ss/plain" hooks/session-start.sh 'assert "project-profile" in c' "the notice of a folder with no profile"
sj "$ss/plat"  hooks/session-start.sh 'assert "Arnfar platform mode" in c' "the platform notice"
sj "$ss/prof"  hooks/session-start.sh 'assert "<plugin-root>" not in t and "/tools/resolve-skill.sh" in t' "the full rule with the plugin path"
sj "$ss/prof"  "$ss/pl&ug/hooks/session-start.sh" 'assert "<plugin-root>" not in t and "pl&ug/tools/resolve-skill.sh" in t' "a plugin folder with & in its path"
CURSOR_VERSION=1 CLAUDE_PROJECT_DIR="$ss/plain" bash hooks/session-start.sh | python3 -c 'import json,sys;assert "additional_context" in json.load(sys.stdin)' 2>/dev/null || bad "session-start.sh: the Cursor shape"
# Claude Code keeps 10,000 characters of one hook's text and shows a 2,000 character preview of anything longer
# (docs/hosts.md), so hooks.json sends the rule as two hooks: each under the limit, every section in exactly one.
CLAUDE_PROJECT_DIR="$ss/prof" bash hooks/session-start.sh --part 1 > "$ss/p1"; CLAUDE_PROJECT_DIR="$ss/prof" bash hooks/session-start.sh --part 2 > "$ss/p2"
CLAUDE_PROJECT_DIR="$ss/prof" bash hooks/session-start.sh > "$ss/pw"
why="$(python3 - "$ss/p1" "$ss/p2" "$ss/pw" 2>&1 <<'PY'
import json,re,sys
def ctx(p):
    s=open(p).read()
    return json.loads(s)["hookSpecificOutput"]["additionalContext"] if s.strip() else ""
a,b,w=(ctx(p) for p in sys.argv[1:4])
heads=lambda t: re.findall(r"(?m)^## .*$",t)
if not 0<len(a)<=10000 or len(b)>10000: sys.exit("a part of the rule is over 10,000 characters (part 1: %d, part 2: %d): shorten skills/agent-workflow/SKILL.md or move text to a reference file" % (len(a),len(b)))
if heads(a)+heads(b)!=heads(w) or len(heads(w))<6: sys.exit("the two parts do not hold every section of the rule exactly once")
if "<plugin-root>" in a.split("## 1.",1)[-1] or "<plugin-root>" in b.split("\n\n",1)[-1] or "Plugin root: /" not in a or "Plugin root: /" not in b: sys.exit("a part does not carry the real plugin path")
PY
)" || bad "session-start.sh --part: $why"
[ -z "$(CLAUDE_PROJECT_DIR="$ss/plain" bash hooks/session-start.sh --part 2)" ] || bad "session-start.sh --part 2 must print nothing where part 1 is the short notice"
CLAUDE_PROJECT_DIR="$ss/plain" bash hooks/session-start.sh --part 1 | python3 -c "$get"'assert "project-profile" in c and "Task list" in c' 2>/dev/null || bad "session-start.sh: the short notice as part 1"
[ "$(grep -c 'session-start.sh\\" --part [12]"' hooks/hooks.json)" = 2 ] || bad "hooks/hooks.json must run session-start.sh --part 1 and --part 2 (one hook would be cut at 10,000 characters)"
# a project folder that is not an absolute POSIX path (relative, a Windows drive) must end, with the short notice:
# the walk up to "/" never got there and the hook ran until the host's timeout. 10 seconds is the limit here.
for v in rel 'C:/Users/x/proj' 'C:\Users\x\proj'; do
  ( CLAUDE_PROJECT_DIR="$v" bash hooks/session-start.sh > "$ss/out" 2>/dev/null & p=$!
    ( sleep 10; kill -9 "$p" 2>/dev/null ) >/dev/null 2>&1 & w=$!
    wait "$p"; rc=$?; kill "$w" 2>/dev/null; exit "$rc" ) 2>/dev/null \
    && python3 -c 'import json,sys;assert "project-profile" in json.load(open(sys.argv[1]))["hookSpecificOutput"]["additionalContext"]' "$ss/out" 2>/dev/null \
    || bad "session-start.sh: did not end (or gave no notice) for the project folder '$v'"
done
rm -rf "$ss"
# 16 the three host manifests carry the same version
python3 - <<'PY' || fail=1
import json,sys
v={f:json.load(open(f)).get('version') for f in ('.claude-plugin/plugin.json','.codex-plugin/plugin.json','.cursor-plugin/plugin.json')}
if len(set(v.values()))>1: print('FAIL  manifest versions differ:',v); sys.exit(1)
PY
# 17 models are named by alias only, so the host moves each one to the newest model by itself; and the hook,
#    models.md and plan review check 13 name the same aliases
grep -rInE 'claude-(fable|mythos|opus|sonnet|haiku)-[0-9]' skills agents-src hooks && bad "a pinned model id in skills, agents or hooks: name the alias"
aliases="$(sed -n 's/^const RANK = {\(.*\)}$/\1/p' hooks/agent-model.mjs | tr ',' '\n' | sed 's/:.*//; s/ //g')"
[ "$(printf '%s\n' "$aliases" | grep -c .)" -ge 4 ] || bad "cannot read the model aliases (RANK) of hooks/agent-model.mjs"
for m in $aliases; do
  grep -q "\`$m\`" skills/agent-workflow/references/models.md && grep -q "\`$m\`" skills/review-standards/modes/plan.md || bad "model alias $m of the hook is not in models.md or not in plan review check 13"
done
# 18 agent-timing.py: a bad --since is a usage error, not a traceback
python3 -B tools/agent-timing.py --since not-a-date >/dev/null 2>&1; [ $? = 2 ] || bad "agent-timing.py: a bad --since should be a usage error (exit 2)"
# 19 handoff-status.sh reads the status and signatures of a handoff, also one saved with Windows line ends
#    (plan-graph.mjs reads such a file as approved, so /team-status must not print "none" for it)
hs="$(mktemp -d)"; mkdir -p "$hs/docs/handoffs/f"
printf 'repos:\n  backend: ./be\nteam:\n  backend: { owner: ann, approves: [02-contract.md] }\n  frontend: { owner: bo, approves: [02-contract.md] }\n' > "$hs/AGENTS.md"
printf -- '---\nstatus: draft\n---\n' > "$hs/docs/handoffs/f/01-design.md"
printf -- '---\r\nstatus: approved\r\napproved-by: [backend, frontend]\r\n---\r\nbody\r\n' > "$hs/docs/handoffs/f/02-contract.md"
got="$(bash tools/handoff-status.sh "$hs")"
printf '%s\n' "$got" | grep -qx 'f|01-design.md|draft|||' || bad "handoff-status.sh: a draft file with LF line ends, got: $got"
printf '%s\n' "$got" | grep -qx 'f|02-contract.md|approved|\[backend, frontend\]|ann|' || bad "handoff-status.sh: an approved file with CRLF line ends, got: $got"
printf -- '---\r\nstatus: approved\r\napproved-by: [backend]\r\n---\r\n' > "$hs/docs/handoffs/f/02-contract.md"
bash tools/handoff-status.sh "$hs" f | grep -q '^f|02-contract.md|approved!MISMATCH|.*|frontend$' || bad "handoff-status.sh: an approved file with a missing signature is a mismatch"
rm -rf "$hs"
# 20 github-flow's next-version.sh runs on the bash of this machine (macOS ships 3.2, which has no `mapfile -d`
#    and calls an empty array unbound): a bump from a feat commit, then exit 1 and no error text with nothing to release
nv="$(mktemp -d)"; nvs="$PWD/skills/github-flow/scripts/next-version.sh"
( cd "$nv" && git init -q . && git config user.email t@t && git config user.name t && git commit -q --allow-empty -m 'chore: init' && git tag v1.2.0 || exit 1
  git commit -q --allow-empty -m 'feat: add x' || exit 1
  [ "$(bash "$nvs" 2>&1)" = 1.3.0 ] || exit 1
  git tag v1.3.0 || exit 1
  out="$(bash "$nvs" 2>&1)"; [ $? = 1 ] && [ -z "$out" ]
) || bad "next-version.sh: wrong answer on this bash (${BASH_VERSION%%(*}): expected 1.3.0, then exit 1 with nothing to release"
rm -rf "$nv"
[ $fail = 0 ] && echo "OK: plugin checks passed ($(ls skills | wc -l | tr -d ' ') skills)"; exit $fail
