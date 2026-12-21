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
  rm -rf "$tmp"
fi
# 12 lessons.sh: add, duplicate, pending, mark
lt="$(mktemp -d)"
bash tools/lessons.sh add "$lt" backend-postgres general f/B1 "Money columns are bigint." >/dev/null
bash tools/lessons.sh add "$lt" backend-postgres general f/B2 "money columns are BIGINT" | grep -q '^duplicate' || bad "lessons.sh did not refuse a duplicate"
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
  rm -rf "$pg"
fi
wr="$(mktemp -d)"; wt="$PWD/tools/task-worktree.sh"
(
  cd "$wr" && git init -q -b main r && cd r && git config user.email check@example.test && git config user.name check && echo a > a && git add a && git commit -qm init
  bash "$wt" add . f be-1 >/dev/null 2>&1 && exit 1
  git switch -qc feat/f && t="$(bash "$wt" add . f be-1)" || exit 1
  echo b > "$t/b" && echo c > "$t/c"
  bash "$wt" finish . f be-1 msg b >/dev/null 2>&1; [ $? = 3 ] || exit 1
  rm "$t/c" && bash "$wt" finish . f be-1 msg b >/dev/null 2>&1 && [ -f b ] && [ ! -d "$t" ]
) || bad "task-worktree.sh add/finish"
rm -rf "$wr"
[ $fail = 0 ] && echo "OK: plugin checks passed ($(ls skills | wc -l | tr -d ' ') skills)"; exit $fail
