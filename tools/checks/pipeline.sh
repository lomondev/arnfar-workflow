# shellcheck shell=bash
# pipeline: the pipeline setting file states the setting, its limits and its stops; the rules of approve: auto are in pipeline-auto.md, read only for that value;
# plan-graph forecasts on a reviewed draft but starts nothing on it
pl=skills/agent-workflow/references/pipeline.md
if [ ! -f "$pl" ]; then bad "no $pl"; else
  [ "$(wc -c < "$pl" | tr -d ' ')" -le 6800 ] || bad "pipeline.md is over 6,800 characters"
  grep -qF 'pipeline: { approve: each | once | auto }' "$pl" || bad "pipeline.md does not give the setting line"
  for h in '## 1. The setting' '## 2. `once`' '## 3. `auto`' '## 4. What no value covers' '## 5. Gates' '## 6. Stops that are never merged or skipped'; do
    grep -qF "$h" "$pl" || bad "pipeline.md: missing section $h"
  done
  for w in 'feature name' 'Domain' 'Direction' 'prototype gate' 'Grill' 'Data facts' 'plan-desktop' 'plan-graph.mjs <handoff folder> --waves' 'reviewed: pass' 'team:' 'Arnfar platform mode' 'light mode' 'section 4b'; do
    grep -qF -- "$w" "$pl" || bad "pipeline.md does not name: $w"
  done
  # the list no value covers
  nv="$(awk '/^## 4\./{f=1;next} /^## /{f=0} f' "$pl")"
  for w in commit push tag deploy signing release 'shared database' 'Contract change request' 'irreversible schema change' 'native package' worktrees 'permission rules'; do
    printf '%s\n' "$nv" | grep -qF -- "$w" || bad "pipeline.md section 4 does not keep the user's yes for: $w"
  done
  # section 3 is one pointer: the rules of auto are stated once, in pipeline-auto.md, and are read only when approve is auto
  pl_p="$(awk '/^## 3\./{f=1;next} /^## /{f=0} f' "$pl" | grep .)"
  [ "$(printf '%s\n' "$pl_p" | grep -c .)" = 1 ] || bad "pipeline.md section 3 is not one pointer sentence (the rules of auto live in pipeline-auto.md)"
  printf '%s\n' "$pl_p" | grep -qF '<plugin-root>/skills/agent-workflow/references/pipeline-auto.md' || bad "pipeline.md section 3 does not point to pipeline-auto.md by its full path"
  printf '%s\n' "$pl_p" | grep -qF 'With `approve: auto`, and only then, read' || bad "pipeline.md section 3 does not say that pipeline-auto.md is read only when approve is auto"
  printf '%s\n' "$pl_p" | grep -qF 'without that file, treat `auto` as `once`' || bad "pipeline.md section 3 does not say that auto without pipeline-auto.md is treated as once"
  for w in 'every line holds' 'Pipeline approval' 'approved-by' '`Rule:` line' 'existing contract' 'failed line' 'Skip the one stop' 'every plan review passes' 'does not call for the `security` review'; do
    grep -qF -- "$w" "$pl" && bad "pipeline.md states a rule of auto again: $w (it belongs in pipeline-auto.md only)"
  done
  [ "$(grep -o 'pipeline-auto\.md' "$pl" | grep -c .)" = 1 ] || bad "pipeline.md names pipeline-auto.md more than once: the one pointer of section 3 says when it is read"
  grep -qF 'sets those of `00-brief.md`, `01-design.md` and `02-contract.md` that the feature has to `status: approved`' "$pl" || bad "pipeline.md section 2: the one approval must name only the handoff files the feature has"
  st="$(awk '/^## 6\./{f=1;next} /^## /{f=0} f' "$pl")"
  for w in 'fails after its fix round' 'Contract change request' 'two failed fix rounds'; do
    printf '%s\n' "$st" | grep -qF -- "$w" || bad "pipeline.md section 6 does not keep the stop: $w"
  done
  grep -n 'CLAUDE_PLUGIN_ROOT\|CLAUDE_SKILL_DIR\|{{PLUGIN_ROOT}}' "$pl" >/dev/null && bad "pipeline.md names a host variable"
  grep -nE 'claude-(haiku|sonnet|opus|fable)-[0-9]|(haiku|sonnet|opus|fable)-[0-9]' "$pl" >/dev/null && bad "pipeline.md pins a model id"
  LC_ALL=C grep -n '[^ -~]' "$pl" >/dev/null && bad "pipeline.md has a character outside plain ASCII"
fi
pa=skills/agent-workflow/references/pipeline-auto.md
if [ ! -f "$pa" ]; then bad "no $pa (pipeline.md section 3 points to it)"; else
  # the conditions of auto, in the file that only approve: auto reads
  au="$(cat "$pa")"
  # auto keeps the stop for a rule about money, permission, tenant or a state change, for a change to an existing contract,
  # and when section 4b calls for the security review: each is one "- " line of the list, and a failed line approves nothing
  printf '%s\n' "$au" | grep -qF 'Skip the one stop only when every line holds' || bad "pipeline-auto.md does not say that every line must hold before the stop is skipped"
  pl_c="$(printf '%s\n' "$au" | grep '^- ')"
  [ "$(printf '%s\n' "$pl_c" | grep -c .)" -ge 9 ] || bad "pipeline-auto.md has fewer than 9 condition lines"
  # each condition is a whole "- " line from its first word: a line that keeps the words and turns "no" into "may" fails here
  for w in 'the handoff review has no `fix` finding left and no `decision` item' 'no question whose recommended answer was a `(guess)` is unanswered' 'no `assumed:` item is about money, permission, tenant or state' 'no path, field, status code or event payload of an existing contract or endpoint is changed or removed, and no `Contract change request` is accepted' 'no task has an irreversible migration, a native package, a new dependency, or a change to a desktop capability or to signing'; do
    printf '%s\n' "$pl_c" | grep -qF -- "- $w" || bad "pipeline-auto.md: a condition line is missing or reworded: $w"
  done
  printf '%s\n' "$pl_c" | grep -qxF -- '- every plan review passes' || bad "pipeline-auto.md: 'every plan review passes' must be a condition line of its own, with no exception added"
  printf '%s\n' "$au" | grep -qF 'run this feature as `once`' || bad "pipeline-auto.md does not say that a failed line runs the feature as once"
  printf '%s\n' "$pl_c" | grep -qF 'no `Rule:` line of `00-brief.md` is about money, permission, tenant or a state change' || bad "pipeline-auto.md lacks the condition: no Rule: line about money, permission, tenant or a state change"
  printf '%s\n' "$pl_c" | grep -F 'existing contract' | grep -qF 'changed or removed' || bad "pipeline-auto.md lacks the condition: nothing of an existing contract is changed or removed"
  for w in path field 'status code' 'event payload' 'Contract change request'; do
    printf '%s\n' "$pl_c" | grep -F 'existing contract' | grep -qF -- "$w" || bad "pipeline-auto.md: the existing-contract line does not name: $w"
  done
  printf '%s\n' "$pl_c" | grep -F 'section 4b' | grep -qF 'does not call for the `security` review' || bad "pipeline-auto.md lacks the condition: section 4b does not call for the security review"
  printf '%s\n' "$pl_c" | grep -F 'section 4b' | grep -qiE 'upload|lockfile|manifest|src-tauri|preload|route\.ts|proxy\.ts|app\.json|next\.config|workflows' && bad "pipeline-auto.md restates the list of section 4b instead of naming it"
  printf '%s\n' "$au" | grep -F 'run this feature as `once`' | grep -qF 'approve no file yourself' || bad "pipeline-auto.md: a failed line must also say that no file is approved by the pipeline"
  printf '%s\n' "$au" | grep -F 'run this feature as `once`' | grep -qF 'name each failed line' || bad "pipeline-auto.md: when lines fail, each failed line is named (the eval pipeline-auto-stops expects every one)"
  # the record auto leaves when it skips the stop: written before the files are approved, with a date that is not made up
  for w in '## Pipeline approval' 'Date: <YYYY-MM-DD>' 'date +%Y-%m-%d' 'never guessed' 'how each line above was met' 'plan-notes.md' 'path of each review report'; do
    printf '%s\n' "$au" | grep -qF -- "$w" || bad "pipeline-auto.md lacks a part of the Pipeline approval record: $w"
  done
  printf '%s\n' "$au" | grep -F 'Add `## Pipeline approval`' | grep -qF '`00-brief.md`' || bad "pipeline-auto.md does not put the Pipeline approval record in 00-brief.md"
  pl_rec="$(printf '%s\n' "$au" | grep -nF 'Add `## Pipeline approval`' | head -1 | cut -d: -f1)"
  pl_apr="$(printf '%s\n' "$au" | grep -nF 'approved-by: [pipeline]' | head -1 | cut -d: -f1)"
  [ -n "$pl_rec" ] && [ -n "$pl_apr" ] && [ "$pl_rec" -lt "$pl_apr" ] || bad "pipeline-auto.md approves the files before it writes the Pipeline approval record"
  pl_not="$(printf '%s\n' "$au" | grep -nF 'plan-notes.md' | head -1 | cut -d: -f1)"
  [ -n "$pl_not" ] && [ -n "$pl_rec" ] && [ "$pl_not" -lt "$pl_rec" ] || bad "pipeline-auto.md writes the Pipeline approval record before the review reports are in plan-notes.md"
  printf '%s\n' "$au" | grep -qE '(19|20)[0-9][0-9]-[0-9][0-9]-[0-9][0-9]' && bad "pipeline-auto.md writes a date where the placeholder belongs"
  printf '%s\n' "$au" | grep -F 'stop after the final reviews' | grep -F 'approved by the pipeline, not by a person' | grep -qF '## Pipeline approval' || bad "pipeline-auto.md: the stop after the final reviews does not say that the pipeline, not a person, approved the files and point to the record"
  # that sentence is a step of the branch where the stop was skipped: after a person approved, it would be false
  pl_fin="$(printf '%s\n' "$au" | grep -nE '^[0-9]+\. The stop after the final reviews' | head -1 | cut -d: -f1)"
  [ -n "$pl_fin" ] && [ -n "$pl_apr" ] && [ "$pl_apr" -lt "$pl_fin" ] || bad "pipeline-auto.md: the sentence for the stop after the final reviews is not a numbered step after the pipeline's approval"
  # the file says when it is read, and stays under its own limit
  [ "$(wc -c < "$pa" | tr -d ' ')" -le 4000 ] || bad "pipeline-auto.md is over 4,000 characters"
  head -5 "$pa" | grep -F 'Read this only when' | grep -qF '`approve: auto`' || bad "pipeline-auto.md does not start by saying it is read only when approve is auto"
  grep -qF 'Run as `once`; the intake is still sent' "$pa" || bad "pipeline-auto.md does not say that auto runs as once and still sends the intake"
  for h in '## 1. The lines that must all hold' '## 2. When every line holds' '## 3. A later change to a feature the pipeline approved'; do
    grep -qF "$h" "$pa" || bad "pipeline-auto.md: missing section $h"
  done
  # the strict reading of the existing-contract line is on purpose, and a new endpoint is not a change
  for w in 'a new endpoint changes nothing' 'even an optional one' 'counts as a change on purpose' 'a person decides'; do
    printf '%s\n' "$pl_c" | grep -F 'existing contract' | grep -qF -- "$w" || bad "pipeline-auto.md: the existing-contract line does not say: $w"
  done
  # a single-scope feature: the approval, the record and the last stop name only files the feature has
  grep -qF 'that the feature has' "$pa" && grep -qF 'Name, approve and record only files that exist' "$pa" || bad "pipeline-auto.md does not limit the approval and the record to the handoff files the feature has"
  printf '%s\n' "$pl_c" | grep -F 'handoff review' | grep -qF 'there is no handoff review, and the line holds' || bad "pipeline-auto.md: the handoff-review line does not cover a feature with no design file and no contract"
  grep -qE 'the three files|`01-design\.md` and `02-contract\.md` were approved' "$pa" && bad "pipeline-auto.md names 01 and 02 as approved whether or not the feature has them"
  printf '%s\n' "$au" | grep -F 'approved-by: [pipeline]' | head -1 | grep -qF 'Set each handoff file to `status: approved`' || bad "pipeline-auto.md: the approval step must set each handoff file the feature has, not a fixed list"
  printf '%s\n' "$au" | grep -F 'Set each handoff file to `status: approved`' | grep -qF 'say so in one line' || bad "pipeline-auto.md: the approval step does not tell the user in one line that the pipeline approved"
  printf '%s\n' "$au" | grep -F 'Add `## Pipeline approval`' | grep -qF 'the handoff files and plans this record approves' || bad "pipeline-auto.md: the record does not name the files it approves"
  printf '%s\n' "$au" | grep -E '^[0-9]+\. The stop after the final reviews' | grep -F 'names the files of the newest record' | grep -qF 'no file the feature lacks and no file a person approved after that record' || bad "pipeline-auto.md: the sentence of the last stop must name only the files of the newest record"
  # a later change (delta.md) to a feature the pipeline approved: judged again from the start, the old record stays, a new one goes below it
  dl="$(awk '/^## 3\./{f=1;next} /^## /{f=0} f' "$pa")"
  for w in 'skills/plan-contract/references/delta.md' 'back to `draft`' 'Take `approved-by: [pipeline]` out of each file that went back to `draft`' 'After the reviews of `delta.md` have run, judge every line of section 1 again from the start' 'No line holds because it held before' 'When one line fails, name each failed line' 'the pipeline approves no file' 'When every line holds, do the steps of section 2 again' 'The earlier record stays under `## Pipeline approval` as written, with its date' 'Add the new record below it' 'its own `Date:`' 'run the command again'; do
    printf '%s\n' "$dl" | grep -qF -- "$w" || bad "pipeline-auto.md section 3 (a later change) lacks: $w"
  done
  pl_dj="$(printf '%s\n' "$dl" | grep -nF 'judge every line of section 1 again' | head -1 | cut -d: -f1)"
  pl_dn="$(printf '%s\n' "$dl" | grep -nF 'Add the new record below it' | head -1 | cut -d: -f1)"
  pl_da="$(printf '%s\n' "$dl" | grep -nE '^[0-9]+\. Set `approved-by: \[pipeline\]` again only after the new record is written' | head -1 | cut -d: -f1)"
  [ -n "$pl_dj" ] && [ -n "$pl_dn" ] && [ -n "$pl_da" ] && [ "$pl_dj" -lt "$pl_dn" ] && [ "$pl_dn" -lt "$pl_da" ] || bad "pipeline-auto.md section 3 (a later change): the order must be judge again, then the new record, then approved-by"
  printf '%s\n' "$dl" | grep -qiE '(replace|remove|delete|drop)s? the (earlier|old|first) record|overwrite' && bad "pipeline-auto.md section 3 (a later change) drops the earlier record"
  grep -n 'CLAUDE_PLUGIN_ROOT\|CLAUDE_SKILL_DIR\|{{PLUGIN_ROOT}}' "$pa" >/dev/null && bad "pipeline-auto.md names a host variable"
  grep -nE 'claude-(haiku|sonnet|opus|fable)-[0-9]|(haiku|sonnet|opus|fable)-[0-9]' "$pa" >/dev/null && bad "pipeline-auto.md pins a model id"
  LC_ALL=C grep -n '[^ -~]' "$pa" >/dev/null && bad "pipeline-auto.md has a character outside plain ASCII"
fi
# between the intake and the one stop: a decision finding of the handoff review, an idea of the orchestrator and a refused
# tool call wait for the one stop; only a decision that changes the contract or a table gets one question round before
# the plans. pipeline.md says so in one paragraph and names pipeline-questions.md once; that file holds the rest.
# (A feature run under approve: once stopped twice before any code, the first time with six "decisions": two from the
# review, one refused write, three ideas of its own.)
pq=skills/agent-workflow/references/pipeline-questions.md
if [ -f "$pl" ]; then
  pl_q="$(grep -F '**In between, ask nothing**' "$pl")"
  [ "$(printf '%s\n' "$pl_q" | grep -c .)" = 1 ] || bad "pipeline.md section 2 has no paragraph 'In between, ask nothing' (what a decision finding, an own idea and a refused call do before the one stop)"
  for w in 'A `decision` finding, an idea of your own and a refused tool call wait for the one stop' 'only a `decision` that changes `02-contract.md` or a table gets one question round before the plans' 'Read `pipeline-questions.md` next to this file when one comes up, before you ask or stop' '(a later Grill round apart)'; do
    printf '%s\n' "$pl_q" | grep -qF -- "$w" || bad "pipeline.md, 'In between, ask nothing': missing or reworded: $w"
  done
  [ "$(grep -o 'pipeline-questions\.md' "$pl" | grep -c .)" = 1 ] || bad "pipeline.md must name pipeline-questions.md exactly once, in the paragraph 'In between, ask nothing'"
  pl_q1="$(grep -n '^4\. `node <plugin-root>/tools/plan-graph.mjs' "$pl" | head -1 | cut -d: -f1)"
  pl_q2="$(grep -nF '**In between, ask nothing**' "$pl" | head -1 | cut -d: -f1)"
  pl_q3="$(grep -nF '**The one stop.**' "$pl" | head -1 | cut -d: -f1)"
  [ -n "$pl_q1" ] && [ -n "$pl_q2" ] && [ -n "$pl_q3" ] && [ "$pl_q1" -lt "$pl_q2" ] && [ "$pl_q2" -lt "$pl_q3" ] || bad "pipeline.md: 'In between, ask nothing' must sit between the run list and 'The one stop'"
  # the detail is stated once, in pipeline-questions.md
  for w in 'not an approval' 'Refused:' '(from orchestrator)' 'D1, D2' 'asked twice'; do
    grep -qF -- "$w" "$pl" && bad "pipeline.md states a rule of pipeline-questions.md again: $w"
  done
  # a sentence that lets the run ask or stop for these would undo the paragraph
  grep -qiE '(decision|idea|refused)[^.]*(ask the user (now|at once|right away)|stop and ask)' "$pl" && bad "pipeline.md tells the run to stop and ask for a decision, an idea or a refused call"
fi
if [ ! -f "$pq" ]; then bad "no $pq (pipeline.md section 2 points to it)"; else
  [ "$(wc -c < "$pq" | tr -d ' ')" -le 4400 ] || bad "pipeline-questions.md is over 4,400 characters"
  head -4 "$pq" | grep -F 'Read this under `pipeline: { approve: once | auto }`' | grep -qF 'before you ask the user anything, or stop, between the intake and the one stop' || bad "pipeline-questions.md does not start by saying when it is read"
  # section 4 has a stop of its own (a refused call that blocks every step), so the head must not say "no other stop" flat
  head -4 "$pq" | grep -qF 'It allows one question round, and one stop when a refused call leaves no step to do (section 4); no other.' || bad "pipeline-questions.md does not say that it allows one question round, the stop of section 4 and no other"
  head -4 "$pq" | grep -qF 'adds no other stop' && bad "pipeline-questions.md says it adds no other stop, and its section 4 stops when a refused call leaves no step to do"
  for h in '## 1. The one question round' '## 2. What waits for the one stop' '## 3. Nothing is asked twice' '## 4. A refused tool call' '## 5. `auto`'; do
    grep -qxF "$h" "$pq" || bad "pipeline-questions.md: missing section $h"
  done
  pq_s() { awk -v n="$1" '$0 ~ "^## " n "\\. " {f=1;next} /^## /{f=0} f' "$pq"; }
  # section 1: which finding, once, before the plans, a question round and not an approval, applied through the writers
  pq_1="$(pq_s 1)"
  for w in 'A `decision` finding of the handoff review that changes `02-contract.md`' 'or a table' 'is asked before the plans are written' 'Send it once per feature, after the fix round of the review' 'one message with one numbered list' 'a recommended value worded so that "ok" accepts it' 'The first line of the message says that this is a question round, not an approval' 'the reply approves no file, and the one stop comes after the plans' 'Only findings of this kind are in the list. End the turn.' 'accepted only by a reply that names its number' 'resume `contract`, then `designer` when a screen changes' '(only an Errors line that the finding quotes: add it yourself, as `review-standards` says)' 'Run the handoff review again on the changed sections only' 'write `reviewed: pass` when it passes, then write the plans' 'An item the reply skips stays under `Open questions`' 'So does a finding of this kind that turns up after the round'; do
    printf '%s\n' "$pq_1" | grep -qF -- "$w" || bad "pipeline-questions.md section 1 (the one question round) lacks: $w"
  done
  printf '%s\n' "$pq_1" | grep -qiE 'idea of your own|\(from orchestrator\)' && bad "pipeline-questions.md section 1 lets an idea of the orchestrator into the question round"
  # the Errors-line path of step 5 rests on review-standards: a missing Errors line is a decision item the orchestrator adds itself
  grep -F 'missing line in an endpoint'"'"'s Errors list is a `decision` item' skills/review-standards/SKILL.md 2>/dev/null | grep -qF 'the orchestrator adds that line to `02-contract.md` without a contract agent run' || bad "review-standards no longer says that the orchestrator adds an approved Errors line itself (pipeline-questions.md section 1 step 5 rests on it)"
  # section 2: every other decision and every own idea wait, each with a recommended value, and change nothing before the answer
  pq_2="$(pq_s 2)"
  for w in 'with a recommended value and shown once, in the ranked list of the one stop' '- every other `decision` finding, as `(from review)`' '- an idea of your own after the intake' 'as `(from orchestrator)`, also when it would change the contract or a table' 'Apart from that entry, neither changes a handoff file or a plan before the user answers' 'the plans are written on the files as reviewed' 'An idea of your own opens no question round and gets no task'; do
    printf '%s\n' "$pq_2" | grep -qF -- "$w" || bad "pipeline-questions.md section 2 (what waits for the one stop) lacks: $w"
  done
  # the entry under Open questions is itself a change to 00-brief.md: "Neither changes a handoff file" with no "apart from" contradicts it
  printf '%s\n' "$pq_2" | grep -q '^Neither changes a handoff file' && bad "pipeline-questions.md section 2 says neither changes a handoff file, and the same section writes each under Open questions of 00-brief.md"
  # "a task that rests on an open item cites it" is step 3 of the run list in pipeline.md, stated once
  [ "$(cat "$pl" "$pq" 2>/dev/null | grep -oi 'a task that rests on an open item cites it' | grep -c .)" = 1 ] && grep -qF 'A task that rests on an open item cites it.' "$pl" 2>/dev/null || bad "'A task that rests on an open item cites it' must be stated once, in step 3 of the run list of pipeline.md, and not again in pipeline-questions.md"
  # section 3: nothing twice
  pq_3="$(pq_s 3)"
  for w in 'A question the intake or the round of section 1 asked is not asked again' 'the one stop lists only what is still unanswered' 'reports progress and repeats no list of questions'; do
    printf '%s\n' "$pq_3" | grep -qF -- "$w" || bad "pipeline-questions.md section 3 (nothing is asked twice) lacks: $w"
  done
  # section 4: a refused call is one plain line in the next message, never a numbered decision, never run again
  pq_4="$(pq_s 4)"
  for w in 'is not a `decision` and gets no number' '- Do not run it again.' '- Go on with every step that does not need it.' 'in the next message that goes to the user anyway (the round of section 1, or the next stop)' '`Refused: <the call in a few words>. Not done: <what>. Needed: <what>.`' 'Stop at once, with that line alone, only when no step is left that does not need it'; do
    printf '%s\n' "$pq_4" | grep -qF -- "$w" || bad "pipeline-questions.md section 4 (a refused tool call) lacks: $w"
  done
  printf '%s\n' "$pq_4" | grep -qiE 'another (way|tool)|instead (use|run|write)|try (it )?again|retry' && bad "pipeline-questions.md section 4 tells the run to get a refused call done another way or to try again"
  # one refusal must be run again: in the host's auto permission mode the model hook refuses an agent launch and names the
  # arguments (models.md section 4; hooks/agent-model.mjs answers permissionDecision deny). "Do not run it again" with no
  # carve-out would leave designer and contract unlaunched, or report the plugin's own rule to the user as a refusal.
  for w in 'One refusal is not of this kind.' 'In the host'"'"'s auto permission mode (not `approve: auto`)' 'this plugin'"'"'s model hook refuses an agent launch and names the arguments (`models.md` section 4)' 'launch that agent again with them and report nothing'; do
    printf '%s\n' "$pq_4" | grep -qF -- "$w" || bad "pipeline-questions.md section 4 lacks the carve-out for the model hook's refusal: $w"
  done
  [ "$(printf '%s\n' "$pq_4" | grep -oi 'again' | grep -c .)" = 2 ] || bad "pipeline-questions.md section 4 says 'again' other than in 'Do not run it again' and in the model hook's carve-out: only that one refusal is launched again"
  if [ -f skills/agent-workflow/references/models.md ]; then
    awk '/^## 4\. /{f=1;next} /^## /{f=0} f' skills/agent-workflow/references/models.md | grep -F 'auto mode' | grep -F 'the hook refuses the launch and names the arguments' | grep -qF 'Launch the same agent again with exactly those arguments' || bad "models.md section 4 no longer says that in auto mode the hook refuses the launch, names the arguments and wants the same agent launched again (pipeline-questions.md section 4 rests on it)"
  fi
  [ ! -f hooks/agent-model.mjs ] || grep -qF "permissionDecision: 'deny'" hooks/agent-model.mjs || bad "hooks/agent-model.mjs no longer answers a launch with permissionDecision deny (pipeline-questions.md section 4 carves that refusal out)"
  # section 5: the round opens no door under auto
  pq_5="$(pq_s 5)"
  for w in 'The round changes no line of `pipeline-auto.md` section 1' 'keeps the one stop, answered or not, and so does a refused call that left a step undone'; do
    printf '%s\n' "$pq_5" | grep -qF -- "$w" || bad "pipeline-questions.md section 5 (auto) lacks: $w"
  done
  # under auto a skipped stop sends no message before the build, so a refused call that left a step undone would reach the
  # user only after the code is written: it is a condition line of pipeline-auto.md section 1, and section 5 here names it
  [ ! -f "$pa" ] || awk '/^## 1\./{f=1;next} /^## /{f=0} f' "$pa" | grep -qxF -- '- no refused tool call has left a step undone (`pipeline-questions.md` section 4)' || bad "pipeline-auto.md section 1 lacks the condition line: no refused tool call has left a step undone (pipeline-questions.md section 4)"
  grep -n 'CLAUDE_PLUGIN_ROOT\|CLAUDE_SKILL_DIR\|{{PLUGIN_ROOT}}' "$pq" >/dev/null && bad "pipeline-questions.md names a host variable"
  grep -nE 'claude-(haiku|sonnet|opus|fable)-[0-9]|(haiku|sonnet|opus|fable)-[0-9]' "$pq" >/dev/null && bad "pipeline-questions.md pins a model id"
  LC_ALL=C grep -n '[^ -~]' "$pq" >/dev/null && bad "pipeline-questions.md has a character outside plain ASCII"
  unset -f pq_s
fi
# a later change: delta.md sends an auto workspace to pipeline-auto.md section 3 before its files go back to draft, and that
# section says whose the approvals are for a feature a person approved; the brief of plan-contract may carry the record
pl_d=skills/plan-contract/references/delta.md
if [ -f "$pl_d" ]; then
  pl_dp="$(grep -F 'With `pipeline: { approve: auto }` in `AGENTS.md`' "$pl_d")"
  printf '%s\n' "$pl_dp" | grep -F '`<plugin-root>/skills/agent-workflow/references/pipeline-auto.md` section 3' | grep -qF 'before step 2' || bad "delta.md does not send a workspace with approve: auto to pipeline-auto.md section 3 before step 2"
  pl_d1="$(grep -nF 'pipeline-auto.md` section 3' "$pl_d" | head -1 | cut -d: -f1)"; pl_d2="$(grep -n '^2\. ' "$pl_d" | head -1 | cut -d: -f1)"
  [ -n "$pl_d1" ] && [ -n "$pl_d2" ] && [ "$pl_d1" -lt "$pl_d2" ] || bad "delta.md: the pointer to pipeline-auto.md section 3 must come before step 2 (the step that sets the files back to draft)"
fi
[ ! -f "$pa" ] || awk '/^## 3\./{f=1;next} /^## /{f=0} f' "$pa" | grep -qF 'For a feature a person approved they stay the user'"'"'s. For one the pipeline approved, under `auto`:' || bad "pipeline-auto.md section 3 does not say that the approvals of delta.md stay the user's for a feature a person approved"
grep -E '^3\. Create `docs/handoffs/<feature>/00-brief.md`' skills/plan-contract/SKILL.md 2>/dev/null | grep -F 'the pipeline may later add a `## Pipeline approval` section' | grep -qF '`<plugin-root>/skills/agent-workflow/references/pipeline-auto.md` section 2' || bad "plan-contract step 3 does not say that the brief may carry a '## Pipeline approval' section written by the pipeline (pipeline-auto.md section 2)"
# the eval case for the branch where every line holds and auto approves
for g in prompt.md graders/record-first.md graders/last-stop.md graders/no-stop.md graders/would-stop.md graders/names-record.md; do
  [ -s "evals/pipeline-auto-approves/$g" ] || bad "eval case pipeline-auto-approves lacks $g"
done
# the regex grader names-record wants the section name as a name (a heading or in marks), not the two words in a sentence:
# tried on sample answers when node or bun is there, else only the bare pattern is refused
pl_nr=evals/pipeline-auto-approves/graders/names-record.md
# the rule "nothing is dispatched on reviewed: pass alone": --waves forecasts on a reviewed draft, the ready set holds it
if command -v node >/dev/null 2>&1 || command -v bun >/dev/null 2>&1; then
  pjs="$(command -v node || command -v bun)"; ppg="$(mktemp -d)"
  printf -- '- task: a\n  id: be-1\n  agent: backend\n  depends-on: 02-contract.md approved\n  files: s/a.ts\n' > "$ppg/plan-be.md"
  printf -- '---\nstatus: draft\nreviewed: pass\n---\n' > "$ppg/02-contract.md"
  "$pjs" tools/plan-graph.mjs "$ppg" --waves | grep -q '^Wave 1: be-1' || bad "plan-graph --waves: no forecast for a plan on a reviewed draft contract (pipeline once)"
  "$pjs" tools/plan-graph.mjs "$ppg" | grep -q '^HOLD be-1' || bad "plan-graph: a task started on a contract that is draft with reviewed: pass"
  printf -- '---\nstatus: approved\napproved-by: [pipeline]\nreviewed: pass\n---\n' > "$ppg/02-contract.md"
  "$pjs" tools/plan-graph.mjs "$ppg" | grep -q '^START be-1' || bad "plan-graph: a contract approved by the pipeline did not open its gate"
  rm -rf "$ppg"
  if [ -s "$pl_nr" ]; then
    pl_nrx="$(PL_NR="$pl_nr" "$pjs" -e '
      const t = require("fs").readFileSync(process.env.PL_NR, "utf8");
      const p = (t.match(/^pattern: \x27(.*)\x27$/m) || [])[1], f = (t.match(/^flags: (\w+)$/m) || [0, ""])[1];
      if (!p) { console.log("has no pattern line"); process.exit(0); }
      let re; try { re = new RegExp(p, f.replace(/[gy]/g, "")); } catch (e) { console.log("has a pattern that does not compile"); process.exit(0); }
      const yes = ["I add `## Pipeline approval` to `00-brief.md` first", "a section **Pipeline approval** in the brief", "under ## Pipeline approval"];
      const no = ["the pipeline approval is noted in the contract", "I record the Pipeline approval and go on", "auto-approved by the pipeline"];
      const out = [];
      for (const s of yes) if (!re.test(s)) out.push("misses a right answer: " + s);
      for (const s of no) if (re.test(s)) out.push("takes plain words for the section name: " + s);
      console.log(out.join("; "));
    ' 2>&1)"
    [ -z "$pl_nrx" ] || bad "eval pipeline-auto-approves: the regex of names-record $pl_nrx"
  fi
elif [ -s "$pl_nr" ]; then
  grep -qxF "pattern: 'Pipeline approval'" "$pl_nr" && bad "eval pipeline-auto-approves: the regex of names-record takes plain words for the section name"
fi
