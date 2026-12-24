# shellcheck shell=bash
# plan-skills: the plan skills stay short, stop early, keep their step numbers, and name every reference they send to
ps_aw='<plugin-root>/skills/agent-workflow/references'
ps_pointer='With `pipeline:` other than `each` in `AGENTS.md`, read `<plugin-root>/skills/agent-workflow/references/pipeline.md` before this step: it says which of the stops and questions merge.'
for ps_s in plan-be plan-fe plan-mobile plan-contract; do
  ps_f="skills/$ps_s/SKILL.md"
  [ -f "$ps_f" ] || { bad "no $ps_f"; continue; }
  # size: under 20,000 bytes, so the stop step is inside what a host keeps after a context summary
  # (tools/checks/headroom.sh reads this limit and prints a WARN line above 95 percent of it)
  [ "$(wc -c < "$ps_f" | tr -d ' ')" -lt 20000 ] || bad "$ps_f is 20,000 bytes or more"
  # the pipeline pointer, word for word, once
  [ "$(grep -cF -- "$ps_pointer" "$ps_f")" = 1 ] || bad "$ps_f: the pipeline pointer sentence is missing or changed"
  # models.md and parallel.md are named by full path (a bare references/ path resolves into the wrong skill folder)
  grep -oE '[^ `(]*references/(models|parallel|run-plan|pipeline)\.md' "$ps_f" | grep -vF "$ps_aw/" | grep -q . && bad "$ps_f: bare references/ path to a file of agent-workflow"
  # every reference file of the skill is named in its SKILL.md
  for ps_r in "skills/$ps_s"/references/*.md; do
    [ -f "$ps_r" ] || continue
    grep -qF "references/${ps_r##*/}" "$ps_f" || bad "$ps_f does not name ${ps_r##*/}"
  done
  # no anecdote
  grep -qiE 'dental run|dry run|dry-run' "$ps_f" && bad "$ps_f: anecdote text (dental run, dry run)"
done
# the stop gate: a Hard rule paragraph right after step 1, ending inside the first 2,000 characters
for ps_s in plan-be plan-fe plan-mobile; do
  ps_f="skills/$ps_s/SKILL.md"; [ -f "$ps_f" ] || continue
  ps_end="$(awk '{n+=length($0)+1} /^\*\*Hard rule\.\*\*/{print n; exit}' "$ps_f")"
  [ -n "$ps_end" ] && [ "$ps_end" -le 2000 ] || bad "$ps_f: the Hard rule paragraph does not end inside the first 2,000 characters (ends at ${ps_end:-none})"
  awk '/^1\. /{s=NR} /^\*\*Hard rule\.\*\*/{h=NR} /^2\. /{t=NR} END{exit !(s && h>s && t>h)}' "$ps_f" || bad "$ps_f: the Hard rule is not between step 1 and step 2"
  ps_h="$(grep -F '**Hard rule.**' "$ps_f")"
  for ps_w in 'run the plan review' 'stop and end the turn' 'no application code' 'launch no agent' 'approves the plan in a later message'; do
    case "$ps_h" in *"$ps_w"*) ;; *) bad "$ps_f: the Hard rule lacks: $ps_w";; esac
  done
  # the full stop step is still the last step, and what runs after approval is in run-plan.md
  grep -qE '^[0-9]+\. Run `/review-standards plan` on .*stop' "$ps_f" || bad "$ps_f: the stop step is gone"
  grep -qF "$ps_aw/run-plan.md" "$ps_f" && grep -qF "$ps_aw/parallel.md" "$ps_f" || bad "$ps_f does not send to run-plan.md and parallel.md after approval"
  grep -qF 'Read the plan task by task' "$ps_f" && bad "$ps_f still carries the after-approval text (it lives in run-plan.md)"
  # rule ids in the task template
  grep -E '^  tests: ' "$ps_f" | grep -qF 'covers: R2, R5' || bad "$ps_f: the tests: line of the task template lacks covers: R2, R5"
done
# step numbers other files cite are still there (a merged line such as "4d, 4e." counts for both)
ps_steps() { ps_f="skills/$1/SKILL.md"; shift; [ -f "$ps_f" ] || return 0
  for ps_n in "$@"; do grep -qE "^([0-9a-z]+, )*${ps_n}[.,] " "$ps_f" || bad "$ps_f: step $ps_n is missing"; done; }
ps_steps plan-be 1 2 3 4 5 5a0 5a 6 6a 7 8
ps_steps plan-fe 1 2 3 3b 4 4a 4b 4c 4d 4e 5 6 7 8 8a 9 9a 10 11
ps_steps plan-mobile 1 2 3 3b 4 4a 4b 4c 5 6 7 7a 7b 8 9
ps_steps plan-contract 1 2 3 3a 3a2 3a3 3a4 3b 3c 4 5 6 7 8 9
# run-plan.md: the three parts and every plan kind
ps_rp=skills/agent-workflow/references/run-plan.md
if [ ! -f "$ps_rp" ]; then bad "no $ps_rp"; else
  # (section 3 is checked rule by rule in tools/checks/orchestrator.sh, part 4: one code review per feature)
  for ps_w in '## 1. Launch' '## 2. Read the plan task by task' '## 3. Reviews' '`plan-be`' '`plan-fe`' '`plan-mobile`' '`plan-desktop`' 'Never switch from `sub-agent` to inline after approval' 'Never review a task whose `verify:` failed' 'resumes the agent that wrote the file' 'The user decides about committing.'; do
    grep -qF -- "$ps_w" "$ps_rp" || bad "run-plan.md lacks: $ps_w"
  done
  grep -oE '[^ `(]*references/(models|parallel|pipeline)\.md' "$ps_rp" | grep -vF "$ps_aw/" | grep -q . && bad "run-plan.md: bare references/ path"
fi
# the reference files hold what the skills send to
ps_has() { ps_f="$1"; shift; [ -f "$ps_f" ] || { bad "no $ps_f"; return 0; }
  for ps_w in "$@"; do grep -qF -- "$ps_w" "$ps_f" || bad "$ps_f lacks: $ps_w"; done; }
ps_has skills/plan-be/references/large-plans.md '## 1. Size and parts' '## 2. Real-database run' '## 3. Worktrees' '## 4. Single-writer runs' 'Part: 2 of N' 'plan-fe-part2.md' 'database: in this task' 'ends in `_test`'
ps_has skills/plan-contract/references/ui-constraints.md '3a2. Motion level' '3a3. Effects and pictures' '3a4. Override note' '4d. Motion level' '4e. Effects and pictures'
ps_has skills/plan-fe/references/wiring-and-backend.md '## 1. ' '## 2. Wiring task' '## 3. Backend check' 'Wiring + build' 'Migrations to run' 'same|differs' 'A plan with more than one screen ends with one task titled `Wiring + build`' 'the `Wiring + build` task also does the Backend check, and a plan without one ends with a task titled `Backend check`'
ps_has skills/plan-fe/references/no-design.md '4a. UX' '4b. Visual' 'ux-heuristics' 'ui-design'
ps_has skills/plan-be/SKILL.md 'plan-be/references/large-plans.md` before' 'section 2 of `<plugin-root>/skills/plan-be/references/large-plans.md`' 'section 3 of' 'section 4 of' 'only when its row does not settle it'
ps_has skills/plan-fe/SKILL.md 'plan-be/references/large-plans.md' 'plan-contract/references/ui-constraints.md' 'only when its row does not settle it'
# text that only some runs need lives in a reference file: the skill names the file with the condition for reading
# it, the file holds the text, and the text is not in both places
ps_has skills/plan-be/references/merge-tasks.md 'step 7 of `plan-be` or step 10 of `plan-fe`' 'merge two or three adjacent tasks into one when all of these hold' 'request or response shape for a client' 'has a migration or touches money, permission or security logic' 'none of them adds or changes a screen' 'has `review: yes`, is the first shared task, a spike, a gate or a device or manual test' 'each has at most 6 files' 'one `verify:` run can check the merged `done-when`' 'differ by at most one skill' 'Title the merged task `A + B`' 'name the reason in `plan-notes.md`'
ps_has skills/plan-be/references/own-brief.md '## 1. Minimal brief (step 5)' '## 2. Grill (step 5a' 'frontmatter `status: draft`' 'Show the Grill questions and the draft plan in the same message' 'API-shape items (a) to (e)' 'takes the next id'
ps_has skills/plan-fe/references/own-brief.md '## 1. The brief and its Project type block' '## 2. Grill (step 8a' 'frontmatter `status: draft`' 'checked with `test -d`' 'Ask only about what the screen itself decides' 'skip the API-shape items (a) to (e)' 'Rule: Lao body text 16 px or more' 'that one included, takes the next id' 'write `Grill: skipped` as the last line of `Constraints`'
ps_has skills/plan-be/SKILL.md 'when two or more adjacent tasks have `review: no`, read `<plugin-root>/skills/plan-be/references/merge-tasks.md`' 'create a minimal one as section 1 of `<plugin-root>/skills/plan-be/references/own-brief.md`' 'also follow section 2 of `<plugin-root>/skills/plan-be/references/own-brief.md`' 'has no `Grill:` line' 'write `Grill: skipped` as the last line of `Constraints`'
ps_has skills/plan-fe/SKILL.md 'when two or more adjacent tasks add or change no screen, read `<plugin-root>/skills/plan-be/references/merge-tasks.md`' 'create a minimal one as section 1 of `<plugin-root>/skills/plan-fe/references/own-brief.md`' 'in the full flow, fill it as section 1 of `<plugin-root>/skills/plan-fe/references/own-brief.md`' 'has no `Grill:` line: read section 2 of `<plugin-root>/skills/plan-fe/references/own-brief.md`' 'read sections 2 and 3 of `<plugin-root>/skills/plan-fe/references/wiring-and-backend.md`' 'In light mode do not ask and write no file'
for ps_s in plan-be plan-fe; do
  for ps_w in 'merge two or three adjacent tasks' 'frontmatter `status: draft`' 'Lao body text' 'Show the Grill questions and the draft plan'; do
    grep -qF -- "$ps_w" "skills/$ps_s/SKILL.md" && bad "skills/$ps_s/SKILL.md holds text again that lives in a reference file ($ps_w): keep it in one place"
  done
done
# plan-contract: rule ids, desktop role, Figma node saved by the orchestrator, resume for a fix round, no full read of the contract skills
ps_has skills/plan-contract/SKILL.md 'Rule: R1' 'covers: R2, R5' 'src-tauri/tauri.conf.json' '/plan-desktop' 'docs/handoffs/<feature>/reference/' 'resuming the agent that wrote the file' 'Resolve the paths of `backend-request-response` and `backend-error-validation`' 'plan-contract/references/delta.md' 'plan-contract/references/ui-constraints.md'
grep -qF 're-launching the writing agent' skills/plan-contract/SKILL.md && bad "plan-contract: a fix round still re-launches the writing agent"
grep -qF 'Read in full: `backend-request-response`' skills/plan-contract/SKILL.md && bad "plan-contract still reads the contract skills in full"
# `review: yes` (0.19.0): each plan skill has one owner sentence for its list of reasons, the `review:` line of its
# task template. The list is narrow: money, a permission, auth or tenant check, a migration that cannot be undone or
# that changes a table with data, and for desktop the security list. A reason that was dropped (a migration that only
# adds a new table or a reversible column, a destructive action, shared code, a shared helper, a shared domain
# model, a library the repo does not have) is in no owner sentence, and no other sentence of the skill gives a
# task `review: yes` by itself. The line also says what `yes` does now: it marks a risk task and launches no review.
ps_rv() { ps_f="skills/$1/SKILL.md"; [ -f "$ps_f" ] || { bad "no $ps_f"; return 0; }
  ps_h="$(grep -E '^  review: <' "$ps_f")"
  [ "$(printf '%s\n' "$ps_h" | grep -c .)" = 1 ] || { bad "$ps_f: the task template must have exactly one 'review:' line (the owner of the review: yes list)"; return 0; }
  [ "$(grep -cF '(this line is the owner of the list)' "$ps_f")" = 1 ] || bad "$ps_f: '(this line is the owner of the list)' must be there once, in the review: line of the task template"
  # shellcheck disable=SC2016
  for ps_w in "$2" '(this line is the owner of the list)' '`yes` marks a risk task: it launches no review, and the one code review of the feature reads its files first' '(`<plugin-root>/skills/agent-workflow/references/run-plan.md` section 3)'; do
    case "$ps_h" in *"$ps_w"*) ;; *) bad "$ps_f: the review: line of the task template lacks: $ps_w";; esac
  done
  ps_w="$(printf '%s\n' "$ps_h" | grep -oiE 'new table|reversible column|destructive|shared|shares|helper|domain model|library|rewrites code|by default; yes for' | sort -u | tr '\n' ',')"
  [ -z "$ps_w" ] || bad "$ps_f: the review: line of the task template names a reason that is no review: yes reason since 0.19.0 (${ps_w%,})"
}
# shellcheck disable=SC2016
{
  ps_rv plan-be 'no by default; `yes (<reason>)` only for money logic or a calculation, a permission, auth or tenant check, and a migration that is not reversible or that changes a table that already holds data'
  ps_rv plan-fe 'no by default; `yes (<reason>)` only for money shown or calculated, permission-dependent actions, and auth or logout'
  ps_rv plan-mobile 'no by default; `yes (<reason>)` only for money shown or calculated, permission-dependent actions, and auth or logout'
  ps_rv plan-desktop 'no by default; `yes (<reason>)` only for money shown or calculated, permission-dependent actions, auth or logout, and every task of the security list'
}
unset -f ps_rv
# the sentences that gave `review: yes` for a dropped reason keep their structure and no longer set the value
grep -F 'Never plan a library the repo does not have' skills/plan-fe/SKILL.md | grep -qF 'then it is its own task, with the reason it stays apart in `plan-notes.md`' || bad "skills/plan-fe/SKILL.md: a library the repo does not have must still be its own task, with the reason in plan-notes.md"
grep -F 'library the repo does not have' skills/plan-fe/SKILL.md | grep -qF 'review: yes' && bad "skills/plan-fe/SKILL.md: a library the repo does not have gets review: yes again (it is no review: yes reason; the review: line of the task template owns the list)"
grep -qF 'a domain model used by more than one slice, or one that holds a `review: yes` reason (the `review:` line of the format below)' skills/plan-be/SKILL.md || bad "skills/plan-be/SKILL.md: the separate task for a domain model must point to the review: line for its review: yes reasons, not name its own"
grep -qF 'A finished task the change re-opens becomes a new task; its `review:` value follows the list of its plan skill.' skills/plan-contract/references/delta.md || bad "skills/plan-contract/references/delta.md: a re-opened task must take its review: value from the list of its plan skill (re-opening is no review: yes reason by itself)"
# the desktop security list is unchanged and still the list plan review reads
grep -qF 'every task of the security list of `/plan-desktop` step 8 has `review: yes` and `model: opus`' skills/review-standards/modes/plan.md || bad "skills/review-standards/modes/plan.md: the desktop plan check no longer asks review: yes and model: opus of every task of the security list"
# plan review check 13 and models.md name no reason of their own: the plan skills own the list
grep '^13\. Model:' skills/review-standards/modes/plan.md | grep -qF 'a coding task with `review: yes` is `opus`, because every reason its plan skill accepts for `review: yes` is in the right-hand column of that table' || bad "skills/review-standards/modes/plan.md: check 13 must say that a review: yes task is opus because every reason its plan skill accepts is in the right-hand column of the models table"
grep '^13\. Model:' skills/review-standards/modes/plan.md | grep -qiE 'shared code|a state change with rules|a lock, ' && bad "skills/review-standards/modes/plan.md: check 13 lists review: yes reasons of its own again (shared code, a lock): the review: line of each plan skill owns the list"
grep -qF '**`review: yes` and `opus` go together.** A coding task whose `review:` is yes for one of the reasons in the right-hand column is `opus`.' skills/agent-workflow/references/models.md || bad "skills/agent-workflow/references/models.md: the rule 'review: yes and opus go together' is gone or reworded (plan review check 13 rests on it)"
# the example reference path of the plan-fe template exists
grep -qF 'references/bootstrap.md' skills/plan-fe/SKILL.md && bad "plan-fe names references/bootstrap.md, which does not exist"
unset ps_aw ps_pointer ps_s ps_f ps_r ps_end ps_h ps_w ps_n ps_rp
