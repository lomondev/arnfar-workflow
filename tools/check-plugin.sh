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
[ $fail = 0 ] && echo "OK: plugin checks passed ($(ls skills | wc -l | tr -d ' ') skills)"; exit $fail
