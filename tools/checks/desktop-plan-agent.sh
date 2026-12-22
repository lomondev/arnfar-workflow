# shellcheck shell=bash
# desktop-plan-agent: plan-desktop and the desktop agent keep their shared names, size limits and safety lines;
# add-role.md (a desktop repo that AGENTS.md does not profile) keeps its rules, and its command runs on a sample workspace.
# Text that only some runs need lives in reference files (skills/plan-desktop/references/, agent-refs/desktop-*.md):
# each is named with its condition, holds its text, and the text is in one place. The session rule fits its two
# hooks under a plugin folder of 120, 172 and 250 characters, without and with a team: block; the short notice of a
# workspace with no AGENTS.md names /plan-desktop. The file list the backend agent passes to db-security-scan.sh is
# one the scanner reads in full.
# Runs from the repo root on bash 3.2; calls bad "<message>"; node or bun only inside the guard at the end.
dpa_s=skills/plan-desktop/SKILL.md; dpa_a=agents-src/desktop.md; dpa_h=skills/desktop-app/SKILL.md
dpa_r=skills/plan-desktop/references/add-role.md
[ -f "$dpa_s" ] || bad "plan-desktop: $dpa_s is missing"
[ -f "$dpa_a" ] || bad "desktop agent: $dpa_a is missing"
[ -f "$dpa_h" ] || bad "desktop-app: $dpa_h is missing (plan-desktop and the desktop agent cite its sections)"
[ -f "$dpa_r" ] || bad "plan-desktop: $dpa_r is missing (step 1 and agent-workflow section 1 send the reader there)"
if [ -f "$dpa_s" ] && [ -f "$dpa_a" ] && [ -f "$dpa_h" ] && [ -f "$dpa_r" ]; then
  dpa_out="$(python3 - "$dpa_s" "$dpa_a" "$dpa_h" "$dpa_r" <<'PY'
import os, re, sys
plan, agent, hub, role = (open(p, encoding='utf-8').read() for p in sys.argv[1:5])
out = []
def fm(text):
    m = re.match(r'---\n(.*?)\n---\n', text, re.S)
    return (m.group(1), text[m.end():]) if m else ('', text)

# plan-desktop: limits and frontmatter
pf, pbody = fm(plan)
if len(plan) > 15200: out.append(f'plan-desktop: SKILL.md is {len(plan)} characters (max 15200)')
keys = re.findall(r'^([\w-]+):', pf, re.M)
if [k for k in keys if k != 'argument-hint'] != ['name', 'description']: out.append(f'plan-desktop: frontmatter keys are {keys}, wanted name, description and an optional argument-hint')
d = re.search(r'^description: (.*)$', pf, re.M)
desc = d.group(1) if d else ''
if not desc or len(desc) > 300: out.append(f'plan-desktop: description is {len(desc)} characters (1 to 300)')
if 'Use when' not in desc: out.append('plan-desktop: description has no "Use when"')
if ': ' in desc: out.append('plan-desktop: description holds ": ", which breaks a plain YAML value')

# plan-desktop: the Hard rule sits between step 1 and step 2 and carries the pipeline pointer word for word
pointer = ('With `pipeline:` other than `each` in `AGENTS.md`, read `<plugin-root>/skills/agent-workflow/references/pipeline.md` '
           'before this step: it says which of the stops and questions merge.')
i1, ih, i2 = pbody.find('\n1. Read `AGENTS.md`'), pbody.find('\n**Hard rule.**'), pbody.find('\n2. ')
if not (0 <= i1 < ih < i2): out.append('plan-desktop: the "Hard rule" paragraph is not right after step 1')
else:
    hard = pbody[ih:i2]
    if pointer not in hard: out.append('plan-desktop: the Hard rule lacks the pipeline pointer sentence, word for word')
    for w in ('stop and end the turn', 'later message'):
        if w not in hard: out.append(f'plan-desktop: the Hard rule lacks "{w}"')

# plan-desktop: shared names and safety lines
for w in ('id: desktop-<N>', 'agent: desktop', '04-desktop-done.md', 'titled `Backend check`', '`plan-be done`', 'covers: R',
          'desktop: bundled | remote', '`review: yes` and `model: opus`', 'signs, notarizes',
          '`src-tauri/tauri.conf.json`', '/project-profile',
          'If it is missing, no role is a desktop role, or `agents:` has no `desktop`',
          '<plugin-root>/skills/agent-workflow/references/models.md',
          '<plugin-root>/skills/agent-workflow/references/parallel.md',
          '<plugin-root>/skills/agent-workflow/references/run-plan.md',
          '<plugin-root>/skills/plan-desktop/references/add-role.md'):
    if w not in plan: out.append(f'plan-desktop: "{w}" is missing')
if '`Parallel`' in plan: out.append('plan-desktop: a `Parallel` header field (only plan-mobile has Parallel groups)')
m = re.search(r'\n- task: <title>\n(.*?)\n```', plan, re.S)
fields = re.findall(r'^  ([\w-]+):', m.group(1), re.M) if m else []
want = ['id', 'agent', 'model', 'depends-on', 'skills', 'references', 'files', 'touch', 'read-also', 'reuse', 'inputs', 'done-file', 'tests', 'review', 'done-when']
if fields != want: out.append(f'plan-desktop: task fields are {fields}, wanted {want}')

# both files: every cited section of desktop-app exists under that heading
heads = set(re.findall(r'^## (\d+\. .+?)\s*$', hub, re.M))
for name, text in (('plan-desktop', plan), ('desktop agent', agent), ('add-role.md', role)):
    cited = set(re.findall(r'sections? `(\d+\. [^`]+)`', text)) | set(re.findall(r'(?:,| and) `(\d+\. [^`]+)`', text))
    if not cited: out.append(f'{name}: cites no section of desktop-app')
    for c in sorted(cited - heads): out.append(f'{name}: cites desktop-app section "{c}", which is not a heading of {sys.argv[3]}')

# add-role.md: a desktop repo that AGENTS.md does not profile. Step 1 and the routing rule send the reader there,
# nothing is written before the user says yes, only the named lines change, and the profile review runs on the result.
# (bash 3.2 reads the quotes of this block to find the end of the command substitution: keep them in pairs)
step1 = pbody[i1:ih] if 0 <= i1 < ih else ''
for w in ('or `agents:` has no `desktop`', '<plugin-root>/skills/plan-desktop/references/add-role.md', "only after the user's yes"):
    if w not in step1: out.append(f'plan-desktop: step 1 lacks "{w}"')
if 'by hand' in step1: out.append('plan-desktop: step 1 still tells the user to add the desktop role by hand')
if 'tell the user to run `/project-profile`' in step1: out.append('plan-desktop: step 1 still sends a workspace with no AGENTS.md to /project-profile, which detects no desktop repo (add-role.md decides)')

# reference files: SKILL.md (or the file that owns it) names each by its full path on the line that states the
# condition, the file opens with its own "Read this when" line, holds the moved text, and that text is not in both places
def ref_file(owner_name, owner, name, cond, words, only_here):
    path = 'skills/plan-desktop/references/' + name
    if not os.path.exists(path): out.append(f'{owner_name}: {path} is missing'); return ''
    t = open(path, encoding='utf-8').read()
    lines = [l for l in owner.splitlines() if '`<plugin-root>/' + path + '`' in l]
    if not lines: out.append(f'{owner_name}: does not name `<plugin-root>/{path}`')
    elif not [l for l in lines if cond in l]: out.append(f'{owner_name}: the line that names {name} lacks its condition "{cond}"')
    if not re.search(r'^Read this when ', t, re.M): out.append(f'{name}: no "Read this when" line')
    if re.search(r'[^\n -~]', t): out.append(f'{name}: a character outside plain ASCII')
    for w in words:
        if w not in t: out.append(f'{name}: "{w}" is missing')
    for w in only_here:
        if w in owner: out.append(f'{owner_name}: holds "{w}" again, which lives in {name}: keep it in one place')
    return t
ref_file('plan-desktop', plan, 'shared-folder.md', 'When the shell lives in the same folder as a frontend role',
         ('`/plan-fe` plans the renderer screens, not this plan', 'never write the folder side by side', '`plan-fe done`', '`plan-desktop done`', 'never `plan-fe done` (a cycle)'),
         ('`plan-desktop done`', '(a cycle)'))
ref_file('plan-desktop', plan, 'backend-check.md', 'the plan then ends with a task titled `Backend check`',
         ('`agent: desktop`, `review: no`', '`plan-be done`', '`03-be-done.md` and `03-db-done.md` in `inputs:`', '`Migrations to run`',
          'not checked: migrations not applied', '`Error codes used`', 'not checked: backend not done'),
         ('`Migrations to run`', '`Error codes used`'))
ref_file('plan-desktop', plan, 'no-design.md', 'there is no `01-design.md`',
         ('`ux-heuristics` and `ui-design`', '`references/desktop.md` of the resolved `ui-design`', 'Domain: <value from AGENTS.md, or missing>', 'sections A, B and C2'),
         ('sections A, B and C2', 'Sector: <value or none>'))
ref_file('plan-desktop', plan, 'parts.md', 'A plan file holds at most 8 tasks',
         ('plan-desktop-part2.md', '`Part: 2 of N`', 'Depends-on outside this part', 'Task numbers run on', 'a part boundary is not a review gate'),
         ('Part: 2 of N', 'a part boundary is not a review gate'))
ref_file('plan-desktop', plan, 'merge.md', 'When two or more adjacent tasks have `review: no`',
         ('title the merged task `A + B`', 'keep every `files:`, `touch:` and `tests:` entry', 'why any two stay apart'),
         ('title the merged task', 'why any two stay apart'))
# "is never merged" belongs to the security list of step 8, which every run reads: once there, not again in merge.md
if plan.count('is never merged') != 1: out.append('plan-desktop: the security list of step 8 must say "is never merged" exactly once')
if os.path.exists('skills/plan-desktop/references/merge.md') and 'never merged' in open('skills/plan-desktop/references/merge.md', encoding='utf-8').read():
    out.append('merge.md: says "never merged" again, which the security list of plan-desktop step 8 owns: keep it in one place')
ref_file('add-role.md', role, 'no-shell.md', 'The command printed nothing',
         ('no folder has a Tauri or Electron shell', 'Write nothing.', 'no shell exists yet', 'profile check 1 tests every `path:`',
          '`/project-scaffold` has no desktop template', 'Go back to where you came from'),
         ('Proposed folder for the new shell', '`/project-scaffold`'))
# a workspace with no AGENTS.md whose only repo is a desktop app: /project-profile finds no candidate there, so
# add-role.md sends it to new-profile.md, which shows five exact lines and creates the file after the same one yes
newp = ref_file('add-role.md', role, 'new-profile.md', '**No `AGENTS.md` at all.**',
         ('it detects no desktop repo', 'it finds no candidate', 'run `/project-profile` first', 'Write nothing before the user says yes',
          'No `pipeline:` value answers for the user', 'then end the turn', 'Reply yes, or name what to change.',
          'After the yes, run `test -e AGENTS.md`', 'with the five lines as shown and nothing else', 'After a no, write nothing and stop',
          'loads at the next session start'),
         ('test -e AGENTS.md',))
for w in ('`AGENTS.md` is missing, has no desktop role, or its `agents:` line has no `desktop`',
          'If it prints nothing, stop and tell the user to run `/project-profile`', 'in place of sections 2 to 5', 'after the same one yes'):
    if w not in role: out.append(f'add-role.md: "{w}" is missing (the case of no AGENTS.md)')
nform = re.search(r'Send one message in this form.*?\n```\n(.*?)\n```', newp, re.S)
five = '# Project profile\nproject: <name of the workspace folder>\nrepos:\n  <the role line>\nagents: [desktop]\n'
if not nform: out.append('new-profile.md: no message form block')
elif five not in nform.group(1) + '\n': out.append('new-profile.md: the message form does not show the five lines of the minimal AGENTS.md, word for word')
# a profile kept in CLAUDE.md (the session hook accepts repos: there): no second profile is written beside it
for w in ("Run `grep -n '^repos:' CLAUDE.md` in the workspace folder", 'write no `AGENTS.md` beside it'):
    if newp and w not in newp: out.append(f'new-profile.md: "{w}" is missing (a workspace whose profile is in CLAUDE.md)')
if newp and not 0 <= newp.find("grep -n '^repos:' CLAUDE.md") < newp.find('Send one message in this form'):
    out.append('new-profile.md: the look at CLAUDE.md must come before the message that offers to create AGENTS.md')
ask, write = newp.find('then end the turn'), newp.find('After the yes, run `test -e AGENTS.md`')
if newp and not 0 <= ask < write: out.append('new-profile.md: "After the yes, run `test -e AGENTS.md`" must come after "then end the turn" (ask first, write after the yes)')

# plan-contract step 3b and the backend agent: two lines other files rely on
pc = open('skills/plan-contract/SKILL.md', encoding='utf-8').read()
dr = [l for l in pc.splitlines() if l.strip().startswith('Desktop role:')]
if not dr or 'or `agents:` has no `desktop`, follow `<plugin-root>/skills/plan-desktop/references/add-role.md` before this step' not in dr[0]:
    out.append('plan-contract: the "Desktop role:" paragraph of step 3b does not send a missing desktop role to add-role.md before that step')
be = open('agents-src/backend.md', encoding='utf-8').read()
scan = [l for l in be.splitlines() if 'tools/db-security-scan.sh' in l]
for w in ('Pass one argument per file, never a list in one variable', '`<r> of <n> named files read` with r equal to n', 'the scan is not evidence',
          '<each `.ts`, `.tsx`, `.js` or `.mjs` file you created or edited, relative to that folder, without test files and deleted files>',
          'counts each one named as not read', 'With no such file, write `db-security-scan: not run (no file it reads)`'):
    if not scan or w not in scan[0]: out.append(f'backend agent: the db-security-scan line lacks "{w}"')
if 'of $named named files read' not in open('tools/db-security-scan.sh', encoding='utf-8').read():
    out.append('backend agent asks for a last line "<r> of <n> named files read", which tools/db-security-scan.sh no longer prints')
flow = open('skills/agent-workflow/SKILL.md', encoding='utf-8').read()
sec1 = re.search(r'^## 1\. .*?(?=^## )', flow, re.S | re.M)
route = [l for l in (sec1.group(0).splitlines() if sec1 else []) if '/project-profile' in l and 'desktop' in l]
if not route: out.append('agent-workflow: section 1 has no line that sends desktop work with no desktop role to add-role.md')
else:
    for w in ('<plugin-root>/skills/plan-desktop/references/add-role.md', 'before any plan command', "only after the user's yes",
              '`src-tauri/tauri.conf.json`', 'no `desktop` in `agents:`'):
        if w not in route[0]: out.append(f'agent-workflow: the desktop line of section 1 lacks "{w}"')
if len(role) > 8500: out.append(f'add-role.md: {len(role)} characters (max 8500)')
if re.search(r'[^\n -~]', role): out.append('add-role.md: a character outside plain ASCII')
for w in ('Write nothing to `AGENTS.md` before the user says yes', 'No `pipeline:` value answers for the user',
          "Never edit, move or reformat another role's line", 'In Arnfar platform mode leave this file and write no `AGENTS.md`',
          '<plugin-root>/skills/review-standards/modes/profile.md', '<plugin-root>/skills/desktop-app/SKILL.md',
          '<role>: { path: <folder>, verify: "<command>", note: "<opening>; <stack>" }',
          'then end the turn', 'Reply yes, or name what to change.', 'After a no, write nothing and stop',
          'cp AGENTS.md "${TMPDIR:-/tmp}/AGENTS.before"', 'diff "${TMPDIR:-/tmp}/AGENTS.before" AGENTS.md', 'and nothing else',
          'Remove and reorder nothing', 'do not add it yourself', '`tauri build`', 'signing or publish step',
          'Tauri 2, bundled', 'Tauri 2, remote', 'When the list already has `desktop`, keep the line',
          '<plugin-root>/skills/plan-desktop/references/no-shell.md', '<plugin-root>/skills/plan-desktop/references/new-profile.md'):
    if w not in role: out.append(f'add-role.md: "{w}" is missing')
# the order of section 4: the question and the end of the turn come before the copy and the edit
ask, write = role.find('then end the turn'), role.find('After the yes, run `cp AGENTS.md')
if not 0 <= ask < write: out.append('add-role.md: "After the yes, run `cp AGENTS.md" must come after "then end the turn" (ask first, write after the yes)')
heads_role = re.findall(r'^## .*$', role, re.M)
if heads_role != ['## 1. Find the desktop repo', '## 2. Which lines are missing', '## 3. Build the lines', '## 4. Ask once, write after the yes', '## 5. No shell yet']:
    out.append(f'add-role.md: section headings are {heads_role}')
# modes/profile.md owns what add-role.md promises to pass: the note openings and the checks it cites by number
prof = open('skills/review-standards/modes/profile.md', encoding='utf-8').read()
c10 = re.search(r'^10\. .*$', prof, re.M)
openings = re.findall(r'`([^`]+)`', c10.group(0).split('starts with', 1)[-1].split('before the first')[0]) if c10 else []
if len(openings) < 5: out.append(f'add-role.md: cannot read the note openings of profile check 10 (got {openings})')
form = re.search(r'Send one message in this form.*?\n```\n(.*?)\n```', role, re.S)
if not form: out.append('add-role.md: section 4 has no message form block')
for w in openings:
    if f'`{w}' not in role: out.append(f'add-role.md: the note opening `{w}` of profile check 10 is missing')
    if form and w not in form.group(1): out.append(f'add-role.md: the message form does not offer the opening "{w}"')
    if nform and w not in nform.group(1): out.append(f'new-profile.md: the message form does not offer the opening "{w}"')
c10d = re.search(r'^10d\. .*$', prof, re.M)
if not (c10d and '`agents:` lists `desktop`' in c10d.group(0) and 'src-tauri/tauri.conf.json' in c10d.group(0)):
    out.append('add-role.md cites profile check 10d, which no longer asks for `desktop` in `agents:` of a repo with src-tauri/tauri.conf.json')
if not re.search(r'^1\. Every `path:` under `repos:` exists', prof, re.M): out.append('add-role.md cites profile check 1 (every path: exists), which changed')
if not re.search(r'^4\. .*at most 30 lines', prof, re.M): out.append('add-role.md names the 30-line limit of profile check 4, which changed')
if len(re.findall(r'^```bash$', role, re.M)) != 1: out.append('add-role.md: wanted exactly one ```bash block (the command of section 1; the case below runs it)')

# evals/desktop-role-gap: the role-line grader takes the folder of the app, never a sibling folder or the shell folder below it
rlp = 'evals/desktop-role-gap/graders/role-line.md'
rl = re.search(r"^pattern: '(.*)'$", open(rlp, encoding='utf-8').read(), re.M) if os.path.exists(rlp) else None
if not rl: out.append(f'{rlp}: missing, or no pattern line in single quotes')
else:
    for text, want in (('desktop: { path: warehouse/desktop, verify: "x" }', True), ('desktop: { path: warehouse/desktop }', True),
                       ('desktop: { path: warehouse/desktop/src-tauri, verify: "x" }', False), ('desktop: { path: warehouse/desktop-old, verify: "x" }', False)):
        if bool(re.search(rl.group(1), text)) != want:
            out.append(f'{rlp}: the pattern {"drops the right" if want else "takes the wrong"} role line "{text}"')

# desktop agent: limits, frontmatter, colour
af, abody = fm(agent)
if len(agent) > 12700: out.append(f'desktop agent: {len(agent)} characters (max 12700)')
for line in ('name: desktop', 'model: inherit', 'disallowedTools: Agent, Skill, Artifact, NotebookEdit'):
    if not re.search(rf'^{re.escape(line)}$', af, re.M): out.append(f'desktop agent: frontmatter line "{line}" is missing')
ad = re.search(r'^description: (.*)$', af, re.M)
adesc = ad.group(1) if ad else ''
for w in ('Use only for a plan task whose agent is desktop.', 'writes 04-desktop-done.md.', 'The task must name files, inputs and skills.'):
    if w not in adesc: out.append(f'desktop agent: description lacks "{w}"')
if ': ' in adesc: out.append('desktop agent: description holds ": ", which breaks a plain YAML value')
col = re.search(r'^color: (\S+)$', af, re.M)
if not col: out.append('desktop agent: no color line')
else:
    for f in sorted(os.listdir('agents-src')):
        if f.endswith('.md') and f != 'desktop.md':
            o = re.search(r'^color: (\S+)$', fm(open(f'agents-src/{f}', encoding='utf-8').read())[0], re.M)
            if o and o.group(1) == col.group(1): out.append(f'desktop agent: color {col.group(1)} is also used by agents-src/{f}')

# desktop agent: operating rules and safety lines
for w in ('{{PLUGIN_ROOT}}/tools/resolve-skill.sh', 'only for a core skill that is not listed',
          "only when the prompt does not carry the role's `verify:` and `conventions:` lines",
          '`cargo check` and `cargo clippy`', 'mocked-IPC',
          'tell the parent to follow `{{PLUGIN_ROOT}}/skills/plan-desktop/references/add-role.md`',
          'every item of its section `5. Security`', 'signs, notarizes',
          'is a request in the done file, never an edit',
          'Never run `git add`, `git commit`, `git push` or `git tag`',
          '`src-tauri/**`', '`src/core/native/**`', '# Desktop done: <feature>', '## Contract change request'):
    if w not in agent: out.append(f'desktop agent: "{w}" is missing')
if '<plugin-root>' in agent: out.append('desktop agent: writes <plugin-root>; a file in agents-src/ writes {{PLUGIN_ROOT}}')
if '/project-profile' in agent: out.append('desktop agent: still sends an unclear role to /project-profile, which detects no desktop repo')
# agent-refs/desktop-*.md: the agent is told to cat each on the line that states its condition, the file holds
# the moved text, and that text is not in both places
def agent_ref(name, cond, words, only_here):
    path = 'agent-refs/' + name
    if not os.path.exists(path): out.append(f'desktop agent: {path} is missing'); return
    t = open(path, encoding='utf-8').read()
    lines = [l for l in agent.splitlines() if 'cat {{PLUGIN_ROOT}}/' + path in l]
    if not lines: out.append(f'desktop agent: does not tell the agent to cat {path}')
    elif not [l for l in lines if cond in l]: out.append(f'desktop agent: the line that names {name} lacks its condition "{cond}"')
    if not re.search(r'^Read (when|before) ', t, re.M): out.append(f'{name}: no "Read when" line')
    if re.search(r'[^\n -~]', t): out.append(f'{name}: a character outside plain ASCII')
    if '<plugin-root>' in t or '{{PLUGIN_ROOT}}' in t: out.append(f'{name}: writes a plugin-folder token (a file the agent reads with cat is not filled in)')
    for w in words:
        if w not in t: out.append(f'{name}: "{w}" is missing')
    for w in only_here:
        if w in agent: out.append(f'desktop agent: holds "{w}" again, which lives in {name}: keep it in one place')
agent_ref('desktop-backend.md', 'When the code of your task calls a backend endpoint',
          ('follow it only if the deviation says `Accepted: yes`', 'build against `02-contract.md`', 'not checked: backend not done', 'never stub the endpoint in the backend repo'),
          ('Accepted: yes', 'never stub the endpoint'))
agent_ref('desktop-visual.md', 'only when the task adds or changes a screen, window or menu',
          ('the renderer in a browser with IPC mocked, or the running debug build', 'never run a script that kills whatever holds its port',
           'never stop a server you did not start', 'Visual check: not checked (<reason>)'),
          ('never stop a server you did not start', 'IPC mocked, or'))
agent_ref('desktop-reuse.md', 'Before you write any hook, helper, type, component or wrapper',
          ('`rg -n -i` two or three synonyms', 'Never write a second one', "Never import another feature's folder", 'duplicate to migrate: <name> (<file>)',
           'reuse scan <purpose>: reused <file:line>'),
          ('Never write a second one', 'duplicate to migrate'))
agent_ref('desktop-resolved-stack.md', 'If `Resolved stack` is missing',
          ('`src-tauri/Cargo.toml`, `src-tauri/tauri.conf.json` and `package.json`', 'write it at the top of the brief', '`desktop: bundled | remote`', 'never guessed'),
          ('never guessed',))
for f in sorted(os.listdir('agent-refs')):
    if f.startswith('desktop-') and f.endswith('.md') and 'cat {{PLUGIN_ROOT}}/agent-refs/' + f not in agent:
        out.append(f'desktop agent: agent-refs/{f} exists but the agent is never told to cat it')

# desktop agent: the report shape is the one of mobile.md
def shape(text):
    m = re.search(r'\*\*Report\*\* in exactly this shape:\n\s*```\n(.*?)\n\s*```', text, re.S)
    return [l.strip() for l in m.group(1).splitlines()] if m else None
if os.path.exists('agents-src/mobile.md'):
    ms, ds = shape(open('agents-src/mobile.md', encoding='utf-8').read()), shape(agent)
    if not ds: out.append('desktop agent: no report shape block')
    elif ms and [l.replace('Role: mobile', 'Role: desktop') for l in ms] != ds:
        out.append('desktop agent: the report shape differs from the one in agents-src/mobile.md')
print('\n'.join(out))
PY
)"
  while IFS= read -r dpa_l; do [ -n "$dpa_l" ] && bad "$dpa_l"; done <<DPA_EOF
$dpa_out
DPA_EOF
fi
# plan-graph schedules a desktop plan: the Backend check waits for the plan's other task and for plan-be
if command -v node >/dev/null 2>&1 || command -v bun >/dev/null 2>&1; then
  dpa_js="$(command -v node || command -v bun)"; dpa_tmp="$(mktemp -d)"
  printf -- '- task: export command\n  id: desktop-1\n  agent: desktop\n  depends-on: none\n  files: src-tauri/src/commands/leave.rs\n- task: Backend check\n  id: desktop-2\n  agent: desktop\n  depends-on: desktop-1, plan-be done\n  files: src/core/native/leave.ts\n' > "$dpa_tmp/plan-desktop.md"
  printf -- '- task: api\n  id: be-1\n  agent: backend\n  depends-on: none\n  files: backend/src/a.ts\n' > "$dpa_tmp/plan-be.md"
  "$dpa_js" tools/plan-graph.mjs "$dpa_tmp" 2>&1 | grep -q '^START desktop-1' || bad "plan-graph: a desktop-1 task of plan-desktop.md did not start"
  "$dpa_js" tools/plan-graph.mjs "$dpa_tmp" --done desktop-1 2>&1 | grep -q '^HOLD desktop-2' || bad "plan-graph: the desktop Backend check did not wait for plan-be"
  "$dpa_js" tools/plan-graph.mjs "$dpa_tmp" --done desktop-1,be-1 2>&1 | grep -q '^START desktop-2' || bad "plan-graph: the desktop Backend check did not start after plan-be"
fi
# add-role.md section 1: the stated command, run as written on a sample workspace. One line per shell, nothing from
# node_modules, build output, a hidden folder (.next, a worktree under .claude) or a <repo>-worktrees folder of
# tools/task-worktree.sh, a folder name with a space read whole. Linux CI runs it with GNU find and grep.
# It uses the temp folder of the block above (made here when that block did not run); the last line removes it.
[ -d "${dpa_tmp:-}" ] || dpa_tmp="$(mktemp -d)"
if [ -f "$dpa_r" ] && [ -d "$dpa_tmp" ]; then
  dpa_ws="$(cd "$dpa_tmp" && pwd -P)/role"
  mkdir -p "$dpa_ws/w/app/src-tauri/target/x/src-tauri" "$dpa_ws/w/apps/my desk/src-tauri" "$dpa_ws/w/both/src-tauri" \
    "$dpa_ws/w/shell/dist/pack" "$dpa_ws/w/web/node_modules/electron" "$dpa_ws/w/app/node_modules/dep" \
    "$dpa_ws/one/src-tauri" "$dpa_ws/none/web" \
    "$dpa_ws/w/.claude/worktrees/t1/app/src-tauri" "$dpa_ws/w/app-worktrees/f-desktop-1/src-tauri" "$dpa_ws/w/web/.next/standalone"
  awk '/^```bash$/ {on = 1; next} /^```$/ {on = 0} on' "$dpa_r" > "$dpa_ws/find-desktop.sh"
  [ -s "$dpa_ws/find-desktop.sh" ] || bad "add-role.md: no command in the bash block of section 1"
  for dpa_f in "$dpa_ws/w/app" "$dpa_ws/w/apps/my desk" "$dpa_ws/w/both" "$dpa_ws/w/app/src-tauri/target/x" "$dpa_ws/one" \
    "$dpa_ws/w/.claude/worktrees/t1/app" "$dpa_ws/w/app-worktrees/f-desktop-1"; do
    printf '{"build":{"frontendDist":"../out"}}\n' > "$dpa_f/src-tauri/tauri.conf.json"
  done
  printf '{"name":"app","dependencies":{"react":"19"},"scripts":{"typecheck":"tsc --noEmit"}}\n' > "$dpa_ws/w/app/package.json"
  printf '{\n  "name": "shell",\n  "devDependencies": {\n    "electron" : "31"\n  }\n}\n' > "$dpa_ws/w/shell/package.json"
  printf '{"name":"both","devDependencies":{"electron":"31"}}\n' > "$dpa_ws/w/both/package.json"
  printf '{"name":"web","dependencies":{"next":"16","react":"19"}}\n' > "$dpa_ws/w/web/package.json"
  cp "$dpa_ws/w/web/package.json" "$dpa_ws/none/web/package.json"
  printf '{"name": "electron", "version": "31.0.0"}\n' > "$dpa_ws/w/web/node_modules/electron/package.json"
  printf '{"name":"dep","dependencies":{"electron":"31"}}\n' > "$dpa_ws/w/app/node_modules/dep/package.json"
  cp "$dpa_ws/w/shell/package.json" "$dpa_ws/w/shell/dist/pack/package.json"
  cp "$dpa_ws/w/shell/package.json" "$dpa_ws/w/web/.next/standalone/package.json"
  printf 'repos:\n  frontend: { path: web, verify: "bun run lint", note: "staff back office" }\nagents: [designer, frontend]\n' > "$dpa_ws/w/AGENTS.md"
  cp "$dpa_ws/w/AGENTS.md" "$dpa_ws/AGENTS.before"
  dpa_want="$(printf 'electron both\nelectron shell\ntauri app\ntauri apps/my desk\ntauri both')"
  dpa_got="$(cd "$dpa_ws/w" && LC_ALL=C bash "$dpa_ws/find-desktop.sh" 2>&1)"
  [ "$dpa_got" = "$dpa_want" ] || bad "add-role.md: the command of section 1 printed '$(printf '%s' "$dpa_got" | tr '\n' '|')' on the sample workspace, wanted '$(printf '%s' "$dpa_want" | tr '\n' '|')'"
  dpa_got="$(cd "$dpa_ws/one" && LC_ALL=C bash "$dpa_ws/find-desktop.sh" 2>&1)"
  [ "$dpa_got" = "tauri ." ] || bad "add-role.md: a shell in the folder of AGENTS.md must print 'tauri .', got '$dpa_got'"
  dpa_got="$(cd "$dpa_ws/none" && LC_ALL=C bash "$dpa_ws/find-desktop.sh" 2>&1)"
  [ -z "$dpa_got" ] || bad "add-role.md: a workspace with no shell must print nothing, got '$dpa_got'"
  # the tool shell of Claude Code on macOS is zsh: the same text must print the same lines there
  # (-f: no startup file of the person who runs the check, so a line one of them prints is not counted)
  if command -v zsh >/dev/null 2>&1; then
    dpa_got="$(cd "$dpa_ws/w" && LC_ALL=C zsh -f "$dpa_ws/find-desktop.sh" 2>&1)"
    [ "$dpa_got" = "$dpa_want" ] || bad "add-role.md: under zsh the command of section 1 printed '$(printf '%s' "$dpa_got" | tr '\n' '|')'"
  fi
  cmp -s "$dpa_ws/AGENTS.before" "$dpa_ws/w/AGENTS.md" || bad "add-role.md: the command of section 1 changed AGENTS.md (it must only read)"
  # The routing line reaches a session: part 1 of the session rule carries the real path of add-role.md. An installed
  # copy has a plugin folder of about 65 characters. With one of 120, 172 and 250 each part still fits in the 10,000
  # characters Claude Code keeps of one hook, and sections 1 to 3 stay in part 1. The hook takes the room of part 1
  # from the real length of its header: with a fixed 9,000 the split broke from 173 on (part 2 was 12,271).
  # Each length runs twice: without a team: block, and with one, which adds section 7 to part 2 (9,373 at 250).
  mkdir -p "$dpa_ws/wt" && { cat "$dpa_ws/w/AGENTS.md"; printf 'team:\n  a: [frontend]\n'; } > "$dpa_ws/wt/AGENTS.md"
  for dpa_len in 120 172 250; do for dpa_t in w wt; do
    dpa_n=$((dpa_len - ${#dpa_ws} - 1)); [ "$dpa_n" -ge 1 ] || dpa_n=1
    dpa_long="$dpa_ws/$(printf '%*s' "$dpa_n" '' | tr ' ' 'p')"
    mkdir -p "$dpa_long/hooks" "$dpa_long/skills/agent-workflow" && cp hooks/session-start.sh "$dpa_long/hooks/" && cp skills/agent-workflow/SKILL.md "$dpa_long/skills/agent-workflow/"
    printf '{}\n' | CLAUDE_PROJECT_DIR="$dpa_ws/$dpa_t" bash "$dpa_long/hooks/session-start.sh" --part 1 > "$dpa_ws/p1" 2>/dev/null
    printf '{}\n' | CLAUDE_PROJECT_DIR="$dpa_ws/$dpa_t" bash "$dpa_long/hooks/session-start.sh" --part 2 > "$dpa_ws/p2" 2>/dev/null
    dpa_why="$(python3 - "$dpa_ws/p1" "$dpa_ws/p2" "$dpa_long" "$dpa_t" 2>&1 <<'PY'
import json, sys
def ctx(p):
    s = open(p).read()
    return json.loads(s)["hookSpecificOutput"]["additionalContext"] if s.strip() else ""
a, b, root, team = ctx(sys.argv[1]), ctx(sys.argv[2]), sys.argv[3], sys.argv[4] == "wt"
if not 0 < len(a) <= 10000 or not 0 < len(b) <= 10000: sys.exit("with a plugin folder of %d characters%s a part of the session rule is empty or over 10,000 characters (part 1: %d, part 2: %d)" % (len(root), " and a team: block" if team else "", len(a), len(b)))
if ("## 7. Team mode" in b) != team: sys.exit("section 7 of the session rule must be in part 2 with a team: block and in no part without one")
if root + "/skills/plan-desktop/references/add-role.md" not in a: sys.exit("part 1 of the session rule does not carry the real path of add-role.md")
if "## 1. Classify" not in a or "## 3. Sub-agents" not in a or "## 3. Sub-agents" in b: sys.exit("with a plugin folder of %d characters sections 1 to 3 are not all in part 1" % len(root))
PY
)" || bad "session-start.sh: $dpa_why"
  done; done
  # new-profile.md: the five lines it shows, written as AGENTS.md with a role line of the form of add-role.md section 3,
  # switch the workflow rule on at the next session start (the hook looks for a line that starts with repos:)
  mkdir -p "$dpa_ws/solo" && printf '# Project profile\nproject: solo\nrepos:\n  desktop: { path: ., verify: "cargo test --manifest-path src-tauri/Cargo.toml", note: "staff back office; Tauri 2, bundled" }\nagents: [desktop]\n' > "$dpa_ws/solo/AGENTS.md"
  printf '{}\n' | CLAUDE_PROJECT_DIR="$dpa_ws/solo" bash hooks/session-start.sh --part 1 2>/dev/null | grep -q '## 1\. Classify' || bad "new-profile.md: an AGENTS.md of its five lines does not load the workflow rule at session start"
  [ ! -d "$dpa_ws/one" ] || printf '{}\n' | CLAUDE_PROJECT_DIR="$dpa_ws/one" bash hooks/session-start.sh --part 1 2>/dev/null | grep -q 'project-profile' || bad "session-start.sh: a workspace with no AGENTS.md no longer gets the short notice"
  # that notice is all such a session knows of the plugin. $dpa_ws/one has no AGENTS.md and a Tauri shell only, where
  # /project-profile finds no candidate: the notice must name /plan-desktop for desktop work, whose step 1 leads to new-profile.md
  [ ! -d "$dpa_ws/one" ] || printf '{}\n' | CLAUDE_PROJECT_DIR="$dpa_ws/one" bash hooks/session-start.sh --part 1 2>/dev/null \
    | grep -q 'project-profile detects no desktop repo: for work on a desktop app .* run /arnfar-workflow:plan-desktop instead' \
    || bad "session-start.sh: the short notice of a workspace with no AGENTS.md sends desktop work to /project-profile only, which detects no desktop repo (it must name /arnfar-workflow:plan-desktop)"
  # backend agent and tools/db-security-scan.sh: the list the agent is told to pass gives r equal to n, and each kind of
  # file the scanner does not count as read (today a test file, a file that is not .ts, .tsx, .js or .mjs, a deleted
  # file) is left out by the agent's own words. Before, the agent named every file it made, tests too, and a correct
  # run ended "1 of 2 named files read", which the same line called wrong paths.
  mkdir -p "$dpa_ws/be/src" "$dpa_ws/be/drizzle" && printf 'export const a = 1\n' > "$dpa_ws/be/src/a.ts" && cp "$dpa_ws/be/src/a.ts" "$dpa_ws/be/src/a.test.ts" && printf 'select 1;\n' > "$dpa_ws/be/drizzle/0001.sql"
  dpa_scan() { bash tools/db-security-scan.sh "$dpa_ws/be" "$@" 2>/dev/null | tail -1; }
  dpa_be="$(grep -F 'tools/db-security-scan.sh' agents-src/backend.md | head -1)"
  [ "$(dpa_scan src/a.ts)" = "db-security-scan: 0 blocking, 0 warnings, 1 of 1 named files read" ] || bad "backend agent: tools/db-security-scan.sh with one clean .ts file does not end with '1 of 1 named files read', the line the agent is told to check"
  case "$(dpa_scan src/a.ts src/a.test.ts)" in *"2 of 2 named files read") ;; *) case "$dpa_be" in *"without test files"*) ;; *) bad "backend agent: the scanner does not count a named test file as read, so the db-security-scan line must leave test files out (r equal to n would never hold)" ;; esac ;; esac
  case "$(dpa_scan src/a.ts drizzle/0001.sql)" in *"2 of 2 named files read") ;; *) case "$dpa_be" in *'<each `.ts`, `.tsx`, `.js` or `.mjs` file you created or edited'*) ;; *) bad "backend agent: the scanner does not count a named .sql file as read, so the db-security-scan line must name the file kinds to pass" ;; esac ;; esac
  case "$(dpa_scan src/a.ts src/gone.ts)" in *"2 of 2 named files read") ;; *) case "$dpa_be" in *"deleted files"*) ;; *) bad "backend agent: the scanner does not count a deleted file as read, so the db-security-scan line must leave deleted files out" ;; esac ;; esac
fi
if [ -d "$dpa_tmp" ]; then rm -rf "$dpa_tmp"; fi
