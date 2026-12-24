# shellcheck shell=bash
# tools: plan-graph.mjs (desktop, unknown agent, Parallel groups, ids with a number in the role), the model hook
# (desktop, security review, the word table), handoff-status.sh (04-desktop), feature-cost.py, agent-timing.py --by-type
tl="$(mktemp -d)"
if command -v node >/dev/null 2>&1 || command -v bun >/dev/null 2>&1; then
  tljs="$(command -v node || command -v bun)"
  tl_task() { printf -- '- task: %s\n  id: %s\n  agent: %s\n  depends-on: %s\n  files: %s\n' "$1" "$2" "$3" "$4" "$5"; }
  # a desktop task is scheduled; a task of an unknown agent is named and left out; designer and contract tasks give no line
  tlp="$tl/pg1"; mkdir -p "$tlp"
  { tl_task shell desktop-1 desktop none src-tauri/src/lib.rs; tl_task 'odd one' x-1 writer none a.md; } > "$tlp/plan-desktop.md"
  printf -- '- task: Screen and state spec\n  agent: designer\n  files: 01-design.md\n- task: API contract\n  agent: contract\n  files: 02-contract.md\n' > "$tlp/plan-contract.md"
  tlo="$("$tljs" tools/plan-graph.mjs "$tlp")"
  printf '%s\n' "$tlo" | grep -q '^START desktop-1 desktop ' || bad "plan-graph: a desktop-1 task of agent desktop must get a START line"
  printf '%s\n' "$tlo" | grep -qx 'SKIP odd one: unknown agent writer' || bad "plan-graph: a task of an unknown agent must give a SKIP line"
  [ "$(printf '%s\n' "$tlo" | grep -c '^SKIP ')" = 1 ] || bad "plan-graph: designer and contract tasks must give no SKIP line"
  # a Parallel group runs in one wave on one checkout and is verified once; a pair that shares a file does not
  tlp="$tl/pg2"; mkdir -p "$tlp"
  { printf 'Project: x\nParallel: group 1: mobile-2, mobile-3\nExecution: sub-agent\n\n'; tl_task a mobile-1 mobile none app/a.tsx; tl_task b mobile-2 mobile mobile-1 app/b.tsx; tl_task c mobile-3 mobile mobile-1 app/c.tsx; } > "$tlp/plan-mobile.md"
  "$tljs" tools/plan-graph.mjs "$tlp" --waves | grep -q '3 tasks in 2 waves' || bad "plan-graph: the tasks of a Parallel group must run in one wave"
  tlo="$("$tljs" tools/plan-graph.mjs "$tlp" --done mobile-1)"
  [ "$(printf '%s\n' "$tlo" | grep -c '^START mobile-[23] ')" = 2 ] || bad "plan-graph: both tasks of a Parallel group must start together"
  printf '%s\n' "$tlo" | grep -qx 'VERIFY-AFTER-GROUP mobile-2,mobile-3' || bad "plan-graph: a starting Parallel group must give a VERIFY-AFTER-GROUP line"
  sed 's|^Parallel:.*|Parallel: none (mobile-2 and mobile-3 both touch queryKeys.ts)|' "$tlp/plan-mobile.md" > "$tlp/x"
  mkdir -p "$tl/pg2n" && mv "$tlp/x" "$tl/pg2n/plan-mobile.md"
  "$tljs" tools/plan-graph.mjs "$tl/pg2n" --done mobile-1 | grep -q '^HOLD mobile-3 one writer per area' || bad "plan-graph: Parallel: none with a reason that names task ids must give no group"
  sed 's|files: app/c.tsx|files: app/b.tsx|' "$tlp/plan-mobile.md" > "$tlp/x" && mv "$tlp/x" "$tlp/plan-mobile.md"
  "$tljs" tools/plan-graph.mjs "$tlp" --waves | grep -q '3 tasks in 3 waves' || bad "plan-graph: two tasks of a Parallel group that share a file must not run together"
  "$tljs" tools/plan-graph.mjs "$tlp" --done mobile-1 | grep -q '^HOLD mobile-3 shares a file with mobile-2' || bad "plan-graph: a Parallel pair that shares a file must hold the second task"
  "$tljs" tools/plan-graph.mjs "$tlp" --done mobile-1 | grep -q '^VERIFY-AFTER-GROUP' && bad "plan-graph: a Parallel group with one task held must give no VERIFY-AFTER-GROUP line"
  # Parallel: none is no group and gives no NOTE; a line with no ids gives one; a database task of a group stays alone
  tlp="$tl/pg3"; mkdir -p "$tlp"
  { printf 'Parallel: none\n\n'; tl_task a mobile-1 mobile none app/a.tsx; tl_task b mobile-2 mobile mobile-1 app/b.tsx; tl_task c mobile-3 mobile mobile-1 app/c.tsx; } > "$tlp/plan-mobile.md"
  tlo="$("$tljs" tools/plan-graph.mjs "$tlp" --waves)"
  case "$tlo" in *NOTE*) bad "plan-graph: Parallel: none must give no NOTE line" ;; esac
  printf '%s\n' "$tlo" | grep -q '3 tasks in 3 waves' || bad "plan-graph: Parallel: none must keep one writer per area"
  sed 's|^Parallel:.*|Parallel: tasks 2 and 3|' "$tlp/plan-mobile.md" > "$tlp/x" && mv "$tlp/x" "$tlp/plan-mobile.md"
  "$tljs" tools/plan-graph.mjs "$tlp" --waves | grep -q '^NOTE plan-mobile.md: Parallel line not read' || bad "plan-graph: a Parallel line with no task ids must give a NOTE line"
  tlp="$tl/pg4"; mkdir -p "$tlp"
  { printf 'Parallel: be-2, be-3\n\n'; tl_task t be-1 database none s/t.ts; tl_task u be-2 database be-1 s/u.ts; tl_task v be-3 backend be-1 s/v.ts; } > "$tlp/plan-be.md"
  "$tljs" tools/plan-graph.mjs "$tlp" --waves | grep -q '3 tasks in 3 waves' || bad "plan-graph: a database task of a Parallel group must stay alone"
  # ids: a role with a number in it is read whole, and the plain forms still parse in one depends-on list
  tlp="$tl/pg5"; mkdir -p "$tlp"
  tl_task a be-1 backend none be/a.ts > "$tlp/plan-be.md"
  tl_task b be-acc-1 backend none acc/a.ts > "$tlp/plan-be-acc.md"
  { tl_task c fe-web-2-1 frontend none web2/a.tsx; tl_task d fe-web-2-2 frontend fe-web-2-1 web2/b.tsx; } > "$tlp/plan-fe-web-2.md"
  { tl_task e mobile-1 mobile none app/1.tsx; tl_task f mobile-2 mobile mobile-1 app/2.tsx; tl_task g mobile-3 mobile mobile-2 app/3.tsx; } > "$tlp/plan-mobile.md"
  { tl_task h desktop-1 desktop none src-tauri/a.rs; tl_task i desktop-2 desktop desktop-1 src-tauri/b.rs; tl_task last desktop-3 desktop 'be-1, be-acc-1, fe-web-2-1, mobile-3 and desktop-2' src-tauri/c.rs; } > "$tlp/plan-desktop.md"
  tlall="be-1,be-acc-1,fe-web-2-1,mobile-1,mobile-2,mobile-3,desktop-1,desktop-2"
  "$tljs" tools/plan-graph.mjs "$tlp" --done "$tlall" --max 9 2>&1 | grep -q '^START desktop-3 ' || bad "plan-graph: be-1, be-acc-1, fe-web-2-1, mobile-3 and desktop-2 in one depends-on list must all parse"
  for tli in be-1 be-acc-1 fe-web-2-1 mobile-3 desktop-2; do
    tlrest="$(printf '%s' ",$tlall," | sed "s/,$tli,/,/; s/^,//; s/,\$//")"
    "$tljs" tools/plan-graph.mjs "$tlp" --done "$tlrest" --max 9 2>&1 | grep -q "^HOLD desktop-3 waits for $tli\$" || bad "plan-graph: the id $tli in a depends-on list is not read whole"
  done
  "$tljs" tools/plan-graph.mjs "$tlp" --done fe-web-2-1 --max 9 2>&1 | grep -q '^START fe-web-2-2 ' || bad "plan-graph: fe-web-2-1 (a role with a number in it) is not read as one id"
  # model hook: desktop is a coding agent, a security reviewer is a review, a skill path or a new table's columns do not raise
  printf 'repos:\n  backend: ./be\n' > "$tl/AGENTS.md"
  tl_hm() { tlgot="$(printf '{"tool_name":"Agent","permission_mode":"default","tool_input":{"subagent_type":"%s","prompt":"%s"%s}}' "$1" "$2" "$3" | CLAUDE_PROJECT_DIR="$tl" bash hooks/agent-model.sh --explain)"
    case "$tlgot" in *"$4"*) ;; *) bad "model hook: $1 '$2' gave $tlgot, wanted $4";; esac; }
  tl_hm arnfar-workflow:desktop  'settings screen that copies the profile screen'  ''                  '"action":"set","agent":"desktop","stage":"coding","given":null,"model":"sonnet"'
  tl_hm arnfar-workflow:desktop  'add the IPC command save_file and its capability' ''                 '"model":"opus","effort":"high"'
  tl_hm arnfar-workflow:desktop  'wire the updater'                                 ''                 '"model":"opus","effort":"high"'
  tl_hm arnfar-workflow:desktop  'keep the refresh token in the OS keychain'        ''                 '"model":"opus","effort":"high"'
  tl_hm arnfar-workflow:desktop  'list screen'                                      ',"model":"opus"'  '"action":"keep"'
  tl_hm arnfar-workflow:desktop  'add a Rust command that writes the export file to disk' ''           '"model":"opus","effort":"high"'
  tl_hm arnfar-workflow:desktop  'run ffmpeg as a process'                           ''                 '"model":"opus","effort":"high"'
  tl_hm arnfar-workflow:desktop  'allow the asset protocol in the app config'        ''                 '"model":"opus","effort":"high"'
  tl_hm arnfar-workflow:desktop  'desktop shell: list screen for suppliers'          ''                 '"model":"sonnet"'
  tl_hm general-purpose 'Review mode: /p/skills/review-standards/modes/security.md\nRead each listed file. Do not edit any file.' ',"model":"sonnet"' '"action":"raise","agent":"review"'
  tl_hm general-purpose          '/review-standards security orders'               ''                  '"agent":"review","stage":"review","given":null,"model":"opus","effort":"high"'
  tl_hm arnfar-workflow:database 'New table suppliers copying products: hof_id, com_id, name not null' '' '"model":"sonnet","effort":null,"reason":"routine'
  tl_hm arnfar-workflow:backend  'Read /p/skills/backend-auth/SKILL.md then build the list endpoint'    '' '"model":"sonnet","effort":null,"reason":"routine'
  tl_hm arnfar-workflow:backend  '- task: list endpoint\n  skills: /p/skills/backend-auth/SKILL.md\n  files: src/suppliers/list.ts' '' '"model":"sonnet","effort":null,"reason":"routine'
  tl_hm arnfar-workflow:backend  '- task: login\n  skills: /p/skills/backend-crud/SKILL.md\n  files: src/auth/login.ts'            '' '"model":"opus","effort":"high"'
  tl_hm arnfar-workflow:database 'alter invoices: the amount column becomes bigint'  ''                 '"model":"opus","effort":"high"'
  tl_hm arnfar-workflow:database 'make name not null on the existing suppliers rows' ''                 '"model":"opus","effort":"high"'
  tl_hm arnfar-workflow:database 'New table. Nothing else will change.\nColumns: amount, hof_id' ''     '"model":"sonnet"'
  tl_hm arnfar-workflow:database 'drop column legacy_code'                           ''                 '"model":"opus","effort":"high"'
  tl_hm arnfar-workflow:database 'add column amount numeric not null to invoices' ''                 '"model":"opus","effort":"high"'
  tl_hm arnfar-workflow:database 'add a new table payments with amount and hof_id' ''                '"model":"sonnet"'
  tl_hm arnfar-workflow:database 'New table suppliers copying products'              ',"model":"opus"'  '"action":"keep"'
fi
# handoff-status.sh: the done file of a desktop role belongs to the desktop owner
mkdir -p "$tl/ws/docs/handoffs/f"
printf 'repos:\n  desktop: ./app\nteam:\n  desktop: { owner: dee }\n  mobile: { owner: mo }\n' > "$tl/ws/AGENTS.md"
printf -- '---\nstatus: done\n---\n' > "$tl/ws/docs/handoffs/f/04-desktop-done.md"
bash tools/handoff-status.sh "$tl/ws" | grep -qx 'f|04-desktop-done.md|done||dee|' || bad "handoff-status.sh: 04-desktop-done.md must map to the role desktop"
# feature-cost.py: --json gives a total, from any folder; paths are relative; a bad argument is a usage error
tlroot="$PWD"
tlc="$( (cd "$tl" && python3 -B "$tlroot/tools/feature-cost.py" --json) 2>/dev/null | python3 -c 'import json,sys; d=json.load(sys.stdin); t=d["total"]; print(t if isinstance(t,int) and t>0 and not d["missing"] else "")' 2>/dev/null)"
[ -n "$tlc" ] || bad "feature-cost.py --json must print a total above 0 and an empty missing list (a load list names a file that is gone)"
python3 -B tools/feature-cost.py | grep -q '^Main chat [0-9,]* | sub-agents [0-9,]* in [0-9]* launches | all [0-9,]* ' || bad "feature-cost.py: no totals line"
python3 -B tools/feature-cost.py | grep -qF "$tlroot" && bad "feature-cost.py prints an absolute path (paths are relative to the plugin root)"
python3 -B tools/feature-cost.py --nope >/dev/null 2>&1; [ $? = 2 ] || bad "feature-cost.py: a bad argument should be a usage error (exit 2)"
# feature-cost.py: a code reviewer counts the checklist of each listed skill (what tools/skill-checklist.sh prints), not the
# whole skill; a skill with no checklist and ponytail-review count whole; a tree where the files are gone names them.
# Changed in 0.19.0 (review once): the model has no reviewer of a single task any more. Until then it counted two of
# them ("2c reviewer of the database task", "2d reviewer of one backend slice") and the case of the backend
# reviewer below read step 2c as well. The code reviewers are now the two final ones, one per touched role, and the
# cases below fail when a reviewer of one task comes back into the launch list or the Assumed list stops saying
# that none is launched.
tlo="$(python3 -B tools/feature-cost.py)"
printf '%s\n' "$tlo" | grep -qE '^\[sub-agent\] [0-9a-z]+ reviewer of ' && bad "feature-cost.py: the launch list has a reviewer of one task again (no code review runs after a single task: skills/agent-workflow/references/run-plan.md section 3)"
printf '%s\n' "$tlo" | grep -q '^- no review after a single task; one final review over the whole feature: one reviewer per touched role (backend, frontend)' || bad "feature-cost.py: the Assumed list does not say 'no review after a single task; one final review over the whole feature: one reviewer per touched role (backend, frontend)'"
printf '%s\n' "$tlo" | grep -q '^- /plan-be: .*have review: yes, which marks a risk task and launches no reviewer$' || bad "feature-cost.py: the Assumed line of /plan-be does not say that review: yes marks a risk task and launches no reviewer"
tli='4a final reviewer, backend role'
printf '%s\n' "$tlo" | awk -v s="$tli" 'index($0, s) { on = 1; next } /^\[/ { on = 0 } on' > "$tl/fc"
grep -q 'skills/backend-standard/SKILL.md (review checklist: output of tools/skill-checklist.sh)$' "$tl/fc" || bad "feature-cost.py: '$tli' must count the review checklist of backend-standard"
grep -q 'skills/backend-standard/SKILL.md$' "$tl/fc" && bad "feature-cost.py: '$tli' still counts backend-standard whole"
grep -q 'skills/ponytail-review/SKILL.md$' "$tl/fc" || bad "feature-cost.py: '$tli' must count ponytail-review whole"
# ui-audit is in the skills: of every screen task: the coding agent counts the whole file, and the frontend reviewer
# counts nothing of it. Changed in 0.19.0: until then the reviewer counted its review checklist, and this case asked
# for that line. A code brief now has no checklist command for ui-audit or motion-audit (modes/code.md step 3: the
# plans use only their script checks, which the writing agent ran), so the step of the frontend reviewer must not
# name the skill at all, and the mode must still say so. The other screen skills keep their checklist line.
# (The one exception of that step, a page that was not rendered, brings the ui-audit command into the brief. The
# assumed feature renders its pages, so the script counts nothing for it; tools/checks/review-checklists.sh, case
# f3, holds the exception.)
# A listed skill with no checklist section still counts whole (a sample tree with such a frontend-ui; the sample was
# a ui-audit while the reviewer still read that skill)
printf '%s\n' "$tlo" | awk -v s='4b final reviewer, frontend role' 'index($0, s) { on = 1; next } /^$/ { on = 0 } on' > "$tl/fc"
grep -q 'skills/frontend-ui/SKILL.md (review checklist: output of tools/skill-checklist.sh)$' "$tl/fc" || bad "feature-cost.py: the frontend reviewer must count the review checklist of frontend-ui"
grep -q 'skills/ui-audit/SKILL\.md\|skills/motion-audit/SKILL\.md' "$tl/fc" && bad "feature-cost.py: the frontend reviewer still counts ui-audit or motion-audit (a code brief has no checklist command for them: skills/review-standards/modes/code.md step 3)"
# shellcheck disable=SC2016
sed -n '/^3\. Build the review brief/,/^4\. /p' skills/review-standards/modes/code.md | grep -F 'For each listed skill except `ponytail-review`, `ui-audit` and `motion-audit` the brief holds one command line' | grep -qF '`ui-audit` and `motion-audit` get no command' || bad "feature-cost.py counts no ui-audit checklist for a code reviewer, but step 3 of skills/review-standards/modes/code.md no longer says that the brief has no command for ui-audit and motion-audit: change the mode or the SCRIPT_ONLY list of the script"
printf '%s\n' "$tlo" | awk -v s='3a frontend screen task' 'index($0, s) { on = 1; next } /^$/ { on = 0 } on' | grep -q 'skills/ui-audit/SKILL.md$' || bad "feature-cost.py: the frontend screen task must count ui-audit whole (the coding agent runs its checks)"
mkdir -p "$tl/nock/tools" "$tl/nock/skills/frontend-ui" "$tl/nock/skills/ui-audit" && cp tools/feature-cost.py tools/skill-checklist.sh tools/resolve-skill.sh "$tl/nock/tools/"
printf -- '---\nname: frontend-ui\ndescription: x\n---\n\n# Frontend UI\n\n## Steps\n\n1. look\n' > "$tl/nock/skills/frontend-ui/SKILL.md"
printf -- '---\nname: ui-audit\ndescription: x\n---\n\n# UI audit\n\n## Steps\n\n1. look\n' > "$tl/nock/skills/ui-audit/SKILL.md"
python3 -B "$tl/nock/tools/feature-cost.py" 2>/dev/null > "$tl/fc"
grep -q 'skills/frontend-ui/SKILL.md (whole file: no checklist section)$' "$tl/fc" || bad "feature-cost.py: a listed skill with no checklist section must count whole for the reviewer"
grep -q 'skills/ui-audit/SKILL.md (whole file: no checklist section)$' "$tl/fc" && bad "feature-cost.py: ui-audit with no checklist section is counted whole for the reviewer, who gets no command for it and reads nothing of it"
# the reference files only some features load are named with their size and case, are in no total, and a gone one is missing
printf '%s\n' "$tlo" | grep -q '^- the brief comes from /plan-contract .*are not read$' || bad "feature-cost.py: the Assumed list does not say which reference files the assumed feature leaves unread"
printf '%s\n' "$tlo" | grep -q '^Not read by the assumed feature, so in no total .*complete for agent-refs/ and the references/ folders of plan-be, plan-fe, plan-contract and plan-desktop, while a reference file of another skill is shown only when a list in this script names it):$' || bad "feature-cost.py: the heading of the unread files must say for which folders the list is complete and that other reference files are shown only when named"
printf '%s\n' "$tlo" | grep -q '^ *[0-9,]*[0-9]  2 /plan-be: skills/plan-be/references/merge-tasks.md (when two or more adjacent tasks have review: no)$' || bad "feature-cost.py: the unread reference files are not listed with their size, step and case"
# every file under agent-refs/ and in the references/ folders of plan-be, plan-fe, plan-contract and plan-desktop is
# either in a step or under not_counted with its case (eleven agent-refs and plan reference files were once in neither,
# so nobody saw what a desktop role or a missing design adds); the two desktop files of ui-design are named too
python3 -B tools/feature-cost.py --json | python3 -c 'import json,os,sys
d=json.load(sys.stdin); n=d["not_counted"]; got={r["path"] for r in n}
want={"agent-refs/designer-reference.md","agent-refs/designer-motion.md","agent-refs/designer-brand.md","agent-refs/designer-resolved-stack.md","agent-refs/designer-built-feature.md","agent-refs/designer-mobile.md","agent-refs/designer-desktop.md","agent-refs/desktop-reuse.md","agent-refs/desktop-resolved-stack.md","agent-refs/desktop-backend.md","agent-refs/desktop-visual.md","skills/plan-be/references/own-brief.md","skills/plan-be/references/merge-tasks.md","skills/plan-fe/references/own-brief.md","skills/plan-fe/references/no-design.md","skills/plan-contract/references/delta.md","skills/plan-contract/references/ui-constraints.md","skills/plan-desktop/references/add-role.md","skills/plan-desktop/references/new-profile.md","skills/plan-desktop/references/no-shell.md","skills/plan-desktop/references/shared-folder.md","skills/plan-desktop/references/backend-check.md","skills/plan-desktop/references/no-design.md","skills/plan-desktop/references/parts.md","skills/plan-desktop/references/merge.md","skills/ui-design/references/desktop.md","skills/ui-design/references/desktop-extras.md"}
assert want<=got and all(r["chars"]>0 and r["when"] and r["step"] for r in n), sorted(want-got)
assert d["unlisted"]==[], d["unlisted"]
assert d["total"]==d["main"]+d["agents"]==sum(s["chars"]*s["times"] for s in d["steps"]), d["total"]' 2>/dev/null || bad "feature-cost.py --json: not_counted must name each reference file the assumed feature does not load (agent-refs/, the plan skills, the two desktop files of ui-design) with a size above 0, unlisted must be empty (a file under agent-refs/ or in a references/ folder of plan-be, plan-fe, plan-contract or plan-desktop that is in no step and not in not_read(): run python3 tools/feature-cost.py to see it), and the total must be the sum of the steps alone"
printf '%s\n' "$tlo" | grep -q '^ *[0-9,]*[0-9]  desktop task: agent-refs/desktop-reuse.md (when the agent is about to write a hook, helper, type, component or wrapper (most desktop tasks))$' || bad "feature-cost.py: the files a desktop role adds are not listed with the step that would read them"
printf '%s\n' "$tlo" | grep -q "^In no step and not under 'Not read'" && bad "feature-cost.py prints an unlisted file: name it in steps() or in not_read()"
# a new file in one of those folders that no list names is printed and is in "unlisted" (a sample tree with one more file)
mkdir -p "$tl/loose/tools" "$tl/loose/agent-refs" "$tl/loose/skills/plan-fe/references" && cp tools/feature-cost.py tools/skill-checklist.sh tools/resolve-skill.sh "$tl/loose/tools/"
cp agent-refs/designer-brand.md "$tl/loose/agent-refs/designer-brand.md"; printf '# New\n' > "$tl/loose/agent-refs/designer-new-case.md"; printf '# New\n' > "$tl/loose/skills/plan-fe/references/new-case.md"
# a file in a folder below one of them counts too (the list of a folder alone did not see it), a file that is not .md does not
mkdir -p "$tl/loose/agent-refs/desktop" && printf '# New\n' > "$tl/loose/agent-refs/desktop/deep-case.md" && printf 'x\n' > "$tl/loose/agent-refs/desktop/notes.txt"
python3 -B "$tl/loose/tools/feature-cost.py" --json 2>/dev/null | python3 -c 'import json,sys
d=json.load(sys.stdin); assert d["unlisted"]==["agent-refs/designer-new-case.md","agent-refs/desktop/deep-case.md","skills/plan-fe/references/new-case.md"], d["unlisted"]' 2>/dev/null || bad "feature-cost.py --json: a .md file under agent-refs/ (a folder below it too) or plan-fe/references/ that no step and no not_read() row names must be in unlisted, and a named one or a file of another kind must not"
python3 -B "$tl/loose/tools/feature-cost.py" 2>/dev/null | grep -qx '  agent-refs/designer-new-case.md' || bad "feature-cost.py: a file that no list names is not printed under 'In no step and not under Not read'"
# changed in 0.19.0: four code reviewer launches (two of single tasks, two final ones) became the two final ones, and
# every launch of an agent that reads a review mode is named here: the handoff reviewer and those two
python3 -B tools/feature-cost.py --json | python3 -c 'import json,sys
d=json.load(sys.stdin); r=[s for s in d["steps"] if "final reviewer" in s["step"]]
assert len(r)==2 and all(s["times"]==1 for s in r) and all(0<s["chars"]<45000 for s in r), r
assert sorted(s["step"] for s in d["steps"] if "reviewer" in s["step"])==["1c handoff reviewer","4a final reviewer, backend role","4b final reviewer, frontend role"], [s["step"] for s in d["steps"]]' 2>/dev/null || bad "feature-cost.py --json: the code reviewer launches must be the two final ones (one per touched role, no reviewer of a single task), each under 45,000 characters (they read checklists, not whole skills)"
mkdir -p "$tl/gone/tools" && cp tools/feature-cost.py tools/skill-checklist.sh tools/resolve-skill.sh "$tl/gone/tools/"
python3 -B "$tl/gone/tools/feature-cost.py" --json 2>/dev/null | python3 -c 'import json,sys
d=json.load(sys.stdin); assert d["total"]==0 and "skills/backend-standard/SKILL.md" in d["missing"] and "skills/review-standards/modes/code.md" in d["missing"] and "agent-refs/designer-reference.md" in d["missing"], d' 2>/dev/null || bad "feature-cost.py: in a tree without the plugin files --json must end with total 0 and name them under missing (the unread reference files too)"
# security-scan.sh: the header states the four exit codes as the script gives them (it once said "exit 0 means no pattern
# matched", while a WARN line also ends with exit 0): the text, and one run per code on a sample folder.
# Exit 3 goes by the "SKIP <path>" lines, not by what was read: the header once said that exit 0 means a given path was
# read and that exit 3 is for paths that are missing or always left out, while a named empty folder is exit 3 and, with
# --base, a given path with no added line is exit 0 with nothing read
tlh="$(sed -n '2,/^umask 077$/p' tools/security-scan.sh)"
for tli in '#   0  no BLOCK line, and when paths were given at least one of them has no "SKIP <path>" line.' 'With --base only a path that is missing or' 'a given path with no added line (a binary or empty one too) is exit 0.' '#   1  one BLOCK line or more, also when some given path was not read.' '#   2  a bad call: the first argument is not a folder or cannot be entered,' '#   3  paths were given, every one of them has a "SKIP <path>" line (see above) or the list is empty, and there is no' 'exit 0 means no BLOCK line was printed (WARN lines may be), not that the code is safe.'; do
  printf '%s\n' "$tlh" | grep -qF -- "$tli" || bad "security-scan.sh: the header does not say '$tli'"
done
printf '%s\n' "$tlh" | grep -q 'exit 0 means no pattern matched' && bad "security-scan.sh: the header says again that exit 0 means no pattern matched (a WARN line also ends with exit 0)"
printf '%s\n' "$tlh" | grep -q 'at least one of them was read\|each one is missing or always left out' && bad "security-scan.sh: the header ties exit 0 or exit 3 to what was read again (the script goes by the SKIP <path> lines: a named empty folder is exit 3, and with --base a given path with no added line is exit 0)"
mkdir -p "$tl/sx/src" && printf 'export const a = 1;\n' > "$tl/sx/src/ok.ts" && printf 'const cfg = { password: "%s" };\n' 'hunter2hunter2' > "$tl/sx/src/warn.ts"
printf 'const k = "-----BEGIN RSA %s KEY-----";\n' PRIVATE > "$tl/sx/src/block.ts"
tl_sx() { tlw="$1"; shift; tlo="$(SECURITY_SCAN_TOOLS=none bash tools/security-scan.sh "$tl/sx" "$@" 2>/dev/null)"; tlc=$?; [ "$tlc" = "$tlw" ] || bad "security-scan.sh $*: exit $tlc, the header says $tlw"; }
tl_sx 0 src/ok.ts; tl_sx 0 src/warn.ts; printf '%s\n' "$tlo" | grep -qx 'security-scan: 0 blocking, 1 warnings' || bad "security-scan.sh: the sample with a password literal no longer ends with '0 blocking, 1 warnings' (the WARN case of exit 0)"
tl_sx 0 src/ok.ts src/nope.ts; tl_sx 1 src/block.ts; tl_sx 1 src/block.ts src/nope.ts
tl_sx 2 --nope; [ -z "$tlo" ] || bad "security-scan.sh: a bad call printed a report line on stdout (the header says none)"
tl_sx 2 ../x; tl_sx 2 --base; tl_sx 3 src/nope.ts; tl_sx 3 ''
# a named folder with no line to read is exit 3 as well, with its SKIP line (not missing and not always left out)
mkdir -p "$tl/sx/none"; tl_sx 3 none; printf '%s\n' "$tlo" | grep -q '^SKIP none: never scanned, a folder with no line to read' || bad "security-scan.sh: a named empty folder has no 'SKIP none: never scanned, a folder with no line to read' line (the header sends exit 3 to the SKIP <path> lines)"
# a folder that cannot be entered is a bad call (not run as root, which enters any folder)
if [ "$(id -u)" != 0 ]; then mkdir -p "$tl/shut" && chmod 000 "$tl/shut"; SECURITY_SCAN_TOOLS=none bash tools/security-scan.sh "$tl/shut" >/dev/null 2>&1; tlc=$?; chmod 700 "$tl/shut"; [ "$tlc" = 2 ] || bad "security-scan.sh on a folder that cannot be entered: exit $tlc, the header says 2"; fi
# with --base a given path that is there and has no added line gets no SKIP line and the run is exit 0; a missing one is exit 3
if command -v git >/dev/null 2>&1; then
  tl_g() { git -C "$tl/sx" -c user.name=check -c user.email=check@example.invalid -c commit.gpgsign=false "$@"; }
  if tl_g init -q 2>/dev/null && tl_g add src/ok.ts >/dev/null 2>&1 && tl_g commit -q -m base >/dev/null 2>&1; then
    tl_sx 0 --base HEAD src/ok.ts; printf '%s\n' "$tlo" | grep -q '^SKIP src/' && bad "security-scan.sh --base HEAD with a path that has no added line prints a SKIP line for it (the header says it gets none and the run is exit 0)"
    tl_sx 0 --base HEAD none; tl_sx 3 --base HEAD src/nope.ts
  fi
fi
# handoff-status.sh: the file column is the name below the feature folder, also when a folder of the workspace path has
# the name of the feature (the column was cut at the first "/<feature>/" of the path and held a path)
mkdir -p "$tl/billing/ws/docs/handoffs/billing"; printf -- '---\nstatus: draft\n---\n' > "$tl/billing/ws/docs/handoffs/billing/01-design.md"
[ "$(bash tools/handoff-status.sh "$tl/billing/ws")" = 'billing|01-design.md|draft|||' ] || bad "handoff-status.sh: with a workspace below a folder named like the feature the file column must be 01-design.md, got: $(bash tools/handoff-status.sh "$tl/billing/ws")"
# health-check.sh --log: a path that is not a full path is meant from the folder of the caller, not from the plugin
# folder the script enters (the log was written into the repo, which the header says is never changed). The two lines
# are run here by themselves: the script as a whole would start this check again.
tlo="$( (mkdir -p "$tl/caller" && cd "$tl/caller" && eval "$(grep -m1 '^start="\$PWD"' "$tlroot/tools/health-check.sh")"; cd "$tlroot" || exit 1
  log=rel.tsv; eval "$(grep -m1 '^case "\$log" in' tools/health-check.sh)"; printf '%s|' "$log"
  log=/x/abs.tsv; eval "$(grep -m1 '^case "\$log" in' tools/health-check.sh)"; printf '%s|' "$log"
  log=''; eval "$(grep -m1 '^case "\$log" in' tools/health-check.sh)"; printf '%s|' "$log") 2>&1)"
[ "$tlo" = "$tl/caller/rel.tsv|/x/abs.tsv||" ] || bad "health-check.sh: a --log path that is not a full path must be taken from the caller's folder (and a full or empty one left as it is), got: $tlo"
[ "$(grep -n '^start="\$PWD"\|^root=.*cd "\$root"' tools/health-check.sh | head -1 | grep -c 'start=')" = 1 ] || bad "health-check.sh: the caller's folder (start=\"\$PWD\") must be kept before the script enters the plugin folder"
# work-tracker.sh case c: the state keys are found at any indent, and a block that gives no key is a failure (with the
# keys two spaces further in, the case had nothing to test and passed with an atom missing)
mkdir -p "$tl/wt/.claude-plugin" "$tl/wt/hooks" "$tl/wt/types" && cp mods/work-tracker/.claude-plugin/plugin.json "$tl/wt/.claude-plugin/" && cp mods/work-tracker/hooks/failsafe.test.tsx "$tl/wt/hooks/"
sed "s/key: 'isMuted'/key: 'isGone'/" mods/work-tracker/hooks/register.tsx > "$tl/wt/hooks/register.tsx"
awk -v q="'" 'index($0, q "work-tracker" q ": {") { on = 1; print; next } on && /^    }/ { on = 0 } { print (on ? "  " : "") $0 }' mods/work-tracker/types/index.d.ts > "$tl/wt/types/index.d.ts"
tl_wt() { (bad() { echo "FAIL  $1"; }; WT_DIR="$tl/wt"; . tools/checks/work-tracker.sh) 2>&1; }
grep -q "key: 'isGone'" "$tl/wt/hooks/register.tsx" || bad "tools.sh: the sample for work-tracker.sh case c found no isMuted atom to take out of hooks/register.tsx"
[ "$(tl_wt)" = "FAIL  $tl/wt/types/index.d.ts declares state 'isMuted' with no atom in hooks/register.tsx" ] || bad "work-tracker.sh case c: with the state block indented two more spaces and the isMuted atom gone it must print one FAIL line for isMuted, got: $(tl_wt | tr '\n' '|')"
sed "s/^ *\([A-Za-z][A-Za-z0-9]*\)?\{0,1\}: /  \/\/ \1 /" "$tl/wt/types/index.d.ts" > "$tl/wt/x" && mv "$tl/wt/x" "$tl/wt/types/index.d.ts"
tl_wt | grep -qF "no state key read from the 'work-tracker' block" || bad "work-tracker.sh case c: a state block that gives no key must be a FAIL line, not a pass"
# agent-timing.py: a transcript line that is valid JSON and not an object is passed over in both modes (the default
# report ended in a traceback: 'list' object has no attribute 'get')
mkdir -p "$tl/home/.claude/projects/p1/s1/subagents"; printf '[1,2]\n"x"\n7\n' > "$tl/home/.claude/projects/p1/s1/subagents/agent-a.jsonl"
for tli in "" --by-type; do
  # shellcheck disable=SC2086
  tlo="$(HOME="$tl/home" python3 -B tools/agent-timing.py $tli 2>&1)"; tlc=$?
  { [ "$tlc" = 0 ] && ! printf '%s\n' "$tlo" | grep -q 'Traceback'; } || bad "agent-timing.py $tli: a transcript line that is a JSON list, string or number must be passed over, not end in a traceback (exit $tlc)"
done
# agent-timing.py --by-type: a bad --since stays a usage error
python3 -B tools/agent-timing.py --by-type --since not-a-date >/dev/null 2>&1; [ $? = 2 ] || bad "agent-timing.py --by-type: a bad --since should be a usage error (exit 2)"
rm -rf "${tl:?}"
