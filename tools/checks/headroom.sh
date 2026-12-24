# shellcheck shell=bash
# headroom: every size limit the checks hold, in one table, with the room each file has left.
#   over the limit      FAIL (the check file that owns the limit fails too)
#   above 95 percent    a WARN line and no failure: the next change to that file has little room, so move text that
#                       only some runs need into a reference file first (the file must name it with the condition)
# A limit is read from the check file that owns it, so it is written in one place only; a row whose pattern no
# longer finds it fails. A new limit gets a row here. github-flow's 12,000 bytes is the one limit this file owns.
# The session-start rule is listed twice: at the path of this folder, and under a plugin folder of 250 characters,
# the longest path desktop-plan-agent.sh holds (the header of each part carries the path, so a long one has less room).
# Runs from the repo root on bash 3.2; needs python3. Calls bad "<message>"; a WARN never changes the exit code.
# HEADROOM_WARN_PCT (default 95) sets the warning level. HEADROOM_TABLE=1 prints every row as an INFO line.
if hr_out="$(python3 - <<'PY' 2>&1
import json, os, re, subprocess, sys, tempfile

try:
    warn_pct = float(os.environ.get('HEADROOM_WARN_PCT') or 95)
except ValueError:
    print('FAIL  headroom: HEADROOM_WARN_PCT is not a number: ' + os.environ['HEADROOM_WARN_PCT'])
    warn_pct = 95.0
table = os.environ.get('HEADROOM_TABLE') == '1'
texts = {}
seen = []

def text(p):
    if p not in texts:
        try: texts[p] = open(p, encoding='utf-8').read()
        except OSError: texts[p] = None
    return texts[p]

def limit_of(what, owner, pattern, adjust=0):
    """The limit as the owning check file states it: the first group of pattern, plus adjust (-1 for a strict 'less than')."""
    m = re.search(pattern, text(owner) or '')
    if not m:
        print(f'FAIL  headroom: cannot read the limit of {what} from {owner} (pattern {pattern}): that check changed, update its row in tools/checks/headroom.sh')
        return None
    return int(m.group(1)) + adjust

def row(what, size, limit, unit, hint):
    if limit is None or size is None: return
    seen.append(what)
    pct = 100.0 * size / limit
    line = f'{what} is {size} of {limit} {unit} ({pct:.1f}%)'
    if size > limit: print(f'FAIL  headroom: {line}: {hint}')
    elif pct > warn_pct: print(f'WARN  headroom: {line}: {hint}')
    elif table: print(f'INFO  headroom: {line}')

def file_row(path, unit, limit, hint):
    s = text(path)
    if s is None: return                      # the owning check reports a missing file
    row(path, len(s.encode('utf-8')) if unit == 'bytes' else len(s), limit, unit, hint)

PS, DS, DP, DK, PL, CP = ('tools/checks/plan-skills.sh', 'tools/checks/design-spec.sh', 'tools/checks/desktop-plan-agent.sh',
                          'tools/checks/desktop-skill.sh', 'tools/checks/pipeline.sh', 'tools/check-plugin.sh')
RC, TL, OG = 'tools/checks/review-checklists.sh', 'tools/checks/tools.sh', 'tools/checks/operating-guide.sh'
to_ref = 'move text that only some runs need to its references/ folder'
shorten = 'shorten it or split the file'
plan_limit = limit_of('the plan skills', PS, r'-lt (\d+) \] \|\| bad "\$ps_f is', -1)
for n in ('plan-be', 'plan-fe', 'plan-mobile', 'plan-contract'):
    file_row(f'skills/{n}/SKILL.md', 'bytes', plan_limit, to_ref)
# the stop gate of a plan skill: the Hard rule paragraph ends inside the first characters a host keeps
hard_limit = limit_of('the end of the Hard rule paragraph', PS, r'"\$ps_end" -le (\d+) \]')
for n in ('plan-be', 'plan-fe', 'plan-mobile'):
    m = re.search(r'^\*\*Hard rule\.\*\*.*\n?', text(f'skills/{n}/SKILL.md') or '', re.M)
    if m: row(f'skills/{n}/SKILL.md up to the end of its Hard rule paragraph', m.end(), hard_limit, 'characters', 'shorten the text above the Hard rule, or the paragraph')
file_row('agents-src/designer.md', 'bytes', limit_of('agents-src/designer.md', DS, r'-le (\d+) \] \|\| bad "designer\.md is over'), 'move text that only some runs need to agent-refs/')
file_row('skills/plan-desktop/SKILL.md', 'characters', limit_of('skills/plan-desktop/SKILL.md', DP, r'len\(plan\) > (\d+)'), to_ref)
file_row('skills/plan-desktop/references/add-role.md', 'characters', limit_of('add-role.md', DP, r'len\(role\) > (\d+)'), shorten)
file_row('agents-src/desktop.md', 'characters', limit_of('agents-src/desktop.md', DP, r'len\(agent\) > (\d+)'), 'move text that only some runs need to a reference file')
file_row('skills/desktop-app/SKILL.md', 'characters', limit_of('skills/desktop-app/SKILL.md', DK, r'\(hub,(\d+)\)'), to_ref)
file_row('skills/ui-design/references/desktop.md', 'characters', limit_of('skills/ui-design/references/desktop.md', DK, r'\(ui,(\d+)\)'), shorten)
file_row('agent-refs/designer-desktop.md', 'characters', limit_of('agent-refs/designer-desktop.md', DK, r'\(ref,(\d+)\)'), shorten)
file_row('skills/agent-workflow/references/pipeline.md', 'bytes', limit_of('pipeline.md', PL, r'-le (\d+) \] \|\| bad "pipeline\.md is over'), shorten)
# the rules of approve: auto, read only for that value
file_row('skills/agent-workflow/references/pipeline-auto.md', 'bytes', limit_of('pipeline-auto.md', PL, r'-le (\d+) \] \|\| bad "pipeline-auto\.md is over'), shorten)
# what a run under once or auto may ask and what waits for the one stop, read only for those two values
file_row('skills/agent-workflow/references/pipeline-questions.md', 'bytes', limit_of('pipeline-questions.md', PL, r'-le (\d+) \] \|\| bad "pipeline-questions\.md is over'), shorten)
# the page for the person who supervises the work: counted in lines, as wc -l counts them
og_text = text('docs/operating-guide.md')
if og_text is not None:                       # operating-guide.sh reports a missing page
    row('docs/operating-guide.md', og_text.count('\n'), limit_of('docs/operating-guide.md', OG, r'-le (\d+) \] \|\| bad "operating-guide: \$og is over'), 'lines', 'shorten a section, or move a table to a page of its own and name it')
# the one limit this file owns: github-flow keeps the rules every use needs; the steps of a command are in references/cmd-*.md
file_row('skills/github-flow/SKILL.md', 'bytes', 12000, 'move the steps of a command to skills/github-flow/references/cmd-<command>.md')

# review-checklists.sh: the checklist a code reviewer reads in place of a stack skill, measured as that check does
rc_limit = limit_of('a review checklist', RC, r'(?:size > |-le )(\d+)[^\n]*the checklist of')
om = re.search(r'^rcl_own="([^"]*)"', text(RC) or '', re.M)
if not om: print(f'FAIL  headroom: cannot read the rcl_own list of {RC}: update tools/checks/headroom.sh')
for n in (om.group(1).split() if om else []):
    try:
        run = subprocess.run(['bash', 'tools/skill-checklist.sh', f'skills/{n}/SKILL.md'], capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=20)
    except Exception:
        continue
    if run.returncode != 0: continue          # the owning check reports a skill with no checklist
    size = sum(len(re.sub(r'^ *\d+\t', '', l).encode('utf-8')) + 1 for l in run.stdout.splitlines()[2:])
    row(f'the review checklist of skills/{n}', size, rc_limit, 'bytes', 'shorten the checklist section; the detail stays in the sections it names')

# tools.sh: what one code reviewer launch reads in the typical feature of tools/feature-cost.py (since 0.19.0 the two
# final reviewers: the model has no reviewer of a single task)
rv_limit = limit_of('a code reviewer launch', TL, r'0<s\["chars"\]<(\d+)', -1)
try:
    steps = json.loads(subprocess.run([sys.executable, '-B', 'tools/feature-cost.py', '--json'], capture_output=True, text=True, timeout=60).stdout)['steps']
except Exception:
    steps = []                                # tools.sh reports a feature-cost.py that does not answer
for st in steps:
    if 'final reviewer' in st['step']:
        row('feature-cost.py step "' + st['step'] + '"', st['chars'], rv_limit, 'characters', 'a reviewer reads checklists, not whole skills')

# check 7 of check-plugin.sh: the body of every SKILL.md (characters and lines), each description and their total
body_chars = limit_of('a SKILL.md body', CP, r'len\(s\[m\.end\(\):\]\)>(\d+)')
body_lines = limit_of('the lines of a SKILL.md body', CP, r'splitlines\(\)\)>(\d+)')
desc_hard = limit_of('a description', CP, r'if len\(desc\)>(\d+):')
desc_short = limit_of('a short description', CP, r'n not in LONG and len\(desc\)>(\d+)')
desc_total = limit_of('the descriptions together', CP, r'total>(\d+)')
lm = re.search(r'^LONG=\((.*?)\)', text(CP) or '', re.M)
if not lm: print(f'FAIL  headroom: cannot read the LONG list of {CP}: update tools/checks/headroom.sh')
LONG = re.findall(r"'([^']+)'", lm.group(1)) if lm else []
OWN = {'plan-desktop': limit_of('the plan-desktop description', DP, r'len\(desc\) > (\d+)'),
       'desktop-app': limit_of('the desktop-app description', DK, r'len\(desc\)>(\d+)')}
total = 0
for n in sorted(os.listdir('skills')):
    s = text(f'skills/{n}/SKILL.md')
    m = re.match(r'---\n(.*?)\n---\n', s or '', re.S)
    if not m: continue
    body = s[m.end():]
    row(f'skills/{n}/SKILL.md body', len(body), body_chars, 'characters', to_ref)
    row(f'skills/{n}/SKILL.md body', len(body.splitlines()), body_lines, 'lines', to_ref)
    d = re.search(r'^description:\s*(?:[>|]-?\s*\n)?(.*?)(?=^[\w-]+:|\Z)', m.group(1), re.S | re.M)
    desc = ' '.join(d.group(1).split()) if d else ''
    total += len(desc)
    lim = OWN[n] if n in OWN else desc_hard if n in LONG else desc_short
    row(f'skills/{n} description', len(desc), lim, 'characters', 'a longer description fails, so shorten another part of it first')
row('the skill descriptions together', total, desc_total, 'characters', 'a new skill or a longer description needs another one shortened')

# check 15 of check-plugin.sh: each part of the session-start rule, without and with a team: block
part_limit = limit_of('a part of the session-start rule', CP, r'len\(b\)>(\d+)')
def part(folder, n, hook='hooks/session-start.sh'):
    env = dict(os.environ, CLAUDE_PROJECT_DIR=folder)
    env.pop('CURSOR_VERSION', None)
    try:
        out = subprocess.run(['bash', hook, '--part', str(n)], env=env, capture_output=True, text=True, timeout=20).stdout
        return len(json.loads(out)['hookSpecificOutput']['additionalContext'])
    except Exception:
        return None                           # check 15 reports a hook that does not answer
# desktop-plan-agent.sh: the same two parts when the plugin folder has the longest path that check holds. The hook
# and the rule are copied into a folder of that length, as that check does.
long_limit = limit_of('a part of the session-start rule under a long plugin folder', DP, r'not 0 < len\(b\) <= (\d+)')
lm = re.search(r'for dpa_len in ([0-9 ]+);', text(DP) or '')
if not lm: print(f'FAIL  headroom: cannot read the plugin folder lengths (dpa_len) of {DP}: update tools/checks/headroom.sh')
long_len = max(int(x) for x in lm.group(1).split()) if lm else 0
tmp = os.path.realpath(tempfile.mkdtemp())
agents = os.path.join(tmp, 'AGENTS.md')
long_root = os.path.join(tmp, 'p' * max(1, long_len - len(tmp) - 1))
long_files = [os.path.join(long_root, 'hooks', 'session-start.sh'), os.path.join(long_root, 'skills', 'agent-workflow', 'SKILL.md')]
hint = 'move text of skills/agent-workflow/SKILL.md to a reference file (not a third part)'
try:
    if long_len:
        for src, dst in zip(('hooks/session-start.sh', 'skills/agent-workflow/SKILL.md'), long_files):
            os.makedirs(os.path.dirname(dst))
            with open(dst, 'w', encoding='utf-8') as f: f.write(text(src) or '')
    for label, body in (('', 'repos:\n  backend: ./be\n'), (' with a team: block', 'repos:\n  backend: ./be\nteam:\n  backend: { owner: ann }\n')):
        with open(agents, 'w') as f: f.write(body)
        for n in (1, 2):
            row(f'session-start rule part {n}{label}', part(tmp, n), part_limit, 'characters', hint)
        for n in (1, 2) if long_len else ():
            row(f'session-start rule part {n}{label} under a plugin folder of {len(long_root)} characters', part(tmp, n, long_files[0]), long_limit, 'characters', hint)
finally:
    for p in [agents] + long_files:
        try: os.remove(p)
        except OSError: pass
    for d in [os.path.dirname(f) for f in long_files] + [os.path.join(long_root, 'skills'), long_root, tmp]:
        try: os.rmdir(d)
        except OSError: pass

# rows that were once missing: a limit with no row gives no warning before the owning check fails
for need in ('skills/agent-workflow/references/pipeline-auto.md', 'skills/agent-workflow/references/pipeline-questions.md',
             'docs/operating-guide.md', 'skills/plan-desktop/references/add-role.md',
             'session-start rule part 1 under a plugin folder', 'session-start rule part 2 with a team: block under a plugin folder'):
    if not any(w.startswith(need) for w in seen):
        print(f'FAIL  headroom: no size was measured for "{need}": its row is gone from tools/checks/headroom.sh, or its file or hook gave nothing')
PY
)"; then
  while IFS= read -r hr_l; do
    case "$hr_l" in
      'FAIL  '*) bad "${hr_l#FAIL  }" ;;
      'WARN  '*|'INFO  '*) echo "$hr_l" ;;
      '') ;;
      *) bad "headroom: unexpected output: $hr_l" ;;
    esac
  done <<HR_EOF
$hr_out
HR_EOF
else
  bad "headroom: the size table could not be computed: $(printf '%s\n' "$hr_out" | tail -1)"
fi

# github-flow: the main file names one existing reference per command, and no command's steps are back in it
hr_g=skills/github-flow
hr_hint="$(sed -n 's/^argument-hint: *//p' "$hr_g/SKILL.md" | tr -d '"[]' | tr '| ' '\n\n' | grep -v '^<' | sort -u | tr '\n' ' ')"
[ -n "$hr_hint" ] || bad "$hr_g/SKILL.md: no argument-hint to read the commands from"
for hr_c in $hr_hint; do
  hr_row="$(grep -E "^\| .*\`/github-flow $hr_c( [^\`]*)?\`.*\| \`references/cmd-[a-z]+\.md\` \|\$" "$hr_g/SKILL.md")"
  [ -n "$hr_row" ] || { bad "$hr_g/SKILL.md: the Commands table has no row that sends /github-flow $hr_c to a references/cmd-*.md file"; continue; }
  hr_f="$(printf '%s\n' "$hr_row" | grep -o 'references/cmd-[a-z]*\.md' | head -1)"
  [ -f "$hr_g/$hr_f" ] || { bad "$hr_g/SKILL.md sends /github-flow $hr_c to $hr_f, which does not exist"; continue; }
  grep -qF "\`/github-flow $hr_c" "$hr_g/$hr_f" || bad "$hr_g/$hr_f does not hold the steps of /github-flow $hr_c"
done
for hr_f in "$hr_g"/references/cmd-*.md; do
  [ -f "$hr_f" ] || { bad "$hr_g/references has no cmd-*.md file"; continue; }
  grep -qF "references/${hr_f##*/}" "$hr_g/SKILL.md" || bad "$hr_g/SKILL.md does not name references/${hr_f##*/} in its Commands table"
  grep -qF '`SKILL.md` of this skill holds what applies to every command' "$hr_f" || bad "$hr_f does not send the reader to SKILL.md for the rules of every command"
done
grep -qE '^#+ `/github-flow ' "$hr_g/SKILL.md" && bad "$hr_g/SKILL.md holds the steps of a command again (a heading that starts with \`/github-flow): they live in references/cmd-*.md"
for hr_w in '## Never done without being asked' '**You do not choose the version number. The commit history does.**' '## Commit format the calculator depends on' '### Preflight' 'test -x scripts/next-version.sh' 'git remote get-url origin' 'assets/ci.yml' 'read the file the table names for that command before you act' 'A request in plain words'; do
  grep -qF -- "$hr_w" "$hr_g/SKILL.md" || bad "$hr_g/SKILL.md lost a rule every command needs: $hr_w"
done
# a command file still holds the rules of its command (a file that keeps only its heading would pass the cases above)
hr_has() { hr_f="$1"; shift; [ -f "$hr_f" ] || return 0
  for hr_w in "$@"; do grep -qF -- "$hr_w" "$hr_f" || bad "$hr_f lost a rule of its command: $hr_w"; done; }
hr_has "$hr_g/references/cmd-start.md" '**`develop` by default**' 'Switch to `main` instead when the user says "hotfix,"' 'If the tree is dirty, stop'
hr_has "$hr_g/references/cmd-commit.md" 'never `git add -A`, `git add .`, or a' '**A separate turn from writing code. Always.**' '**wait for a yes** before running `git commit`'
hr_has "$hr_g/references/cmd-merge.md" '**Refuse if the target is `main`**' '**A hotfix is not done at that point.**' '**Decide squash from the branch' 'Whoever opened the issue closes it' '**Do not tag.**'
hr_has "$hr_g/references/cmd-review.md" 'do not stash it silently' 'State a verdict at the end' 'This command never commits, pushes,'
hr_has "$hr_g/references/cmd-pr.md" 'Write it for the approver, not the author.' 'references/breaking-changes.md' 'Do not merge.'
hr_has "$hr_g/references/cmd-status.md" 'scripts/next-version.sh --verbose' 'must be empty'
hr_has "$hr_g/references/cmd-release.md" 'Only on `develop`.' 'merge the approved tag, not the branch' '**Wait for explicit confirmation**' 'deploy the tag, not the branch'
# every references/, assets/ and scripts/ path the main file and the command files name is a file of the skill
for hr_p in $(grep -ohE '`(references|assets|scripts)/[A-Za-z0-9._-]+`' "$hr_g/SKILL.md" "$hr_g"/references/cmd-*.md 2>/dev/null | tr -d '`' | sort -u); do
  [ -f "$hr_g/$hr_p" ] || bad "$hr_g: $hr_p is named in SKILL.md or a cmd-*.md file and does not exist"
done
grep -qF 'assets/ci.yml' "$hr_g/references/cmd-init.md" 2>/dev/null && grep -qF 'scripts/init-repo.sh' "$hr_g/references/cmd-init.md" 2>/dev/null || bad "$hr_g/references/cmd-init.md does not name scripts/init-repo.sh and assets/ci.yml"
unset -f hr_has
unset hr_out hr_l hr_g hr_hint hr_c hr_row hr_f hr_w hr_p
