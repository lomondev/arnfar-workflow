# shellcheck shell=bash
# orchestrator: rules of the main session that no other check file holds.
# 1 Handoff files are written with the host's file tool, one file per call. In a feature run the main session wrote
#   00-brief.md with "cat > ... <<" and three plan files with one inline script; the permission layer refused the script
#   (nobody can review it in a prompt), no plan was written and the run stopped to ask. The rule is stated once, in
#   section 4 of skills/agent-workflow/SKILL.md, which the session-start hook sends in part 2 of the rule (part 1,
#   sections 0 to 3, has no room for it under a long plugin folder). Every plan skill names it in one line, the three
#   host tool tables give the tool, and no text of these skills shows a shell write.
# 2 A scan that was given paths and read none of them (exit 3) is not a pass: references/parallel.md section 4 step 6.
# 3 One wording per rule. A review found rules stated in two or more files with different outcomes (an `assumed:` item
#   that stops the run in one section and one task in another, a fix-round cap of one, two or three, per-task caps
#   copied into the agents without the exemptions of the plan skill). One place now owns each rule and the others
#   point to it; the lines below fail when a second wording comes back or a pointer loses its target.
# 4 Review once (0.19.0). The code review gate runs once per feature, as the final review, and `review: yes` marks a
#   risk task that launches no reviewer. Before, a code review ran after each task whose `review` was yes and again
#   over the whole plan, so the same files were reviewed twice and every such task held its dependants for a review.
#   Section 4b of the main skill (always loaded), modes/code.md and references/run-plan.md section 3 each say once
#   per feature and give the final review one scope (every file the feature changed); the dispatch loop of
#   parallel.md launches, waits for and counts no review of a single task; and no skill, agent source or hook says
#   in the words of the old rule that a code review follows a `review: yes` task. The same block holds what goes
#   with it: the end verify that is not run twice, the database scan run once per backend repo, the one extra review
#   after a large fix round, and the platform notice.
# Not checked: whether a model follows these rules (no session is run here).
# Runs from the repo root on bash 3.2; needs python3 for the hook cases. Calls bad "<message>" on failure.
orc_f=skills/agent-workflow/SKILL.md
if [ ! -f "$orc_f" ]; then bad "orchestrator: no $orc_f"; else
  orc_c="$(grep -c '^- \*\*Handoff files\.\*\*' "$orc_f")"
  [ "$orc_c" = 1 ] || bad "agent-workflow: the 'Handoff files' rule must be one bullet, stated once (found $orc_c)"
  # in section 4 (rules that always apply), so the hook sends it in part 2: sections 0 to 3 are part 1 and have no room
  orc_4="$(awk '/^## 4\. /{f=1;next} /^## /{f=0} f' "$orc_f" | grep '^- \*\*Handoff files\.\*\*')"
  [ -n "$orc_4" ] || bad "agent-workflow: the 'Handoff files' rule is not in section 4 (Rules that always apply)"
  for orc_w in '`00-brief.md`, `01-design.md`, `02-contract.md`, every `plan-*.md`, `plan-notes.md` and the done files' 'Write and change' 'file-write or edit tool, one file per call' '(several calls in one response)' 'so that a person who approves each step can read what is written' 'Never with a shell here-document, an inline script or one command that writes several files' 'A check runs as its own command after the write'; do
    printf '%s\n' "$orc_4" | grep -qF -- "$orc_w" || bad "agent-workflow section 4, 'Handoff files': missing or reworded: $orc_w"
  done
  printf '%s\n' "$orc_4" | grep -qiE 'unless|except|may (also )?use|when (it is )?faster|large file' && bad "agent-workflow section 4, 'Handoff files': the rule has an exception that lets a shell write back in"
fi
# every plan skill names the rule in one line, word for word, before its first numbered step that names a handoff file.
# (A step that starts with "Write" or "Create" is not the first writer everywhere: plan-be step 5 and plan-fe step 8
# create a missing 00-brief.md and start with "If". So the line must come before any numbered step with a handoff path.)
# In Arnfar platform mode and in a folder with no profile the session-start hook sends no section 4, so this line is
# the only place such a plan run reads the rule: it carries the action itself (file tool, one file per call, no shell).
orc_p='**Handoff files.** Write and change them as `agent-workflow` section 4 says: the file tool, one file per call, no shell writes.'
for orc_s in plan-be plan-fe plan-mobile plan-desktop plan-contract plan-design; do
  orc_k="skills/$orc_s/SKILL.md"; [ -f "$orc_k" ] || continue
  [ "$(grep -cxF -- "$orc_p" "$orc_k")" = 1 ] || { bad "$orc_k: the 'Handoff files' line is missing, changed or there twice"; continue; }
  orc_a="$(grep -nxF -- "$orc_p" "$orc_k" | cut -d: -f1)"
  orc_b="$(grep -nE '^[0-9]+[a-z0-9]*\. .*(docs/handoffs/|`00-brief\.md`|`plan-notes\.md`)' "$orc_k" | head -1 | cut -d: -f1)"
  [ -n "$orc_b" ] || { bad "$orc_k: no numbered step names a handoff file, so the place of the 'Handoff files' line cannot be checked"; continue; }
  [ "$orc_a" -lt "$orc_b" ] || bad "$orc_k: the 'Handoff files' line comes after the first numbered step that names a handoff file (line $orc_b)"
done
# the host tool tables give the tool for that action
for orc_h in claude-code codex cursor; do
  orc_k="skills/agent-workflow/references/$orc_h-tools.md"; [ -f "$orc_k" ] || { bad "orchestrator: no $orc_k"; continue; }
  orc_r="$(grep -F '| write or change a handoff file (`agent-workflow` section 4, **Handoff files**) |' "$orc_k")"
  [ "$(printf '%s\n' "$orc_r" | grep -c .)" = 1 ] || { bad "$orc_k: no row (or two) for 'write or change a handoff file'"; continue; }
  printf '%s\n' "$orc_r" | grep -F 'one file per call' | grep -qF 'with a here-document or an inline script' || bad "$orc_k: the handoff-file row must say one file per call and never a here-document or an inline script"
done
grep -F 'write or change a handoff file' skills/agent-workflow/references/claude-code-tools.md 2>/dev/null | grep -F '`Write` for a new file, `Edit` for a change' | grep -qF 'never `Bash`' || bad "claude-code-tools.md: the handoff-file row must name Write and Edit, and never Bash"
# no text of the workflow or plan skills shows a shell write: a here-document, cat or tee into a file, sed -i, printf or
# echo sent into an .md file, or a one-line script (python3 -c, node -e, bun -e, perl -e, ruby -e)
orc_x="$(grep -rnE "cat >|(^|[^A-Za-z])tee (-a )?[^ ]*\.md|<<-? ?['\"]?[A-Za-z_]+|sed -i|(printf|echo) [^|]*>>? ?[^ ]*\.md|(python3?|node|bun|perl|ruby) -[ce] " skills/agent-workflow skills/plan-be skills/plan-fe skills/plan-mobile skills/plan-desktop skills/plan-design skills/plan-contract 2>/dev/null | cut -d: -f1,2 | tr '\n' ' ')"
[ -z "$orc_x" ] || bad "a workflow or plan skill shows a shell write (here-document, cat, tee, printf or echo into a file, sed -i, a one-line script): $orc_x"
# the rule reaches a session: with a plugin folder of 120, 172 and 250 characters, without and with a team: block, it
# is in part 2 only, both parts stay within the 10,000 characters Claude Code keeps, and sections 1 to 3 are in part 1
if command -v python3 >/dev/null 2>&1 && [ -f hooks/session-start.sh ] && [ -f "$orc_f" ]; then
  orc_t="$(cd "$(mktemp -d)" && pwd -P)"
  mkdir -p "$orc_t/w" "$orc_t/wt"
  printf 'repos:\n  backend: ./be\n' > "$orc_t/w/AGENTS.md"; printf 'repos:\n  backend: ./be\nteam:\n  a: [frontend]\n' > "$orc_t/wt/AGENTS.md"
  for orc_len in 120 172 250; do
    orc_n=$((orc_len - ${#orc_t} - 1)); [ "$orc_n" -ge 1 ] || orc_n=1
    orc_long="$orc_t/$(printf '%*s' "$orc_n" '' | tr ' ' 'p')"
    mkdir -p "$orc_long/hooks" "$orc_long/skills/agent-workflow" && cp hooks/session-start.sh "$orc_long/hooks/" && cp "$orc_f" "$orc_long/skills/agent-workflow/"
    for orc_w in w wt; do
      printf '{}\n' | CLAUDE_PROJECT_DIR="$orc_t/$orc_w" bash "$orc_long/hooks/session-start.sh" --part 1 > "$orc_t/p1" 2>/dev/null
      printf '{}\n' | CLAUDE_PROJECT_DIR="$orc_t/$orc_w" bash "$orc_long/hooks/session-start.sh" --part 2 > "$orc_t/p2" 2>/dev/null
      orc_y="$(python3 - "$orc_t/p1" "$orc_t/p2" "$orc_long" "$orc_w" 2>&1 <<'PY'
import json, sys
def ctx(p):
    s = open(p).read()
    return json.loads(s)["hookSpecificOutput"]["additionalContext"] if s.strip() else ""
a, b, root, team = ctx(sys.argv[1]), ctx(sys.argv[2]), sys.argv[3], " and a team: block" if sys.argv[4] == "wt" else ""
where = "with a plugin folder of %d characters%s" % (len(root), team)
mark = "- **Handoff files.** Write and change `00-brief.md`"
if not 0 < len(a) <= 10000 or not 0 < len(b) <= 10000: sys.exit("%s a part of the session rule is empty or over 10,000 characters (part 1: %d, part 2: %d)" % (where, len(a), len(b)))
if a.count(mark) + b.count(mark) != 1 or mark not in b: sys.exit("%s the 'Handoff files' rule is not in part 2 of the session rule exactly once" % where)
if "## 3. Sub-agents" not in a or "## 4. Rules that always apply" not in b: sys.exit("%s section 3 is not in part 1 or section 4 is not in part 2" % where)
PY
)" || bad "orchestrator: session-start.sh: $orc_y"
    done
    rm -f "$orc_long/hooks/session-start.sh" "$orc_long/skills/agent-workflow/SKILL.md"
    rmdir "$orc_long/hooks" "$orc_long/skills/agent-workflow" "$orc_long/skills" "$orc_long" 2>/dev/null
  done
  rm -f "$orc_t/w/AGENTS.md" "$orc_t/wt/AGENTS.md" "$orc_t/p1" "$orc_t/p2"
  rmdir "$orc_t/w" "$orc_t/wt" "$orc_t" 2>/dev/null
fi
# a scan that read nothing is not a pass (parallel.md section 4 step 6, the step that runs the scan on every feature)
orc_k=skills/agent-workflow/references/parallel.md
if [ ! -f "$orc_k" ]; then bad "orchestrator: no $orc_k"; else
  orc_6="$(grep -E '^6\. \*\*End\.\*\*' "$orc_k")"
  [ -n "$orc_6" ] || bad "parallel.md: section 4 has no step 6 (End)"
  for orc_w in 'tools/security-scan.sh <repo folder> --base' 'exit 3 from this scan or from `tools/db-security-scan.sh` means paths were named and none was read, which is not a pass' 'fix the paths, relative to the folder and one per argument, and run it again' 'report a scan that still reads nothing as `not run`, with its `SKIP` lines, never as clean'; do
    printf '%s\n' "$orc_6" | grep -qF -- "$orc_w" || bad "parallel.md section 4 step 6 lacks: $orc_w"
  done
  # the two scanners still give that exit code for named paths they did not read
  if [ -n "$orc_6" ] && [ -f tools/security-scan.sh ] && [ -f tools/db-security-scan.sh ]; then
    orc_t="$(cd "$(mktemp -d)" && pwd -P)"; printf 'export const a = 1\n' > "$orc_t/a.ts"
    SECURITY_SCAN_TOOLS=none bash tools/security-scan.sh "$orc_t" nope.ts >/dev/null 2>&1; [ $? = 3 ] || bad "orchestrator: tools/security-scan.sh no longer exits 3 for a named path it did not read (parallel.md step 6 rests on it)"
    bash tools/db-security-scan.sh "$orc_t" nope.ts >/dev/null 2>&1; [ $? = 3 ] || bad "orchestrator: tools/db-security-scan.sh no longer exits 3 for a named path it did not read (parallel.md step 6 rests on it)"
    SECURITY_SCAN_TOOLS=none bash tools/security-scan.sh "$orc_t" a.ts >/dev/null 2>&1; [ $? = 0 ] || bad "orchestrator: tools/security-scan.sh does not exit 0 for a clean file it read"
    rm -f "$orc_t/a.ts"; rmdir "$orc_t" 2>/dev/null
  fi
fi
# 3 one wording per rule
orc_has() { grep -qF -- "$2" "$1" 2>/dev/null || bad "orchestrator: $1 lacks '$2' ($3)"; }
orc_not() { if grep -qF -- "$2" "$1" 2>/dev/null; then bad "orchestrator: $1 says '$2' again ($3)"; fi; }
orc_a=skills/agent-workflow; orc_r=skills/review-standards
# shellcheck disable=SC2016
{
  # an `assumed:` item blocks its task and the dependants, in every place that names it
  orc_has "$orc_a/references/parallel.md" 'blocks that task, and the tasks that depend on it, until the user answers' 'the one rule for an assumed: item, section 4 step 5'
  orc_not "$orc_a/references/parallel.md" 'stops the run' 'section 8 must point to section 4 step 5 for an assumed: item'
  orc_has "$orc_a/references/parallel.md" '§4 step 5 has the rule' 'section 8 points to the rule for an assumed: item'
  orc_has "$orc_a/references/pipeline.md" 'it blocks that task, not the others: `parallel.md` section 4 step 5' 'section 6 words the assumed: stop as parallel.md does'
  # the fix-round cap is stated once, in section 4b, and the other four places point to it
  orc_has "$orc_a/SKILL.md" '1 fix round (a coding task that ran on `sonnet` gets one more, on `opus`: `references/models.md` §2); if violations remain, stop and show them.' 'the one fix-round cap'
  orc_has "$orc_a/references/parallel.md" '`agent-workflow` §4b has the cap' 'the stop rule points to the fix-round cap'
  orc_not "$orc_a/references/parallel.md" 'Two failed fix rounds on one task: stop' 'a second wording of the fix-round cap'
  orc_has "$orc_a/references/models.md" 'the cap is in `agent-workflow` §4b' 'the step up points to the fix-round cap'
  orc_not "$orc_a/references/models.md" 'fails twice' 'a second wording of the fix-round cap'
  orc_has "$orc_a/references/pipeline.md" '`agent-workflow` section 4b' 'section 6 points to the fix-round cap'
  orc_has "$orc_r/SKILL.md" 'after the rounds `agent-workflow` §4b allows' 'the fix loop points to the fix-round cap'
  # per-task caps: the plan skill owns them; the agents and the plan review point there and repeat no number
  orc_has skills/plan-be/SKILL.md 'Caps per task (this line is the owner; `backend.md` and `review-standards` point here):' 'owner of the backend caps'
  orc_has skills/plan-fe/SKILL.md 'Caps per task (this line is the owner; `frontend.md` and `review-standards` point here):' 'owner of the frontend caps'
  orc_has agents-src/backend.md 'Caps: those of `/plan-be` step 7 (the plan names the exceptions it allows).' 'the backend agent points to the caps'
  orc_has agents-src/frontend.md 'Caps: those of `/plan-fe` step 10 (the plan names the exceptions it allows).' 'the frontend agent points to the caps'
  orc_has "$orc_r/modes/plan.md" 'The owner is the `Caps per task` line of `/plan-be` step 7 (backend) or `/plan-fe` step 10 (frontend)' 'check 7 points to the caps'
  for orc_w in '6 new files' '12 new files' '3 existing files modified' '4 existing files modified'; do
    for orc_x in agents-src/backend.md agents-src/frontend.md "$orc_r/modes/plan.md"; do orc_not "$orc_x" "$orc_w" 'a cap number outside its plan skill'; done
  done
  grep -q '^7\. Write .*Caps per task (this line is the owner' skills/plan-be/SKILL.md || bad "orchestrator: the Caps per task line of plan-be is no longer in step 7, which backend.md and plan review check 7 name"
  grep -q '^10\. Write .*Caps per task (this line is the owner' skills/plan-fe/SKILL.md || bad "orchestrator: the Caps per task line of plan-fe is no longer in step 10, which frontend.md and plan review check 7 name"
  # a sec-scan: allow reason that does not hold is a fix in both reviews
  orc_has "$orc_r/modes/security.md" 'a `sec-scan: allow` reason that does not hold on such a line; `decision`' 'same bucket as code.md step 4'
  orc_not "$orc_r/modes/security.md" 'an accepted-risk reason that does not hold' 'it made a failed sec-scan: allow reason a decision'
  # the pipeline sentence of the handoff review carries the conditions of pipeline.md section 1
  orc_has "$orc_r/modes/handoff.md" '(no `team:` block, not Arnfar platform mode), do not ask for approval here' 'when the pipeline setting is ignored'
  # the done file of a frontend and a mobile task has the section the dispatch loop reads
  for orc_x in agents-src/frontend.md agents-src/mobile.md agents-src/desktop.md agents-src/backend.md; do
    orc_has "$orc_x" '## Contract change request' 'parallel.md section 4 step 2 reads it'
  done
  for orc_x in agents-src/frontend.md agents-src/mobile.md; do orc_has "$orc_x" 'write a `Contract change request` in the done file' 'when the section is filled'; done
  # backend.md sends the Accepted: line of a deviation to parallel.md section 4, which now says who accepts it
  orc_has "$orc_a/references/parallel.md" 'A `Deviations from contract` line of a done file is the user'"'"'s decision' 'backend.md points here'
  # plan review: plan-design.md is in its list, and the two handoff plans need four header fields
  orc_has "$orc_r/modes/plan.md" '`plan-contract.md` or `plan-design.md` before' 'plan-design step 3 runs this mode'
  orc_has "$orc_r/modes/plan.md" 'needs only `Project`, `Resolved stack`, `Skills loaded` and `Version gaps`' 'the header plan-contract step 7 and plan-design step 2 write'
  for orc_x in skills/plan-contract/SKILL.md skills/plan-design/SKILL.md; do
    orc_has "$orc_x" 'with the header fields `Project`, `Resolved stack`, `Skills loaded`, `Version gaps`' 'the header check 1 of plan review allows'
    orc_has "$orc_x" '(lane C only; lanes A and B: never)' 'arnfar-platform: lane B uses neither'
    orc_not "$orc_x" 'light form' 'this skill has no light form'
  done
  orc_not "$orc_r/SKILL.md" 'means this rule' 'speed rule 3 pointed at words no mode has'
  # add-role.md: three entries, three ways back
  orc_has skills/plan-contract/SKILL.md 'skills/plan-desktop/references/add-role.md' 'the third entry to add-role.md'
  orc_has skills/plan-desktop/references/add-role.md 'Three places send you here: `/plan-desktop` step 1, `/plan-contract` step 3b and `agent-workflow` section 1.' 'entries'
  [ "$(grep -c '`/plan-contract` step 3b' skills/plan-desktop/references/add-role.md 2>/dev/null)" = 2 ] || bad "orchestrator: add-role.md must name /plan-contract step 3b as an entry and as a place to go back to"
  orc_has skills/plan-desktop/references/new-profile.md '`/plan-contract` step 3b, or `agent-workflow` section 1' 'the way back'
  # the Grill of plan-be: one order in the skill and in its reference
  orc_not skills/plan-be/SKILL.md 'before you write any task' 'own-brief.md shows the questions with the draft plan'
  orc_has skills/plan-be/references/own-brief.md 'Show the Grill questions and the draft plan in the same message' 'the order step 5a follows'
  # one form of the Resolved stack for an Expo role
  orc_not agent-refs/designer-mobile.md 'web fields above' 'the form is in designer-resolved-stack.md'
  orc_not agent-refs/designer-mobile.md 'wherever this file says' 'the web wording is in designer.md'
  orc_has agent-refs/designer-mobile.md '`designer-resolved-stack.md`' 'pointer to the one form'
  orc_has agent-refs/designer-resolved-stack.md 'expo-router <version>' 'the Expo values'
  orc_has agent-refs/designer-resolved-stack.md '     platforms: <web, iOS, Android' 'the Expo values'
  # parallel.md is read at approval: it holds no step for before it and names no order that section 3 does not state
  orc_not "$orc_a/references/parallel.md" 'before approval' 'the file is read when the first plan is approved'
  orc_not "$orc_a/references/parallel.md" 'fixed order' 'agent-workflow section 3 states no such order'
  # a scan that ended in exit 2 printed no report: step 6 says it is not run, next to the exit 3 rule
  orc_has "$orc_a/references/parallel.md" 'exit 2 from either scan is a bad call, with one line on standard error and no report: nothing was checked' 'step 6, beside exit 3'
  # no coding agent adds a package the task does not list: the scan sees a new dependency only after the manifest changed
  for orc_x in agents-src/backend.md agents-src/database.md; do orc_has "$orc_x" 'Add or upgrade a package only when the task'"'"'s `files:` lists `package.json`; any other missing package is an `Open questions` item, never an install.' 'the dependency rule the other coding agents have'; done
  orc_has agents-src/frontend.md 'Add a dependency only when the task'"'"'s `touch:` names it' 'the dependency rule'
  orc_has agents-src/mobile.md 'Do not add or upgrade a package unless the task'"'"'s `files:` lists `package.json`' 'the dependency rule'
  orc_has agents-src/desktop.md 'Do not add or upgrade a crate or a package unless the task'"'"'s `files:` lists `Cargo.toml` or `package.json`' 'the dependency rule'
  # models.md: the table of the hook says what section 1 says about a named model
  orc_has "$orc_a/references/models.md" '| any `model` or none, and `models.<stage>` names a model | sets the named model' 'section 4 against section 1'
  orc_has "$orc_a/references/models.md" 'and `models.<stage>` names no model | nothing: it never lowers a model here' 'section 4 against section 1'
  # 4 review once: section 4b has one `code` bullet, and it says once per feature, the scope, the skip and the risk mark
  orc_4="$(awk '/^## 4b\. /{f=1;next} /^## /{f=0} f' "$orc_a/SKILL.md" 2>/dev/null)"
  orc_c="$(printf '%s\n' "$orc_4" | grep '^- `code`: ')"
  [ "$(printf '%s\n' "$orc_c" | grep -c .)" = 1 ] || bad "orchestrator: section 4b of $orc_a/SKILL.md must have exactly one bullet that starts with '- \`code\`: ' (the one rule for when the code review gate runs)"
  for orc_w in '- `code`: once per feature, after its last task and the full `verify:`' 'one reviewer per touched role over every file the feature changed' '(skipped only when it changes 3 files or fewer in total and no task has `review: yes`)' 'No review runs after a single task: `review: yes` marks a risk task, reviewed first.'; do
    case "$orc_c" in *"$orc_w"*) ;; *) bad "orchestrator: the code bullet of section 4b of $orc_a/SKILL.md lacks '$orc_w' (the code review runs once per feature)";; esac
  done
  # the gates beside it fire when they fired before: the security review still reads the reason of a `review: yes` task
  printf '%s\n' "$orc_4" | grep '^- `security`: once per feature, in the same step as the `code` review (alone when that is skipped)' | grep -qF 'when a task'"'"'s `review: yes` reason is money, permission, auth or tenant' || bad "orchestrator: the security bullet of section 4b of $orc_a/SKILL.md no longer runs once per feature, in the step of the code review, when a task's review: yes reason is money, permission, auth or tenant"
  # one extra code review after a large fix round, at most once per feature (stated here, and the mode points here)
  printf '%s\n' "$orc_4" | grep -qF 'A fix round that changes more than 4 production files, or a file outside the plans'"'"' `files:`, gets `/review-standards code` once more over the files it changed, at most once per feature.' || bad "orchestrator: section 4b of $orc_a/SKILL.md lacks the rule for a large fix round (more than 4 production files, or a file outside the plans' files:, one more code review, at most once per feature)"
  orc_has "$orc_r/modes/code.md" '`agent-workflow` §4b has the cap, and the one more `code` review that a large fix round gets, at most once per feature' 'step 5 points to section 4b'
  # the mode: a gate once per feature, one scope, the risk mark, a review of one task only on request
  orc_c="$(grep '^As a gate this mode runs once per feature, as the final review' "$orc_r/modes/code.md" 2>/dev/null)"
  [ -n "$orc_c" ] || bad "orchestrator: $orc_r/modes/code.md no longer opens with 'As a gate this mode runs once per feature, as the final review'"
  for orc_w in 'after the last task of every plan of the feature, after the full `verify:` and the security scan' 'No code review runs after a single task.' 'Its scope is every file the feature changed since its plans were approved.' 'One reviewer per touched role, all launched in one message together with the `security` and `ux` reviewers when `agent-workflow` §4b calls for them' 'more than 30 files gets one reviewer per group of at most 30 files, split on task boundaries, with the `review: yes` tasks in the first group' '`review: yes` marks a risk task and launches no reviewer' 'On request only: `/review-standards code <feature> "<task title>"` reviews one task when the user asks for it during a run' 'the final review then leaves out the files it covered that have not changed since, and names them'; do
    case "$orc_c" in *"$orc_w"*) ;; *) bad "orchestrator: the scope paragraph of $orc_r/modes/code.md lacks '$orc_w'";; esac
  done
  # run-plan.md section 3, the owner of how the reviews run after approval
  orc_c="$(awk '/^## 3\. Reviews/{f=1;next} /^## /{f=0} f' "$orc_a/references/run-plan.md" 2>/dev/null)"
  for orc_w in '- **No review after a single task.**' '`review: yes` marks a risk task and launches no reviewer.' '- **One code review per feature.**' 'run the final review, `/review-standards code <feature>`, once over every file the feature changed (every plan, every part)' 'one reviewer per touched role, all launched in one message, together with the `security` and `ux` reviewers when `agent-workflow` section 4b calls for them' '- **Risk tasks first.** The brief of each code reviewer lists the `review: yes` tasks of its role first, each with its reason and its `files:`' 'more than 30 files gets one reviewer per group of at most 30 files, split on task boundaries, with the `review: yes` tasks in the first group' '- **Skip.** Skip the final code review only when the feature changes 3 files or fewer in total and no task says `review: yes`' 'a `security` or `ux` review that `agent-workflow` section 4b calls for still runs, alone' '- **A task review, on request only.** When the user asks for one during a run' 'The final review then leaves out the files that review covered and that have not changed since, and names them.'; do
    case "$orc_c" in *"$orc_w"*) ;; *) bad "orchestrator: section 3 of $orc_a/references/run-plan.md lacks '$orc_w' (one code review per feature)";; esac
  done
  # one scope for the final review, in the three files that state it
  for orc_x in "$orc_a/SKILL.md" "$orc_r/modes/code.md" "$orc_a/references/run-plan.md"; do orc_has "$orc_x" 'every file the feature changed' 'the one scope of the final code review'; done
  for orc_w in 'no earlier `review: yes` pass covered' 'once over the whole plan' 'either one task (`task` argument or the orchestrator names it'; do
    for orc_x in "$orc_a/SKILL.md" "$orc_r/modes/code.md" "$orc_a/references/run-plan.md" "$orc_a/references/parallel.md"; do orc_not "$orc_x" "$orc_w" 'a second scope for the code review'; done
  done
  # the dispatch loop: done without a review, no reviewer on a report, the one review at the end
  orc_k="$orc_a/references/parallel.md"
  orc_has "$orc_k" 'A task is **done** when its agent reported, its `verify:` passed, and its own `## Task N` section of the done file has no `Contract change request` or `Schema change request` other than `none` that is still `Accepted: no`' 'section 4 step 2: done does not wait for a review'
  orc_has "$orc_k" '2b. **No review after a task.** The loop launches no reviewer for a single task, waits for none and counts none: `review: yes` marks a risk task for the one code review of step 6.' 'section 4 step 2b'
  grep -E '^2b\. ' "$orc_k" 2>/dev/null | grep -F 'Only when the user asks for a task review during the run' | grep -qF -- '--reviewing <id>' || bad "orchestrator: step 2b of $orc_k must keep plan-graph.mjs --reviewing <id> for a task review the user asks for, and for nothing else"
  grep -E '^4\. \*\*On each report\*\*' "$orc_k" 2>/dev/null | grep -qiE 'reviewer|review: yes|review gate' && bad "orchestrator: step 4 of $orc_k (On each report) names a reviewer or a review gate again: no review is launched on the report of a task"
  orc_6="$(grep -E '^6\. \*\*End\.\*\*' "$orc_k" 2>/dev/null)"
  for orc_w in 'then run the final `/review-standards code <feature>`, the one code review of the feature, over every file it changed' 'one reviewer per touched role, all launched in one message' 'together with the `security` and `ux` reviewers when `agent-workflow` §4b calls for them' '`run-plan.md` section 3 has the rest' 'No plan command and no task has a code review of its own.' 'a role is not verified again when exactly one writer worked in its repo for the whole run, that writer'"'"'s last report shows the full `verify:` passed, and no file of the repo changed after that report'; do
    case "$orc_6" in *"$orc_w"*) ;; *) bad "orchestrator: $orc_k section 4 step 6 lacks '$orc_w'";; esac
  done
  # the end verify still runs first for every other role, the scan after it and the review last
  case "$orc_6" in *'run every touched role'"'"'s full `verify:`'*'tools/security-scan.sh <repo folder> --base'*'then run the final `/review-standards code <feature>`'*) ;; *) bad "orchestrator: $orc_k section 4 step 6 no longer runs the full verify, then the security scan, then the final code review, in that order";; esac
  # the database scan for the brief of the review runs once per backend repo
  orc_has "$orc_a/references/run-plan.md" 'therefore runs once per backend repo on your side, never once per task' 'section 3, the database scan'
  orc_has "$orc_r/modes/code.md" 'run by the orchestrator once per backend repo for this review' 'step 3, the database scan'
  # the other files that name the gate say the same
  orc_has "$orc_a/references/pipeline.md" 'Code review runs once over the feature, after its last task' 'section 5'
  orc_has "$orc_a/references/pipeline.md" 'no review runs after a single task' 'section 5'
  orc_has skills/parallel-sessions/SKILL.md '3. No review here: `review: yes` marks a risk task for the one code review at the end' 'section 5 step 3'
  orc_has skills/work-board/references/worktree.md 'code, once over the work and never per task' 'Accept'
  orc_has "$orc_r/SKILL.md" 'No `code` review is launched after a single task' 'speed rule 5'
  orc_has skills/skill-lessons/SKILL.md 'once after the fix round of a review (the code review of the feature, or a review of one task the user asked for)' 'when lessons are written'
  # Arnfar platform mode: no review after a single task there either; only the sign-off review has a candidate id
  orc_has skills/arnfar-platform/SKILL.md '- **Reviews.** No review runs after a single task: `review: yes` only marks a risk task' 'section 4, lane C'
  orc_has skills/arnfar-platform/SKILL.md 'is the sign-off review of `sdlc.md` §3 (no review runs after a single task: §4)' 'section 6'
  orc_has hooks/session-start.sh 'makes the sign-off review an independent Opus review on a candidate id' 'the platform notice'
  orc_not hooks/session-start.sh 'makes every review an independent Opus review' 'only the sign-off review has a candidate id (arnfar-platform section 6)'
  # no skill, agent source or hook states the rule before 0.19.0: a code review after each task whose review is yes,
  # a review gate of one task that the loop waits for, a board state "in review", a final review that leaves out
  # what such a review covered. (The six frozen files are read as they are; none holds one of these wordings.)
  orc_x="$(grep -rnIiE -- 'after each task (whose|with) `?review|after each `review: yes` task|`review: yes` (gate|pass)|review: yes` task gets|do not wait for a review|once over the whole plan|makes every review an independent|in review, blocked|which tasks have a review gate|its review is known to have passed|run the task.s `review|"after the last task" review of each plan command' skills agents-src agent-refs hooks 2>/dev/null | cut -d: -f1,2 | tr '\n' ' ')"
  [ -z "$orc_x" ] || bad "orchestrator: a skill, agent source or hook states the rule before 0.19.0 again (a code review after a task whose review is yes, or a review that a single task waits for): $orc_x"
}
unset -f orc_has orc_not
unset orc_f orc_c orc_n orc_4 orc_w orc_p orc_s orc_k orc_a orc_b orc_h orc_r orc_x orc_t orc_len orc_long orc_y orc_6
