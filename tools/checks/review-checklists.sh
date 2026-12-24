# shellcheck shell=bash
# review-checklists: tools/skill-checklist.sh and the text that sends a code reviewer to it.
# A code reviewer reads the checklist of each listed skill, not the skill (review-standards speed rule 2, modes/code.md
# step 4), so every stack skill a reviewer can be given must have a checklist the tool finds, and a skill without
# one must be told apart (exit 3: the reviewer reads it in full). A skill outside this plugin (a project's or a
# user's own) was not checked line by line, so its checklist counts only when its heading says review.
# Runs from the repo root on bash 3.2; calls bad "<message>" on failure.
rcl_tool=tools/skill-checklist.sh
rcl_d="$(mktemp -d "${TMPDIR:-/tmp}/review-checklists.XXXXXX")" || bad "review-checklists: cannot make a temp folder"
# the stack skills a plan can list for a coding task; the last two are frozen files, read as they are.
# ui-audit: plan-fe and plan-mobile list it for every screen task. Since 0.19.0 the code review gate gives its
# reviewer no command for it (modes/code.md step 3, case f2 below); it stays in this list because its checklist is
# still what a code review that names the skill reads (skills/ui-audit/SKILL.md, section "Review checklist")
rcl_own="backend-standard backend-crud backend-request-response backend-error-validation backend-auth backend-postgres backend-events database-design database-security structured-logging frontend-standard frontend-ui nextjs-standard tanstack-query zod-schema zustand-store desktop-app ui-audit"
rcl_frozen="frontend-i18n expo-app"
if [ ! -f "$rcl_tool" ]; then
  bad "review-checklists: $rcl_tool is missing"
elif [ -d "$rcl_d" ]; then
  # a every stack skill gives a checklist: exit 0, its own path first, a Sections line, at least 5 rules,
  #   and every numbered line is that line of the file
  for rcl_s in $rcl_own $rcl_frozen; do
    rcl_f="skills/$rcl_s/SKILL.md"
    bash "$rcl_tool" "$rcl_f" > "$rcl_d/out" 2> "$rcl_d/err"; rcl_rc=$?
    [ "$rcl_rc" = 0 ] || { bad "review-checklists: $rcl_tool finds no checklist in $rcl_f (exit $rcl_rc): a reviewer would read the whole skill"; continue; }
    sed -n '1p' "$rcl_d/out" | grep -q "/skills/$rcl_s/SKILL\.md\$" || bad "review-checklists: line 1 for $rcl_s is not the path of its SKILL.md"
    sed -n '2p' "$rcl_d/out" | grep -q '^Sections: [0-9][0-9]* ' || bad "review-checklists: line 2 for $rcl_s is not the Sections line"
    rcl_n="$(grep -c -E '^ *[0-9]+	(- \[ \] |\| )' "$rcl_d/out")"
    [ "$rcl_n" -ge 5 ] || bad "review-checklists: the checklist of $rcl_s has $rcl_n rule lines (at least 5 expected)"
    rcl_why="$(awk -v f="$rcl_f" '
      BEGIN { while ((getline l < f) > 0) { n++; sub(/\r$/, "", l); src[n] = l } }
      NR > 2 && /^ *[0-9]+\t/ { i = $0; sub(/\t.*/, "", i); i += 0; t = $0; sub(/^[^\t]*\t/, "", t); seen++
        if (src[i] != t) { print "line " i " is not that line of the file"; exit } }
      END { if (!seen) print "no numbered line" }' "$rcl_d/out")"
    [ -z "$rcl_why" ] || bad "review-checklists: output for $rcl_s: $rcl_why"
  done
  # b the checklists this plugin may edit: every rule names where its detail is, and that place exists: a
  #   "section N" that is a "## N." heading of the skill (or of the skill named just before it), or, at the end
  #   of the line, a heading of the skill, a skill, a references/ file of the skill or "top of the skill".
  #   A checklist section stays short enough to be read in place of the skill (3,100 bytes)
  # shellcheck disable=SC2086
  python3 - "$rcl_tool" $rcl_own > "$rcl_d/out" 2>&1 <<'RCL'
import os, re, subprocess, sys
tool, names = sys.argv[1], sys.argv[2:]
def norm(x): return ' '.join(re.sub(r'[^a-z0-9]+', ' ', x.lower()).split())
def heads(skill):
    try: src = open(f'skills/{skill}/SKILL.md', encoding='utf-8').read()
    except OSError: return []
    src = re.sub(r'(?ms)^[ \t]*(```|~~~).*?^[ \t]*\1[^\n]*$', '', src)
    return re.findall(r'(?m)^###? +(.*)$', src)
def numbers(skill): return {m.group(1) for h in heads(skill) for m in [re.match(r'(\d+)\.', h)] if m}
for name in names:
    run = subprocess.run(['bash', tool, f'skills/{name}/SKILL.md'], capture_output=True, text=True, encoding='utf-8', errors='replace')
    if run.returncode != 0: continue          # case a reports it
    body = [re.sub(r'^ *\d+\t', '', l) for l in run.stdout.splitlines()[2:]]
    size = sum(len(l.encode('utf-8')) + 1 for l in body)
    if size > 3100: print(f'the checklist of {name} is {size} bytes (max 3100): a reviewer reads it in place of the skill')
    hs = heads(name)
    for l in body:
        if not re.match(r'(- \[ \] |\| )', l) or re.match(r'\| *(Smell|-)', l): continue
        why, cited = '', 0
        for m in re.finditer(r'(?:`([a-z0-9-]+)`,? )?sections? (\d+(?:(?:, | and )\d+)*)', l):
            other = m.group(1) if m.group(1) and os.path.isfile(f'skills/{m.group(1)}/SKILL.md') else None
            for n in re.findall(r'\d+', m.group(2)):
                cited += 1
                if n not in numbers(other or name): why = f'cites section {n}, which {other or name} does not have'
        if not cited:
            tail = re.search(r'\(([^()]*)\)(?: \|)?$', l)
            parts = [x.strip() for x in tail.group(1).split(', ')] if tail else []
            if not parts: why = 'names no section, heading or skill for the detail'
            for part in parts:
                bare = part.strip('`')
                if part == 'top of the skill' or os.path.isfile(f'skills/{bare}/SKILL.md'): continue
                if bare.startswith('references/') and os.path.isfile(f'skills/{name}/{bare}'): continue
                if norm(part) and any(f' {norm(part)} ' in f' {norm(h)} ' for h in hs): continue
                why = f'cites "{part}", which is no heading of the skill, no skill and no references/ file of it'
        if why: print(f'a checklist line of {name} {why}: {l[:60]}')
RCL
  while IFS= read -r rcl_l; do [ -z "$rcl_l" ] || bad "review-checklists: $rcl_l"; done < "$rcl_d/out"
  # c a skill with no checklist: nothing on stdout, one line on stderr, exit 3. A heading inside a code fence,
  #   or one in the front matter, is not a section (the sample has "## Review checklist" in both places).
  mkdir -p "$rcl_d/ws/.claude/skills/own-rules" "$rcl_d/ws/repo"
  rcl_p="$rcl_d/ws/.claude/skills/own-rules/SKILL.md"
  # shellcheck disable=SC2016
  printf -- '---\nname: own-rules\n## Review checklist\ndescription: x\n---\n\n# Own rules\n\n## 1. Rules\n\n- one\n\n```md\n## Review checklist\n- [ ] not a section\n```\n' > "$rcl_p"
  bash "$rcl_tool" "$rcl_p" > "$rcl_d/out" 2> "$rcl_d/err"; rcl_rc=$?
  { [ "$rcl_rc" = 3 ] && [ ! -s "$rcl_d/out" ] && [ "$(grep -c . "$rcl_d/err")" = 1 ] && grep -q '^NO CHECKLIST: ' "$rcl_d/err"; } || bad "review-checklists: a skill with no checklist must give exit 3, nothing on stdout and one NO CHECKLIST line on stderr (got exit $rcl_rc)"
  # c2 ui-audit keeps a section headed "## Review checklist" for a code review that names the skill, and the tool
  #   prints that section and none of the rest (the audit steps, the craft patterns and the page scripts). Until
  #   0.19.0 this list went to each frontend reviewer of the code review gate; that gate now gives no command for
  #   ui-audit (case f2), so the section is read only by a review that asks for it
  bash "$rcl_tool" skills/ui-audit/SKILL.md > "$rcl_d/out" 2>/dev/null; rcl_rc=$?
  [ "$rcl_rc" = 0 ] || bad "review-checklists: skills/ui-audit/SKILL.md has no checklist section (exit $rcl_rc): a code review that names the skill would read the whole skill"
  grep -q '^ *[0-9][0-9]*	## Review checklist$' "$rcl_d/out" || bad "review-checklists: the checklist section of ui-audit is not headed '## Review checklist'"
  grep -q 'querySelectorAll\|C12 monotonous\|^ *[0-9][0-9]*	## Report' "$rcl_d/out" && bad "review-checklists: the tool prints the page scripts, the craft patterns or the Report section of ui-audit as its checklist"
  rcl_n="$(grep -c -E '^ *[0-9]+	- \[ \] Steps? [0-9].*\((Steps|Steps, Report)\)$' "$rcl_d/out")"
  [ "$rcl_n" -ge 6 ] || bad "review-checklists: the checklist of ui-audit has $rcl_n lines that open with their step and end with the section (at least 6 expected)"
  # every step a checklist line names is a numbered step of the Steps section, and no rule of a step that a diff
  # can break is lost (step 5 once came without its reading order)
  rcl_why="$(awk '
    /^## / { sec = $0 }
    sec == "## Steps" && match($0, /^[0-9]+[a-z]?\. /) { have[substr($0, 1, RLENGTH - 2)] = 1 }
    sec == "## Review checklist" && /^- \[ \] Steps? / {
      l = $0; sub(/^- \[ \] Steps? /, "", l); sub(/:.*/, "", l); n = split(l, p, /, | and /)
      for (i = 1; i <= n; i++) if (!(p[i] in have)) print p[i] }' skills/ui-audit/SKILL.md | tr '\n' ' ')"
  [ -z "$rcl_why" ] || bad "review-checklists: the checklist of ui-audit names a step the Steps section does not have: $rcl_why"
  for rcl_w in 'accessible name' 'under the body size' '24 by 24' 'follows reading order' 'takes and returns focus' 'clips the focus ring' 'not color alone' 'tap alternative' 'a focused field' '4.5:1' 'at 320 px' 'never counts toward pass or fail'; do
    grep -qF -- "$rcl_w" "$rcl_d/out" || bad "review-checklists: the review checklist of ui-audit does not have the rule '$rcl_w' of its Steps"
  done
  # d a name is resolved as resolve-skill.sh does (the project's own skill, from the repo folder); with a build
  #   checklist beside a review checklist only the review one is printed; Windows line ends; real line numbers
  printf -- '---\nname: own-rules\ndescription: x\n---\r\n# Own rules\r\n\r\n## 1. Setup checklist\r\n\r\n- [ ] install\r\n\r\n## 2. Smells (review)\r\n\r\n| Smell | Fix |\r\n|---|---|\r\n| a | b |\r\n\r\n---\r\n\r\n## 3. Notes\r\n\r\nend\r\n' > "$rcl_p"
  bash "$rcl_tool" own-rules "$rcl_d/ws/repo" > "$rcl_d/out" 2> "$rcl_d/err"; rcl_rc=$?
  [ "$rcl_rc" = 0 ] || bad "review-checklists: a project skill given by name with the repo folder was not found (exit $rcl_rc)"
  sed -n '1p' "$rcl_d/out" | grep -q '/\.claude/skills/own-rules/SKILL\.md$' || bad "review-checklists: a name must resolve to the project's own skill first, as resolve-skill.sh does"
  sed -n '2p' "$rcl_d/out" | grep -qx 'Sections: 7 1. Setup checklist | 11 2. Smells (review) | 19 3. Notes' || bad "review-checklists: the Sections line of the sample skill is wrong: $(sed -n '2p' "$rcl_d/out")"
  { grep -q '^ *11	## 2\. Smells (review)$' "$rcl_d/out" && grep -q '^ *15	| a | b |$' "$rcl_d/out"; } || bad "review-checklists: the review checklist of the sample skill is not printed with its real line numbers"
  grep -q 'install\|## 3\. Notes\|^ *17	' "$rcl_d/out" && bad "review-checklists: the tool printed a build checklist, the next section or a trailing rule line"
  # d2 a project's own skill counts only with "review" in the heading: a setup or release checklist alone is
  #   exit 3 (read in full), by name and by path, with one NO CHECKLIST line
  printf -- '---\nname: own-rules\ndescription: x\n---\n\n# Own rules\n\n## 1. Rules\n\n- never round a line\n\n## 2. Release checklist\n\n- [ ] tag the build\n' > "$rcl_p"
  for rcl_s in own-rules "$rcl_p"; do
    bash "$rcl_tool" "$rcl_s" "$rcl_d/ws/repo" > "$rcl_d/out" 2> "$rcl_d/err"; rcl_rc=$?
    { [ "$rcl_rc" = 3 ] && [ ! -s "$rcl_d/out" ] && [ "$(grep -c . "$rcl_d/err")" = 1 ] && grep -q '^NO CHECKLIST: .*read the skill in full$' "$rcl_d/err"; } || bad "review-checklists: a project's own skill whose only checklist is not headed as a review checklist must give exit 3 and one NO CHECKLIST line (got exit $rcl_rc for $rcl_s): its rules would go unread"
  done
  # d3 inside a plugin folder (a copy of the two tools beside a skills/ folder) any checklist heading counts, also
  #   the plural; a name falls through to the plugin's skills; the Sections line lists "### " headings too
  mkdir -p "$rcl_d/pl/tools" "$rcl_d/pl/skills/rcl-sample"
  cp "$rcl_tool" tools/resolve-skill.sh "$rcl_d/pl/tools/"
  printf -- '---\nname: rcl-sample\ndescription: x\n---\n\n# Sample\n\n## Rules\n\n### Money\n\n- whole kip\n\n## Checklists\n\n- [ ] whole kip (Money)\n' > "$rcl_d/pl/skills/rcl-sample/SKILL.md"
  bash "$rcl_d/pl/tools/skill-checklist.sh" rcl-sample "$rcl_d/ws/repo" > "$rcl_d/out" 2> "$rcl_d/err"; rcl_rc=$?
  { [ "$rcl_rc" = 0 ] && sed -n '1p' "$rcl_d/out" | grep -q '/pl/skills/rcl-sample/SKILL\.md$' && sed -n '2p' "$rcl_d/out" | grep -qx 'Sections: 8 Rules | 10 Money | 14 Checklists' && grep -q '^ *16	- \[ \] whole kip (Money)$' "$rcl_d/out"; } || bad "review-checklists: a skill of the plugin folder, asked by name, must print its Checklists section and a Sections line with the sub-heading (got exit $rcl_rc: $(sed -n '2p' "$rcl_d/out"))"
  rm -f "$rcl_d/pl/tools/skill-checklist.sh" "$rcl_d/pl/tools/resolve-skill.sh" "$rcl_d/pl/skills/rcl-sample/SKILL.md"
  rmdir "$rcl_d/pl/skills/rcl-sample" "$rcl_d/pl/skills" "$rcl_d/pl/tools" "$rcl_d/pl" 2>/dev/null
  # e usage and a skill that does not exist
  bash "$rcl_tool" >/dev/null 2>&1; [ $? = 2 ] || bad "review-checklists: no argument should be a usage error (exit 2)"
  bash "$rcl_tool" a b c >/dev/null 2>&1; [ $? = 2 ] || bad "review-checklists: three arguments should be a usage error (exit 2)"
  bash "$rcl_tool" no-such-skill-here "$rcl_d/ws/repo" > "$rcl_d/out" 2>/dev/null; rcl_rc=$?
  { [ "$rcl_rc" = 1 ] && [ ! -s "$rcl_d/out" ]; } || bad "review-checklists: an unknown skill name should give exit 1 and nothing on stdout (got exit $rcl_rc)"
  bash "$rcl_tool" "$rcl_d/ws/nope/SKILL.md" >/dev/null 2>&1; [ $? = 1 ] || bad "review-checklists: a path with no file should give exit 1"
  # f the code review mode and the speed rules send the reviewer to the tool, and say what exit 3 means
  rcl_m=skills/review-standards/modes/code.md
  rcl_q="$(sed -n 's/.*these instructions: "\(.*\)"$/\1/p' "$rcl_m")"
  [ -n "$rcl_q" ] || bad "review-checklists: cannot read the quoted reviewer instructions of $rcl_m"
  for rcl_w in 'bash <plugin-root>/tools/skill-checklist.sh' 'every line of every checklist' 'exits 3' 'read that skill in full' 'only to confirm or cite a rule'; do
    printf '%s\n' "$rcl_q" | grep -qF -- "$rcl_w" || bad "review-checklists: the reviewer instructions of $rcl_m do not say '$rcl_w'"
  done
  printf '%s\n' "$rcl_q" | grep -qF 'tools/resolve-skill.sh ponytail-review' || bad "review-checklists: the reviewer instructions of $rcl_m do not say how to find the file of ponytail-review"
  printf '%s\n' "$rcl_q" | grep -qF 'NOT FOUND' || bad "review-checklists: the reviewer instructions of $rcl_m do not say what to do with a skill the command does not find"
  printf '%s\n' "$rcl_q" | grep -qF 'Read each listed skill by absolute path' && bad "review-checklists: $rcl_m still tells the reviewer to read each listed skill"
  sed -n '/^3\. Build the review brief/,/^4\. /p' "$rcl_m" | grep -qF 'tools/skill-checklist.sh' || bad "review-checklists: step 3 of $rcl_m does not put the checklist command in the brief"
  # f2 (0.19.0) ui-audit and motion-audit get no checklist command in a code brief: the plans use only their script
  #   checks, which the writing agent ran on the rendered page. Step 3 says so, the reviewer instructions say so, and
  #   the reviewer checks only that the Visual check section of the done file is filled; speed rule 2 and ui-audit
  #   say the same
  # shellcheck disable=SC2016
  for rcl_w in 'For each listed skill except `ponytail-review`, `ui-audit` and `motion-audit` the brief holds one command line' '`ui-audit` and `motion-audit` get no command: the plans use only their script checks, which the writing agent ran on the rendered page' 'the reviewer checks only that the `Visual check` section of the done file is filled'; do
    sed -n '/^3\. Build the review brief/,/^4\. /p' "$rcl_m" | grep -qF -- "$rcl_w" || bad "review-checklists: step 3 of $rcl_m does not say '$rcl_w' (no checklist command for ui-audit and motion-audit)"
  done
  # shellcheck disable=SC2016
  for rcl_w in '`ui-audit` and `motion-audit` have no command in the brief, also when a task lists them' 'do not go through their checklists and check only the `Visual check` section named below'; do
    printf '%s\n' "$rcl_q" | grep -qF -- "$rcl_w" || bad "review-checklists: the reviewer instructions of $rcl_m do not say '$rcl_w'"
  done
  # shellcheck disable=SC2016
  grep -F 'For a code review that names this skill' skills/ui-audit/SKILL.md | grep -qF 'The code review gate of `review-standards` does not give this list to its reviewer' || bad "review-checklists: the Review checklist section of skills/ui-audit/SKILL.md no longer says that the code review gate does not give the list to its reviewer (step 3 of $rcl_m)"
  # f3 (0.19.0, fix round of the review of the change) the one exception to f2: a page that was not rendered. The
  #   script checks did not run there, so without the checklist nobody goes through the ui-audit rules for that
  #   screen. Step 3 puts the ui-audit command into the brief when the Visual check section of the done file marks
  #   those checks `not checked`, the reviewer instructions say what a brief with that command means, and ui-audit
  #   says the same. Both ends: a command the reviewer is told to ignore, or an instruction for a command the
  #   orchestrator never writes, moves nothing
  # shellcheck disable=SC2016
  sed -n '/^3\. Build the review brief/,/^4\. /p' "$rcl_m" | grep -F '`ui-audit` and `motion-audit` get no command' | grep -qF 'The exception: when the `Visual check` section of the done file marks the `ui-audit` checks `not checked`, the page was not rendered, so the brief holds the `ui-audit` command like any other listed skill' || bad "review-checklists: step 3 of $rcl_m no longer puts the ui-audit command into the brief when the Visual check section marks the ui-audit checks 'not checked' (the page was not rendered, so the script checks did not run)"
  # shellcheck disable=SC2016
  printf '%s\n' "$rcl_q" | grep -qF 'When the brief does hold a `ui-audit` command, the page was not rendered, so go through that checklist.' || bad "review-checklists: the reviewer instructions of $rcl_m do not say what a brief with a ui-audit command means (the page was not rendered: go through that checklist)"
  # shellcheck disable=SC2016
  bash tools/review-instructions.sh code 2>/dev/null | grep -qF 'When the brief does hold a `ui-audit` command, the page was not rendered, so go through that checklist.' || bad "review-checklists: tools/review-instructions.sh code does not print the sentence about a brief that holds a ui-audit command (the reviewer agent reads its instructions through that tool)"
  # shellcheck disable=SC2016
  grep -F 'For a code review that names this skill' skills/ui-audit/SKILL.md | grep -qF 'The one exception: when the `Visual check` section of a done file marks the `ui-audit` checks `not checked`, the page was not rendered, and the brief of that code review holds the command for this list.' || bad "review-checklists: the Review checklist section of skills/ui-audit/SKILL.md does not name the one case in which the code review gate gives the list to its reviewer (a page that was not rendered: step 3 of $rcl_m)"
  grep -q '^4m\. .*8\. Smells' "$rcl_m" || bad "review-checklists: step 4m of $rcl_m does not name section 8. Smells of expo-app"
  # the two frozen skills have short checklists that cannot be edited: the mode carries what they leave out
  grep -q '^4m\. .*eas build' "$rcl_m" || bad "review-checklists: step 4m of $rcl_m does not carry the expo-app rules its section 8 leaves out"
  grep -q '^4i\. .*frontend-i18n.*t\.rich' "$rcl_m" || bad "review-checklists: step 4i of $rcl_m (the frontend-i18n rules its section 8 leaves out) is gone"
  grep -q '^4d\. .*11\. Review checklist.*5\. Security' "$rcl_m" || bad "review-checklists: step 4d of $rcl_m must name section 11 of desktop-app and send the reviewer to its section 5"
  # section 11 of desktop-app holds the rules of its sections 2, 5, 8 and 9 that step 4d once carried in a second copy:
  # the checklist the tool prints has each of them, and step 4d does not say them again
  bash "$rcl_tool" skills/desktop-app/SKILL.md > "$rcl_d/out" 2>/dev/null
  # shellcheck disable=SC2016
  for rcl_w in 'not in `AppManifest::commands`' 'A secret in `tauri.conf.json`, the frontend bundle, an event or a deep link' 'under `gen/` or `icons/`' 'outside `tauri.<platform>.conf.json`' 'with no Rust unit test'; do
    grep -qF -- "$rcl_w" "$rcl_d/out" || bad "review-checklists: the review checklist of desktop-app (section 11) does not have the rule '$rcl_w'"
  done
  # shellcheck disable=SC2016
  for rcl_w in 'unit test' '`gen/`' 'icons/' 'tauri.<platform>.conf.json' 'AppManifest'; do
    grep '^4d\. ' "$rcl_m" | grep -qF -- "$rcl_w" && bad "review-checklists: step 4d of $rcl_m says '$rcl_w' again: that rule lives in section 11 of desktop-app, one home per rule"
  done
  # the same for the four rules section 11 held before those rows came (wrapper, arguments, error enum, release): the
  # checklist has a row for each, references/electron.md says the first three in Electron's words, and step 4d, which
  # sends the reviewer to both, does not say them a second time
  # shellcheck disable=SC2016
  for rcl_w in 'outside `src/core/native/`' 'unchecked in a command' 'a `String` error' 'updater key or release build'; do
    grep -qF -- "$rcl_w" "$rcl_d/out" || bad "review-checklists: the review checklist of desktop-app (section 11) does not have the rule '$rcl_w', which step 4d of $rcl_m leaves to it"
  done
  for rcl_w in 'typed wrapper per function in `src/core/native/' 'validates its arguments before use' 'error shape'; do
    grep -qF -- "$rcl_w" skills/desktop-app/references/electron.md || bad "review-checklists: skills/desktop-app/references/electron.md does not say '$rcl_w', which step 4d of $rcl_m leaves to it for an Electron diff"
  done
  grep '^4d\. ' "$rcl_m" | grep -qF 'for Electron pass `references/electron.md`' || bad "review-checklists: step 4d of $rcl_m does not pass references/electron.md of desktop-app for an Electron diff"
  for rcl_w in 'typed wrapper' 'validates its arguments' 'error enum' 'updater key'; do
    grep '^4d\. ' "$rcl_m" | grep -qF -- "$rcl_w" && bad "review-checklists: step 4d of $rcl_m says '$rcl_w': section 11 of desktop-app has that rule (references/electron.md for Electron), one home per rule"
  done
  # two rows of section 11 once said more than their section (tenant data in a deep link or the config file, a token
  # in an event under section 3): each names the places its section names and no other, and the token row no longer
  # repeats what the secret row says
  rcl_s3="$(sed -n '/^## 3\. /,/^## 4\. /p' skills/desktop-app/SKILL.md)"; rcl_s4="$(sed -n '/^## 4\. /,/^## 5\. /p' skills/desktop-app/SKILL.md)"
  rcl_s5="$(sed -n '/^## 5\. /,/^## 6\. /p' skills/desktop-app/SKILL.md)"; rcl_s11="$(sed -n '/^## 11\. /,/^## 12\. /p' skills/desktop-app/SKILL.md)"
  # shellcheck disable=SC2016
  { printf '%s\n' "$rcl_s11" | grep -qxF '| A token in `localStorage`, `store` or a plain file | section 3 |' && printf '%s\n' "$rcl_s3" | grep -qF 'never in `localStorage`, the `store` plugin or a plain file'; } || bad "review-checklists: the token row of desktop-app section 11 and the sentence of section 3 no longer name the same three places (localStorage, the store plugin, a plain file)"
  # shellcheck disable=SC2016
  { printf '%s\n' "$rcl_s11" | grep -qxF '| A secret in `tauri.conf.json`, the frontend bundle, an event or a deep link; tenant data in an event | sections 4, 5 |' && printf '%s\n' "$rcl_s5" | grep -qF 'Nothing secret in `tauri.conf.json`, the frontend bundle, an event or a deep link.' && printf '%s\n' "$rcl_s4" | grep -qF 'never a secret or tenant data'; } || bad "review-checklists: the secret row of desktop-app section 11 does not say what sections 4 and 5 say (a secret in tauri.conf.json, the frontend bundle, an event or a deep link; tenant data in an event)"
  printf '%s\n' "$rcl_s11" | grep -q 'tenant data in an event, deep link\|or an event | section 3 |' && bad "review-checklists: a row of desktop-app section 11 is wider than its section again (tenant data in a deep link or the config file, or a token in an event under section 3)"
  grep '^4d\. ' "$rcl_m" | grep -qF 'has its menu item and shortcut' || bad "review-checklists: step 4d of $rcl_m lost 'every action of the Commands table has its menu item and shortcut', which no row of section 11 says"
  # g step 3 of the mode: the database scan counts as evidence only when its last line says every named file was read
  #   (a file list passed as one argument was read as one missing file and the scan passed with nothing read)
  rcl_b="$(sed -n '/^3\. Build the review brief/,/^4\. /p' "$rcl_m" | grep -F 'tools/db-security-scan.sh')"
  # shellcheck disable=SC2016
  for rcl_w in 'one argument per file' 'without test files and deleted files' '`db-security-scan: <b> blocking, <w> warnings, <r> of <n> named files read`' 'is not evidence' 'run it again'; do
    printf '%s\n' "$rcl_b" | grep -qF -- "$rcl_w" || bad "review-checklists: step 3 of $rcl_m (the db-security-scan line of the brief) does not say '$rcl_w'"
  done
  # the scanner prints the last line that step 3 quotes: one of two named files read when the other path is wrong
  mkdir -p "$rcl_d/be/src" && printf 'export const ok = 1;\n' > "$rcl_d/be/src/a.ts"
  rcl_l="$(bash tools/db-security-scan.sh "$rcl_d/be" src/a.ts src/nope.ts 2>/dev/null | tail -1)"
  [ "$rcl_l" = 'db-security-scan: 0 blocking, 0 warnings, 1 of 2 named files read' ] || bad "review-checklists: tools/db-security-scan.sh with one good and one wrong path ends with '$rcl_l', not with the '<r> of <n> named files read' line step 3 of $rcl_m tells the orchestrator to read"
  # step 3 tells the orchestrator to leave out test files and files that are not .ts, .tsx, .js or .mjs because the
  # scanner counts each of them as not read: if it stops doing so, that sentence of step 3 goes
  printf 'test("a", () => {});\n' > "$rcl_d/be/src/a.test.ts"; printf '{}\n' > "$rcl_d/be/package.json"
  rcl_l="$(bash tools/db-security-scan.sh "$rcl_d/be" src/a.ts src/a.test.ts package.json 2>/dev/null | tail -1)"
  [ "$rcl_l" = 'db-security-scan: 0 blocking, 0 warnings, 1 of 3 named files read' ] || bad "review-checklists: tools/db-security-scan.sh with a source file, a test file and package.json ends with '$rcl_l': step 3 of $rcl_m says a named test file or other file counts as not read, so change that sentence or the scanner"
  # g2 the proof section of database-security says the same about a file list as step 3 does: one file per argument, the
  #   last line, and exit 3 for a run that read none of the named files (shown here on a test file and a wrong path)
  rcl_b="$(sed -n '/^## 9\. Proof/,/^## Checklist/p' skills/database-security/SKILL.md | grep -F 'tools/db-security-scan.sh')"
  # shellcheck disable=SC2016
  for rcl_w in 'One file per argument.' 'its last line ends with `<r> of <n> named files read`' 'has a `SKIP` line' 'Exit 3 means files were named and none was read' 'it is not a pass'; do
    printf '%s\n' "$rcl_b" | grep -qF -- "$rcl_w" || bad "review-checklists: section 9 of skills/database-security/SKILL.md (the scan line) does not say '$rcl_w'"
  done
  bash tools/db-security-scan.sh "$rcl_d/be" src/a.test.ts src/nope.ts > "$rcl_d/out" 2>/dev/null; rcl_rc=$?
  { [ "$rcl_rc" = 3 ] && [ "$(tail -1 "$rcl_d/out")" = 'db-security-scan: 0 blocking, 0 warnings, 0 of 2 named files read' ] && [ "$(grep -c '^SKIP ' "$rcl_d/out")" = 2 ]; } || bad "review-checklists: tools/db-security-scan.sh with a test file and a wrong path gives exit $rcl_rc and '$(tail -1 "$rcl_d/out")': section 9 of database-security says exit 3, a SKIP line per file and '0 of 2 named files read'"
  # g3 an allow comment: both scanners skip the line and print nothing for it, so no reviewer saw a BLOCK to weigh and
  #   nobody was told to judge the reason. Step 3 puts the allow lines in the brief and says who judges them (the
  #   security reviewer when that mode runs, else the code reviewer), and the reviewer instructions say what to do
  # shellcheck disable=SC2016
  printf 'export const q = (x: string) => sql.raw(x);\nexport const r = (x: string) => sql.raw(x); // db-scan: allow x comes from the allowlist\n' > "$rcl_d/be/src/raw.ts"
  bash tools/db-security-scan.sh "$rcl_d/be" src/raw.ts > "$rcl_d/out" 2>/dev/null
  { grep -q '^BLOCK sql-raw src/raw\.ts:1:' "$rcl_d/out" && ! grep -q 'src/raw\.ts:2:' "$rcl_d/out"; } || bad "review-checklists: tools/db-security-scan.sh no longer blocks sql.raw on line 1 while it prints nothing for line 2 with 'db-scan: allow': step 3 of $rcl_m (the allow lines in the brief) rests on that"
  rcl_b="$(sed -n '/^3\. Build the review brief/,/^4\. /p' "$rcl_m")"
  # shellcheck disable=SC2016
  for rcl_w in '`rg -H -n -o '"'"'db-scan: allow[^*]*'"'"' <the same files>`' 'the code reviewer judges each reason' '`rg -H -n -o '"'"'sec-scan: allow[^*]*'"'"' <the changed files>`' 'cut at the first `*`: never the code before it or after a `/* */` comment' 'one line that says who judges those reasons: the `security` reviewer when that mode runs for this feature' 'otherwise the final `code` reviewer of the role' 'A reason is never accepted unread'; do
    printf '%s\n' "$rcl_b" | grep -qF -- "$rcl_w" || bad "review-checklists: step 3 of $rcl_m does not say '$rcl_w' (who judges a 'db-scan: allow' or 'sec-scan: allow' reason)"
  done
  printf '%s\n' "$rcl_b" | grep -F 'tools/security-scan.sh' | grep -qF 'a run that exits 3 read none of the paths it was given, so it is not evidence' || bad "review-checklists: step 3 of $rcl_m does not say that a security scan that exits 3 read nothing and is not evidence"
  # the allow lines are listed with a pattern that stops at the first "*": with "allow.*" the brief got the code that
  # follows a /* */ comment on the same line, a secret included (step 3 said "never the rest of the line"). Run here
  # when rg is on the machine: the reason is printed, the code before the comment and after it is not
  printf '%s\n' "$rcl_b" | grep -q "scan: allow\.\*'" && bad "review-checklists: step 3 of $rcl_m lists the allow lines with 'allow.*' again, which prints the code after a /* */ comment into the brief (use 'allow[^*]*')"
  if command -v rg >/dev/null 2>&1; then
    printf 'const a = k1(); // sec-scan: allow fixture value\nrun(k2) /* sec-scan: allow checked */ ; const k = "%s";\n' 'not-for-the-brief' > "$rcl_d/be/src/allow.ts"
    rcl_l="$(cd "$rcl_d/be" && rg -H -n -o 'sec-scan: allow[^*]*' src/allow.ts src/a.ts 2>/dev/null)"
    { printf '%s\n' "$rcl_l" | grep -qx 'src/allow.ts:1:sec-scan: allow fixture value' && printf '%s\n' "$rcl_l" | grep -q '^src/allow.ts:2:sec-scan: allow checked *$' && ! printf '%s\n' "$rcl_l" | grep -q 'not-for-the-brief\|k1\|k2' && [ "$(printf '%s\n' "$rcl_l" | grep -c .)" = 2 ]; } || bad "review-checklists: the rg command of step 3 of $rcl_m no longer prints file, line and reason only for the two allow lines of a sample (got: $(printf '%s' "$rcl_l" | tr '\n' '|'))"
    rm -f "$rcl_d/be/src/allow.ts"
  fi
  # exit 3 can also be right (every changed file is one the scan leaves out): then nothing can be run again, and the scan
  # is reported as not run, as parallel.md section 4 step 6 says; the security mode says the same for its own scan
  # shellcheck disable=SC2016
  printf '%s\n' "$rcl_b" | grep -F 'tools/security-scan.sh' | grep -qF 'a scan that still reads nothing goes under not checked as `not run`, with its `SKIP` lines' || bad "review-checklists: step 3 of $rcl_m does not say what happens to a security scan that still exits 3 after the paths were corrected (not checked, as 'not run', with its SKIP lines)"
  # shellcheck disable=SC2016
  grep '^3\. Scan:' skills/review-standards/modes/security.md | grep -F 'exits 3 and says so: its output is not evidence.' | grep -F 'Correct a wrong path or an empty list and run it again' | grep -qF 'when every path is one the scan always leaves out, the run stays as it is: its `SKIP` lines are in the brief and the reviewer lists those paths under `Not checked:`' || bad "review-checklists: step 3 of skills/review-standards/modes/security.md does not say what to do with a scan that exits 3 (correct a wrong path and run again; paths the scan always leaves out go under Not checked)"
  printf '%s\n' "$rcl_b" | grep -q 'unless its `[a-z]*-scan: allow` reason holds' && bad "review-checklists: step 3 of $rcl_m says again that a BLOCK stands 'unless its allow reason holds': the scanners print no BLOCK for such a line, so say who reads the allow lines"
  # shellcheck disable=SC2016
  for rcl_w in 'print nothing for a line that carries `db-scan: allow <reason>` or `sec-scan: allow <reason>`' 'read the line and judge the reason' 'A reason that does not hold on a line the diff adds or edits is a blocker' 'only when the brief says the `security` review judges them'; do
    printf '%s\n' "$rcl_q" | grep -qF -- "$rcl_w" || bad "review-checklists: the reviewer instructions of $rcl_m do not say '$rcl_w' (the allow reasons a scanner skipped)"
  done
  grep '^4\. Brief:' skills/review-standards/modes/security.md | grep -qF 'a `sec-scan: allow` reason in the diff' || bad "review-checklists: step 4 of skills/review-standards/modes/security.md no longer hands the 'sec-scan: allow' reasons to the security reviewer, which step 3 of $rcl_m relies on"
  # g4 (0.19.0) one owner per check between the code review and the security and ux reviews. The orchestrator writes
  #   one line into the code brief for each review that runs beside it; the code reviewer reads what that line means
  #   in the instructions tools/review-instructions.sh prints. Both ends must name the same line, word for word: a
  #   line that only one end knows moves no check (the code reviewer checks all of it) or drops one (nobody does).
  #   The security and ux modes name their line too, and for a desktop diff step 4d carries the security line
  for rcl_w in 'Security review: runs for this feature' 'UX review: runs for this feature'; do
    printf '%s\n' "$rcl_b" | grep -F 'written by the orchestrator' | grep -qF -- "\`$rcl_w\`" || bad "review-checklists: step 3 of $rcl_m does not tell the orchestrator to write the line '$rcl_w' into the code brief"
    printf '%s\n' "$rcl_q" | grep -qF -- "When the brief has the line \`$rcl_w\`, that review owns these checks" || bad "review-checklists: the reviewer instructions of $rcl_m do not say what the code reviewer leaves out 'When the brief has the line \`$rcl_w\`'"
    bash tools/review-instructions.sh code 2>/dev/null | sed -n 2p | grep -qF -- "When the brief has the line \`$rcl_w\`" || bad "review-checklists: tools/review-instructions.sh code does not print the sentence about the brief line '$rcl_w' (the reviewer agent reads its instructions through that tool)"
  done
  # shellcheck disable=SC2016
  printf '%s\n' "$rcl_b" | grep -F 'Security review: runs for this feature' | grep -F 'when `agent-workflow` §4b calls for the `security` mode' | grep -F 'when §4b calls for the `ux` mode on the built screens' | grep -qF 'Without the line the code reviewer checks all of it' || bad "review-checklists: step 3 of $rcl_m does not say when each owner line is written (agent-workflow section 4b calls for that review) and that without the line the code reviewer checks all of it"
  # shellcheck disable=SC2016
  printf '%s\n' "$rcl_q" | grep -qF 'The rest stays yours' || bad "review-checklists: the reviewer instructions of $rcl_m no longer say what stays with the code reviewer when the security review runs ('The rest stays yours')"
  # shellcheck disable=SC2016
  bash tools/review-instructions.sh code 4d 2>/dev/null | grep '^Added by step 4d: ' | grep -F 'When the brief has the line `Security review: runs for this feature`, that review owns what its checklist holds of section 5' | grep -F 'security-tauri.md' | grep -qF 'security-electron.md' || bad "review-checklists: step 4d of $rcl_m, as tools/review-instructions.sh prints it, does not leave the section 5 items of the desktop security checklists to the security review 'When the brief has the line \`Security review: runs for this feature\`'"
  # shellcheck disable=SC2016
  grep -qF 'each `code` brief of the feature carries the line `Security review: runs for this feature`' skills/review-standards/modes/security.md || bad "review-checklists: skills/review-standards/modes/security.md does not name the line 'Security review: runs for this feature' that step 3 of $rcl_m writes into the code briefs"
  # shellcheck disable=SC2016
  grep -qF 'carries the line `UX review: runs for this feature`' skills/review-standards/modes/ux.md || bad "review-checklists: skills/review-standards/modes/ux.md does not name the line 'UX review: runs for this feature' that step 3 of $rcl_m writes into a code brief"
  # the checklists the security line sends to are files of the skill
  for rcl_w in security-api.md security-tauri.md security-electron.md; do
    [ -f "skills/review-standards/references/$rcl_w" ] || bad "review-checklists: skills/review-standards/references/$rcl_w is missing, and the code reviewer leaves checks to the security review because that checklist holds them"
  done
  # g5 (0.19.0, fix round of the review of the change) each item the reviewer instructions leave to the security
  #   review is held by the checklist of the platform it is left for: an item with no checklist line has no owner,
  #   because the security reviewer reads the checklists of its platforms and no other. One line per item as step 4
  #   stands: the checklist file, then the words that checklist must hold. A secret in a log line is left only for
  #   a backend or Expo diff and `dangerouslySetInnerHTML` only for a Next.js diff, since no other checklist holds
  #   them (the first wording of 0.19.0 left both for every platform, and no check saw it), and the guard and the
  #   permission rule only for a backend route: the instructions must keep saying so
  rcl_cl=skills/review-standards/references
  while IFS='|' read -r rcl_f rcl_w; do
    [ -n "$rcl_f" ] || continue
    grep -qF -- "$rcl_w" "$rcl_cl/$rcl_f" 2>/dev/null || bad "review-checklists: $rcl_cl/$rcl_f no longer holds '$rcl_w', which step 4 of $rcl_m leaves to the security review: give the check back to the code reviewer there, or put the line back"
  done <<'RCL'
security-api.md|a read, update or delete by id is filtered by the tenant the guard verified
security-api.md|every new route has its permission rule
security-api.md|a body cannot set tenant, actor, role or status
security-api.md|no stack or driver message in a response
security-api.md|no skipped certificate check
security-next.md|no skipped certificate check
security-expo.md|no disabled certificate validation
security-tauri.md|no connection skips certificate verification
security-electron.md|no connection skips certificate verification
security-api.md|No token in a URL or a log
security-expo.md|no token or personal data in console output
security-next.md|no secret-looking name behind `NEXT_PUBLIC_`
security-expo.md|no secret-looking `EXPO_PUBLIC_*`
security-next.md|`"use server"` in a template-based repo is a violation by itself
security-next.md|`dangerouslySetInnerHTML` only through the repo's sanitizer
security-next.md|[`web-storage-secret`] no token, password or secret is written to `localStorage` or `sessionStorage`
security-expo.md|[`expo-asyncstorage-secret`] tokens and secrets go only through the repo's `core/auth/storage`
security-tauri.md|[`web-storage-secret`] the token is kept in the OS keychain or the secure store plugin
security-electron.md|[`web-storage-secret`] the renderer keeps no token, password or secret in `localStorage` or `sessionStorage`
RCL
  # shellcheck disable=SC2016
  for rcl_w in 'a token, password or secret in a log line of a backend or Expo diff' '`dangerouslySetInnerHTML` in a Next.js diff' 'the identity guard and the permission rule of a backend route'; do
    printf '%s\n' "$rcl_q" | grep -qF -- "$rcl_w" || bad "review-checklists: the reviewer instructions of $rcl_m no longer say '$rcl_w': the item is left to the security review only where a security checklist holds it"
  done
  # g6 (0.19.0, second fix round) what stays with the code reviewer beside a left-out item, the rule that makes a
  #   left-out item more than a lead for the security reviewer, and who gets no brief line: lose one of these
  #   sentences and a check has no owner again, with every other check of this file still passing
  # shellcheck disable=SC2016
  for rcl_w in 'a client-side gate stays yours' 'a `BLOCK` of `db-security-scan` in your brief stays yours' 'in any other file they stay yours'; do
    printf '%s\n' "$rcl_q" | grep -qF -- "$rcl_w" || bad "review-checklists: the reviewer instructions of $rcl_m no longer say '$rcl_w': that part of a check left to another review stays with the code reviewer, and no other review holds it"
  done
  # shellcheck disable=SC2016
  bash tools/review-instructions.sh security 2>/dev/null | grep -qF 'A check the `code` review leaves to this mode is a rule, not a lead' || bad "review-checklists: the security reviewer's instructions no longer say that a check the code review leaves to this mode is a rule, not a lead: the 0.8 limit and the precedents would drop checks the code reviewer no longer makes"
  # shellcheck disable=SC2016
  bash tools/review-instructions.sh code 4d 2>/dev/null | grep '^Added by step 4d: ' | grep -qF 'of section 5 keep a permission the feature does not call, a remote URL, remote `frontendDist` or remote window with no reason recorded in the plan' || bad "review-checklists: step 4d of $rcl_m no longer keeps with the code reviewer what the desktop security checklists do not hold of desktop-app section 5 (a permission the feature does not call, a remote URL with no recorded reason)"
  # shellcheck disable=SC2016
  for rcl_w in 'has neither line' 'gets no `Security review:` line' 'write neither line into its brief and do not split the repo into groups'; do
    printf '%s\n' "$rcl_b" | grep -F 'written by the orchestrator' | grep -qF -- "$rcl_w" || bad "review-checklists: step 3 of $rcl_m no longer says '$rcl_w' in the bullet of the two brief lines: a code review that no security or ux review runs beside would leave checks out"
  done
  rm -f "$rcl_d/be/src/a.ts" "$rcl_d/be/src/a.test.ts" "$rcl_d/be/src/raw.ts" "$rcl_d/be/package.json"; rmdir "$rcl_d/be/src" "$rcl_d/be" 2>/dev/null
  # h the cap of speed rule 3: blockers and security findings are never cut, the rest fills the list up to 10, and a
  #   cut is counted in one last line (a reviewer once added a section of its own for what the cap left out)
  rcl_r="$(grep '^3\. \*\*Violations only' skills/review-standards/SKILL.md)"
  # shellcheck disable=SC2016
  for rcl_w in 'Every blocker and every security finding is listed, whatever the count' 'up to 10 items in all, most severe first' '`Left out: ' 'no other section'; do
    printf '%s\n' "$rcl_r" | grep -qF -- "$rcl_w" || bad "review-checklists: speed rule 3 of review-standards does not say '$rcl_w'"
  done
  printf '%s\n' "$rcl_r" | grep -qi 'at most 10 items' && bad "review-checklists: speed rule 3 of review-standards still caps every finding at 10 items"
  # no mode words the cap as "at most 10": a reviewer gets the text its mode quotes, and with those words alone it cut
  # blockers and security findings without a line (modes/security.md and modes/ux.md once said it). plan.md has no
  # reviewer and uses the words for another thing
  rcl_w="$(grep -il 'at most 10' skills/review-standards/modes/*.md | grep -v '/plan\.md$' | tr '\n' ' ')"
  [ -z "$rcl_w" ] || bad "review-checklists: ${rcl_w}word the cap as 'at most 10' again: say what speed rule 3 says (every blocker and every security finding listed, a cut counted in a 'Left out:' line)"
  # the ux reviewer: every blocker, majors up to 10 in all, the Left out line; minors and nits stay out
  rcl_x="$(sed -n 's/.*these instructions: "\(.*\)"$/\1/p' skills/review-standards/modes/ux.md)"
  # shellcheck disable=SC2016
  for rcl_w in 'List every blocker, whatever the count' 'majors fill the list up to 10 items in all, most severe first' '`Left out: <n> major`' 'add no other section for them' 'A finding you rate Minor or Nit'; do
    printf '%s\n' "$rcl_x" | grep -qF -- "$rcl_w" || bad "review-checklists: the reviewer instructions of skills/review-standards/modes/ux.md do not say '$rcl_w' (the cap of speed rule 3)"
  done
  # the security reviewer: every line is a security finding, so nothing is cut and there is no Left out line
  rcl_x="$(sed -n 's/.*these instructions: "\(.*\)"$/\1/p' skills/review-standards/modes/security.md)"
  # shellcheck disable=SC2016
  for rcl_w in 'List every finding, worst first, whatever the count' 'no cap cuts one' 'has no `Left out:` line'; do
    printf '%s\n' "$rcl_x" | grep -qF -- "$rcl_w" || bad "review-checklists: the reviewer instructions of skills/review-standards/modes/security.md do not say '$rcl_w' (speed rule 3: every security finding is listed)"
  done
  printf '%s\n' "$rcl_x" | grep -qi 'lines, worst first' && bad "review-checklists: skills/review-standards/modes/security.md caps the number of lines of a security report again"
  # in Arnfar platform mode the report ends with the verdict line, and speed rule 3 says it ends with the Left out line:
  # arnfar-platform section 6 says which one is last
  # shellcheck disable=SC2016
  sed -n '/^## 6\. /,/^## 7\. /p' skills/arnfar-platform/SKILL.md | grep -F 'Verdict line:' | grep -F 'It is the last line of the report.' | grep -qF '`Left out: <n> major, <n> minor` line closes the findings and sits directly above the verdict line, never below it' || bad "review-checklists: section 6 of arnfar-platform does not say where the 'Left out:' line goes relative to the verdict line (directly above it; the verdict line is last)"
  # shellcheck disable=SC2016
  for rcl_w in 'every blocker and every security finding, whatever the count' 'up to 10 items in all' '`Left out: <n> major`' 'no other section'; do
    printf '%s\n' "$rcl_q" | grep -qF -- "$rcl_w" || bad "review-checklists: the reviewer instructions of $rcl_m do not say '$rcl_w' (the cap of speed rule 3)"
  done
  rcl_r="$(grep '^2\. \*\*Read only what is named' skills/review-standards/SKILL.md)"
  for rcl_w in 'tools/skill-checklist.sh' 'exits 3' 'read in full' 'ponytail-review' 'headed as a review checklist'; do
    printf '%s\n' "$rcl_r" | grep -qF -- "$rcl_w" || bad "review-checklists: speed rule 2 of review-standards does not say '$rcl_w'"
  done
  rm -f "$rcl_d/out" "$rcl_d/err" "$rcl_p"
  rmdir "$rcl_d/ws/.claude/skills/own-rules" "$rcl_d/ws/.claude/skills" "$rcl_d/ws/.claude" "$rcl_d/ws/repo" "$rcl_d/ws" 2>/dev/null
fi
rmdir "$rcl_d" 2>/dev/null
