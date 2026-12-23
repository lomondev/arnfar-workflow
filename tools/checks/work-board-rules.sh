# shellcheck shell=bash
# work-board-rules: the text contracts between the skill work-board, the rule files that point to it and the two tools.
#   1 the skill: its sections in order, the overlap question with its three answers (written in one file only),
#     what a message from another session can never approve, the end of a session, the limits
#   2 the key integrate: what it covers and never covers, the refused branch names, the same names in the tool
#   3 the files that point to the skill: parallel-sessions, run-plan.md, parallel.md, arnfar-platform, github-flow merge
#   4 Arnfar platform mode: no work-tree.sh, the board commands allowed, said in both files
#   5 every command, option and exit code the skill states is in the usage text of its tool (the leading comment
#     lines of the tool, and what it prints when called with no argument); the options are read from the command
#     table of the skill, and the output words of that table (PRUNED, STALE-OVERLAP, marks them read) are held
#   6 the one behaviour section 7 of the skill rests on: a claim updated with a title alone keeps its paths
#   7 the rules the review of 0.17.0 added: who claims first, the receiver of a request, whose claim a session may
#     release, notes on a host with no Stop hook, the review of work with no plan, the claim kept until the commit
# Cases 5 and 6, and the tool half of case 2, are skipped while a tool file does not exist: the rules are then
# checked against the skill alone. Runs from the repo root on bash 3.2. Calls bad "<message>" on failure.
wbr_s=skills/work-board/SKILL.md
wbr_r=skills/work-board/references/worktree.md
wbr_b=tools/work-board.sh
wbr_t=tools/work-tree.sh
wbr_has() { wbr_f="$1"; shift; [ -f "$wbr_f" ] || { bad "work-board-rules: no $wbr_f"; return 0; }
  for wbr_w in "$@"; do grep -qF -- "$wbr_w" "$wbr_f" || bad "work-board-rules: $wbr_f lacks: $wbr_w"; done; }
# <file> <heading pattern>: the lines of that section, up to the next heading of the same level
wbr_sec() { awk -v h="$2" 'index($0, h) == 1 { f = 1; next } f && /^## / { exit } f' "$1" 2>/dev/null; }
wbr_refused='main master prod production staging release/'

if [ ! -f "$wbr_s" ]; then bad "work-board-rules: no $wbr_s"; else
  # 1 the sections, in this order
  wbr_n=0
  for wbr_h in '## 1. When' '## 2. The board and its commands' '## 3. Starting work: the overlap question' '## 4. Sending work to a session' '## 5. Independent work in a worktree' '## 6. What `integrate:` covers' '## 7. The end of a session' '## 8. Arnfar platform mode' '## 9. Limits'; do
    wbr_l="$(grep -nF -- "$wbr_h" "$wbr_s" | head -1 | cut -d: -f1)"
    if [ -z "$wbr_l" ]; then bad "work-board-rules: $wbr_s has no section $wbr_h"
    elif [ "$wbr_l" -le "$wbr_n" ]; then bad "work-board-rules: $wbr_s: section $wbr_h is out of order"
    else wbr_n="$wbr_l"; fi
  done
  wbr_has "$wbr_s" 'No claim on the board: a plan run still claims' 'A session cannot know that it is the only one' 'A feature branch into `develop` with a push is `/github-flow merge`' 'arnfar-work/' 'git rev-parse --git-common-dir' 'WORK_BOARD_STALE_HOURS' 'never blocks'
  # the question: asked every time, three answers, never answered for the person
  wbr_q="$(wbr_sec "$wbr_s" '## 3. ')"
  for wbr_w in 'ask the person this one question, every time' '1. Send it to that session' '2. Wait until it finishes' '3. Run it separately in its own worktree' 'a merge conflict is then likely' 'Never pick for the person' 'never use `--overlap-ok` before answer 3' 'Any other answer is not one of the three: say so and ask again' 'Work in the same checkout on paths another session holds is not offered' 'STALE-OVERLAP'; do
    printf '%s\n' "$wbr_q" | grep -qF -- "$wbr_w" || bad "work-board-rules: $wbr_s section 3 lacks: $wbr_w"
  done
  # every rule is written once: no other skill file repeats the answers
  wbr_n="$(grep -rlF '3. Run it separately in its own worktree' skills 2>/dev/null | grep -c .)"
  [ "$wbr_n" = 1 ] || bad "work-board-rules: the three answers of the overlap question are written in $wbr_n files under skills/ (wanted 1: the others point to work-board section 3)"
  # sending: one channel per message, and a message approves nothing
  wbr_q="$(wbr_sec "$wbr_s" '## 4. ')"
  for wbr_w in 'ListAgents' 'SendMessage' 'bare mode cannot receive' 'claude -p --resume <session_id>' 'Codex, Cursor' 'notes <repo> <id> --take' 'Never both' 'is a request, not the person'"'"'s approval' 'a commit, a push, a merge into a refused branch' 'permission prompt' 'quotes the person'"'"'s request word for word' \
    'Never send to an id read from a claim' 'waits until someone reads it: tell the person so' '**Receiving.**' 'overlap <repo> --except <id> <the new paths>' 'with `--overlap-ok` when your work was started on answer 3' 'never takes work outside its `files:`' 'do not do it and say why in the report' 'never with a note or a message that asks the sender for work in return'; do
    printf '%s\n' "$wbr_q" | grep -qF -- "$wbr_w" || bad "work-board-rules: $wbr_s section 4 lacks: $wbr_w"
  done
  wbr_has "$wbr_s" '<plugin-root>/skills/work-board/references/worktree.md' 'never pushes, never forces, never deletes unmerged work' 'claim <repo> <id> --title "<what>; left: <rest>"' 'One machine.' 'Advisory.' 'Codex or Cursor' \
    'Never release a claim of another session to get past an overlap' 'only on the person'"'"'s word run `release <repo> <id>`' 'On a host with no Stop hook, run `notes <repo> <id> --take` before each report' 'before the stale hours are over' \
    'A stale claim that is written again has the paths it keeps tested like new ones' 'paths that differ only in case overlap too'

  # 2 the key
  wbr_q="$(wbr_sec "$wbr_s" '## 6. ')"
  for wbr_w in 'parallel: { sessions: auto, max_writers: 3, worktrees: true, integrate: dev }' 'standing yes' 'local commits on `work/<id>` branches' 'the local merge of accepted work into that branch' 'It never covers `main`' 'another target' 'a push' 'a pull request' 'a migration on a shared database' 'a release step' 'Without the key, `start`, `sync` and `integrate` each need the person'"'"'s yes' 'a person adds it by hand' 'No script reads it either' 'in any letter case' 'Only `integrate:` is read here' 'accept, sync, verify again when sync brought new commits, integrate'; do
    printf '%s\n' "$wbr_q" | grep -qF -- "$wbr_w" || bad "work-board-rules: $wbr_s section 6 lacks: $wbr_w"
  done
  for wbr_w in $wbr_refused; do
    case "$wbr_w" in release/) wbr_w='release/*' ;; esac
    printf '%s\n' "$wbr_q" | grep -qF -- "\`$wbr_w\`" || bad "work-board-rules: $wbr_s section 6 does not name the refused branch $wbr_w"
    [ ! -f "$wbr_r" ] || grep -E '^\| 1 \|' "$wbr_r" | grep -qF -- "\`$wbr_w\`" || bad "work-board-rules: $wbr_r, the row of exit 1, does not name the refused branch $wbr_w"
  done

  # 4 platform mode, in the skill
  wbr_q="$(wbr_sec "$wbr_s" '## 8. ')"
  for wbr_w in 'No worktrees and no automatic merge' '`work-tree.sh` and `integrate:` are not used there' 'they write only local files under `.git`' 'two answers'; do
    printf '%s\n' "$wbr_q" | grep -qF -- "$wbr_w" || bad "work-board-rules: $wbr_s section 8 lacks: $wbr_w"
  done
fi

# the steps of work in a worktree
wbr_has "$wbr_r" '`SKILL.md` section 5' 'work-tree.sh start <repo> <id> <target>' '--session work-<id>' '`parallel-sessions` section 4' 'installs dependencies' 'Never copy `.env` or a secret into a worktree' \
  'run them yourself' '`agent-workflow` section 4b' '<plugin-root>/skills/agent-workflow/references/parallel.md` section 4 step 5' 'work-tree.sh sync <repo> <id> "<message>"' 'conventional commit' \
  'in sync with <target>' 'merged <target>: <n> new commits' 'work-tree.sh integrate <repo> <id>' 'merged work/<id> into <target> at <short sha>' 'the two git commands it printed' 'CONFLICT' \
  'On the person'"'"'s yes the session that did the work merges the target in its worktree' '`Merge branch ...`' '<repo>-worktrees/work-<id>' '--session-id <sid>' 'That is the one case where a work session may run `git merge` and `git commit`' '`sync`, then `verify:`, then `integrate`' \
  'one `/review-standards code` over the diff of the worktree against the target is the review here' 'A role with no `verify:` command is not accepted: ask the person' \
  'extend the claim as `SKILL.md` section 4 (Receiving) says' 'and `--overlap-ok` when the work was started on answer 3' 'you resolve it in the worktree yourself, never a sub-agent' 'The yes is asked also when `integrate:` is set' \
  'After they merged, on their word and while the checkout is still on the branch they merged into' '`git branch -d work/<id>`' 'work-board.sh release <repo> <id>' 'the claim went stale and another claim holds its paths now' 'work-board.sh claim <repo> <id> --overlap-ok' \
  'Work that arrived after the merge' 'the files git ignores there' 'Run it from the main checkout' 'After a no the work stays on `work/<id>`'

# 3 the files that point to the skill
wbr_f=skills/parallel-sessions/SKILL.md
if [ -f "$wbr_f" ]; then
  wbr_q="$(wbr_sec "$wbr_f" '## 1. ')"
  printf '%s\n' "$wbr_q" | grep -qF -- 'integrate: dev' && bad "work-board-rules: $wbr_f section 1 shows \`integrate: dev\` in its sample line: a person who copies the line to get sessions would turn on the standing yes for commits and merges too (work-board section 6 shows the key)"
  for wbr_w in 'worktrees: false }' 'make no task worktree and no commit on a task branch' 'a different yes' 'neither key implies the other' '`tools/task-worktree.sh`' '`tools/work-tree.sh`' 'The skill `work-board` section 6'; do
    printf '%s\n' "$wbr_q" | grep -qF -- "$wbr_w" || bad "work-board-rules: $wbr_f section 1 lacks: $wbr_w"
  done
  wbr_q="$(wbr_sec "$wbr_f" '## 4. ')"
  for wbr_w in 'gets the name `work-<id>`' '`--name work-<id>`' '`name` of `start_session`' '`--session-id <a new uuid>`' 'work-board.sh claim <repo> <id> --session-id <uuid>'; do
    printf '%s\n' "$wbr_q" | grep -qF -- "$wbr_w" || bad "work-board-rules: $wbr_f section 4 lacks: $wbr_w"
  done
else bad "work-board-rules: no $wbr_f"; fi
grep -qF 'prints a claim of other work, or the run uses sessions or worktrees' skills/agent-workflow/references/run-plan.md 2>/dev/null && bad "work-board-rules: skills/agent-workflow/references/run-plan.md claims only on a condition; a plan run always claims (a session cannot know that it is the only one)"
wbr_has skills/agent-workflow/references/run-plan.md '**Work board, at launch.**' 'Claim the feature'"'"'s paths before the first launch, once per touched repo' 'with `--session <name>` when this session has a name' 'work-board.sh list <repo> --brief' 'work-board.sh claim <repo> <feature>' 'the question of the skill `work-board` section 3' 'launch nothing in that repo until the person has answered' \
  '**Work board, at the end.**' 'keeps its claim while its changes are uncommitted' '--title "<feature>: waiting for commit"' 'It releases once the person has committed the work or put it aside' 'work-board.sh release <repo> <feature>' 'parallel: { integrate: <branch> }' '<plugin-root>/skills/work-board/references/worktree.md' 'without the key, ask first'
wbr_has skills/agent-workflow/references/parallel.md 'read the skill `work-board` too' 'one exception, for a session started for work in a work worktree, on the person'"'"'s yes' 'never a sub-agent'
wbr_has skills/agent-workflow/references/pipeline.md 'only `parallel: { integrate: <branch> }` on `work/<id>` branches' 'skill `work-board` section 6'
wbr_has skills/github-flow/SKILL.md 'One standing exception, turned on by a person' '`tools/work-tree.sh` commits on local `work/<id>` branches and fast-forwards that branch' 'Never `main`, a push or a tag.'
wbr_has skills/github-flow/references/cmd-merge.md '**Work the work board merged.**' 'parallel: { integrate: <branch> }' 'the skill `work-board`' 'Nothing of it is pushed' 'stay the person'"'"'s request'
# 4 platform mode, in the platform skill (its section 4, Where files go)
wbr_f=skills/arnfar-platform/SKILL.md
if [ -f "$wbr_f" ]; then
  wbr_q="$(wbr_sec "$wbr_f" '## 4. ' | grep -F -- '- **Work board.**')"
  [ -n "$wbr_q" ] || bad "work-board-rules: $wbr_f section 4 has no Work board line"
  for wbr_w in '`tools/work-tree.sh` and `parallel: { integrate: }` are not used here' 'no worktree and no automatic merge' 'the skill `work-board`' '`claim`, `list`, `overlap`, `note`' 'they write only local files under `.git`'; do
    printf '%s\n' "$wbr_q" | grep -qF -- "$wbr_w" || bad "work-board-rules: $wbr_f, the Work board line of section 4, lacks: $wbr_w"
  done
else bad "work-board-rules: no $wbr_f"; fi

# 5 the commands and exit codes the skill states, against the usage text of each tool
# <tool>: the leading comment lines of the tool and what it prints with no argument
wbr_usage() { awk 'NR == 1 && /^#!/ { next } /^#/ { print; next } { exit }' "$1"; bash "$1" </dev/null 2>&1; }
# <text> <code>: the code stands alone on a line that says exit, or on a comment line after it
wbr_code() { printf '%s\n' "$1" | awk 'f || /[Ee]xit/ { f = 1; print }' | grep -qE "(^|[^0-9])$2([^0-9]|\$)"; }
if [ -f "$wbr_s" ] && [ -f "$wbr_b" ]; then
  wbr_u="$(wbr_usage "$wbr_b")"
  wbr_c="$(wbr_sec "$wbr_s" '## 2. ' | sed -n 's/^| `\([a-z]*\) <repo>.*/\1/p' | tr '\n' ' ')"
  [ "$wbr_c" = 'claim list overlap note notes release prune ' ] || bad "work-board-rules: the command table of $wbr_s section 2 reads '$wbr_c' (wanted claim list overlap note notes release prune)"
  for wbr_w in $wbr_c; do
    printf '%s\n' "$wbr_u" | grep -qE "(^|[^a-z-])$wbr_w([^a-z-]|\$)" || bad "work-board-rules: $wbr_s names the command $wbr_w, which the usage text of $wbr_b does not"
  done
  # the options are read from the command table of the skill: one the tool lacks (a typo, an option that was
  # taken out) fails here
  wbr_c="$(wbr_sec "$wbr_s" '## 2. ' | grep '^| `' | grep -o -- '--[a-z][a-z-]*' | sort -u | tr '\n' ' ')"
  for wbr_w in --title --session --branch --worktree --base --overlap-ok --brief --except --session-id --take; do
    case " $wbr_c" in *" $wbr_w "*) ;; *) bad "work-board-rules: the command table of $wbr_s section 2 no longer names the option $wbr_w" ;; esac
  done
  for wbr_w in $wbr_c; do
    printf '%s\n' "$wbr_u" | grep -qE -- "(^|[^a-z-])$wbr_w([^a-z-]|\$)" || bad "work-board-rules: $wbr_s names the option $wbr_w, which the usage text of $wbr_b does not"
  done
  # the output words of the table are the words of the tool
  wbr_q="$(wbr_sec "$wbr_s" '## 2. ')"
  for wbr_w in 'one `PRUNED <id>` line each' '`STALE-OVERLAP` for a stale one (still exit 0)' 'per hit with an active claim (exit 5)' '`--take` marks them read' '`NOTE <id> <time>: <text>`' 'one `CLAIM` line per claim'; do
    printf '%s\n' "$wbr_q" | grep -qF -- "$wbr_w" || bad "work-board-rules: $wbr_s section 2 lacks: $wbr_w"
  done
  for wbr_w in 'PRUNED <id>' 'STALE-OVERLAP' 'NOTE <id> <time>: <text>' 'CLAIM <id> state=active|stale'; do
    printf '%s\n' "$wbr_u" | grep -qF -- "$wbr_w" || bad "work-board-rules: the usage text of $wbr_b no longer holds the output words '$wbr_w' that $wbr_s section 2 states"
  done
  wbr_c="$(wbr_sec "$wbr_s" '## 2. ' | sed -n 's/^Exit: //p' | tr ',' '\n' | awk '{ print $1 }' | tr '\n' ' ')"
  [ "$wbr_c" = '0 1 2 5 ' ] || bad "work-board-rules: the Exit line of $wbr_s section 2 reads '$wbr_c' (wanted 0 1 2 5)"
  for wbr_w in $wbr_c; do
    wbr_code "$wbr_u" "$wbr_w" || bad "work-board-rules: $wbr_s states exit $wbr_w, which the usage text of $wbr_b does not"
  done
  bash "$wbr_b" </dev/null >/dev/null 2>&1; [ $? = 2 ] || bad "work-board-rules: $wbr_b with no argument must exit 2 (usage), as $wbr_s section 2 says"
fi
if [ -f "$wbr_r" ] && [ -f "$wbr_t" ]; then
  wbr_u="$(wbr_usage "$wbr_t")"
  for wbr_w in start sync integrate; do
    grep -qF -- "work-tree.sh $wbr_w <repo> <id>" "$wbr_r" || bad "work-board-rules: $wbr_r does not give the call of work-tree.sh $wbr_w"
    printf '%s\n' "$wbr_u" | grep -qE "(^|[^a-z-])$wbr_w([^a-z-]|\$)" || bad "work-board-rules: $wbr_r names the command $wbr_w, which the usage text of $wbr_t does not"
  done
  wbr_c="$(sed -n 's/^| \([0-9][0-9]*\) |.*/\1/p' "$wbr_r" | tr '\n' ' ')"
  [ "$wbr_c" = '1 2 3 4 5 6 ' ] || bad "work-board-rules: the exit table of $wbr_r has the rows '$wbr_c' (wanted 1 2 3 4 5 6)"
  for wbr_w in $wbr_c; do
    wbr_code "$wbr_u" "$wbr_w" || bad "work-board-rules: $wbr_r states exit $wbr_w, which the usage text of $wbr_t does not"
  done
  bash "$wbr_t" </dev/null >/dev/null 2>&1; [ $? = 2 ] || bad "work-board-rules: $wbr_t with no argument must exit 2 (usage), as $wbr_r says"
  # 2 the refused targets of integrate are in the tool
  for wbr_w in $wbr_refused; do
    case "$wbr_w" in */) wbr_q="(^|[^a-z/-])$wbr_w" ;; *) wbr_q="(^|[^a-z/-])$wbr_w([^a-z-]|\$)" ;; esac
    grep -qE "$wbr_q" "$wbr_t" || bad "work-board-rules: $wbr_t does not name the refused target $wbr_w (work-board section 6 says integrate refuses it)"
  done
fi

# 6 a claim updated with a title alone keeps its paths (section 7 of the skill: what is left goes into the title)
if [ -f "$wbr_b" ]; then
  wbr_d="$(mktemp -d "${TMPDIR:-/tmp}/work-board-rules.XXXXXX")" || bad "work-board-rules: cannot make a temp folder"
  if [ -d "$wbr_d" ]; then
    if git -C "$wbr_d" init -q . 2>/dev/null && git -C "$wbr_d" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false commit -q --allow-empty -m 'chore: init' 2>/dev/null; then
      # the hours are set for each call: a WORK_BOARD_STALE_HOURS=0 of the caller would make every claim stale
      WORK_BOARD_STALE_HOURS=24 bash "$wbr_b" claim "$wbr_d" wbr-a --title 'first' src/a.ts lib/ >/dev/null 2>&1 || bad "work-board-rules: $wbr_b claim refused a new claim with two paths in an empty board"
      WORK_BOARD_STALE_HOURS=24 bash "$wbr_b" claim "$wbr_d" wbr-a --title 'first; left: the tests' >/dev/null 2>&1 || bad "work-board-rules: $wbr_b claim refused an update that gives a title alone"
      wbr_q="$(WORK_BOARD_STALE_HOURS=24 bash "$wbr_b" list "$wbr_d" 2>&1)"
      printf '%s\n' "$wbr_q" | grep -qE '^CLAIM wbr-a state=active .* paths=2 .*\| first; left: the tests$' || bad "work-board-rules: after an update with a title alone, list must show the new title and still paths=2; it printed: $(printf '%s' "$wbr_q" | tr '\n' '|')"
      WORK_BOARD_STALE_HOURS=24 bash "$wbr_b" overlap "$wbr_d" lib/x.ts >/dev/null 2>&1; [ $? = 5 ] || bad "work-board-rules: $wbr_b overlap must exit 5 for a path inside a folder another claim holds"
      WORK_BOARD_STALE_HOURS=24 bash "$wbr_b" release "$wbr_d" wbr-a >/dev/null 2>&1; [ -z "$(WORK_BOARD_STALE_HOURS=24 bash "$wbr_b" list "$wbr_d" 2>&1)" ] || bad "work-board-rules: after release, list must print nothing"
    else bad "work-board-rules: cannot make a scratch git repo"; fi
    rm -rf "$wbr_d"
  fi
fi
unset -f wbr_has wbr_sec wbr_usage wbr_code
unset wbr_s wbr_r wbr_b wbr_t wbr_f wbr_w wbr_h wbr_l wbr_n wbr_q wbr_c wbr_u wbr_d wbr_refused
