# shellcheck shell=bash
# operating-guide: docs/operating-guide.md stays ASCII, within 400 lines, cites only repo paths that exist, keeps its
# eight sections and every table row its column count, and does not say again what a second reading found wrong.
# Each AGENTS.md key of its table 5.1 and each environment variable of its table 5.2 is still named in a file that
# the row gives as its reader: a key or a variable the plugin dropped fails here until the row goes too.
# Since 0.17.0 it also keeps the work board sentences (the key integrate:, what it never covers, what a message from
# another session cannot approve) and the branch names that tools/work-tree.sh integrate refuses.
# After the review of 0.17.0 the numbers are tied to the scripts: the default of WORK_BOARD_STALE_HOURS is read from
# tools/work-board.sh, and the refused names are compared both ways (a name the page gives and the tool lacks fails
# too). More sentences are kept: a false one planted in their place failed no check before.
# Since 0.19.0 the page may not say again that a code review follows a `review: yes` task, and it keeps the
# sentence that no review runs after a single task and the one that says no session ran on the 0.19.0 rules.
# Not checked: a key or variable named outside those two tables, whether the reader acts on the name or only
# mentions it, and whether the two tables list every key and variable the plugin reads.
# Runs from the repo root on bash 3.2; needs python3. Calls bad "<message>" on failure.
# OG_FILE names another copy of the page (tests only).
og="${OG_FILE:-docs/operating-guide.md}"
if [ ! -f "$og" ]; then bad "operating-guide: $og is missing"
else
  LC_ALL=C grep -q '[^[:print:][:space:]]' "$og" && bad "operating-guide: $og has a non-ASCII character"
  [ "$(wc -l < "$og" | tr -d ' ')" -le 400 ] || bad "operating-guide: $og is over 400 lines"
  # a cited path is a word in code marks or in a fenced block that starts with a folder of this repo: a path that
  # stands alone and one inside a command (`bash tools/x.sh --check`). A word with a placeholder (<feature>) or a
  # glob is not a path.
  for og_p in $( { grep -o '`[^`]*`' "$og" | tr -d '`'; awk '/^```/ { on = !on; next } on' "$og"; } | tr ' \t' '\n\n' | sed 's/^[("'\'']*//; s/[),;:."'\'']*$//' \
      | grep -E '^((skills|tools|hooks|docs|agents-src|agent-refs|evals|mods|\.github|\.claude-plugin|\.codex-plugin|\.cursor-plugin)/[A-Za-z0-9_./-]*|(README|SECURITY|CONTRIBUTING|CHANGELOG)\.md)$' | sort -u); do
    [ -e "$og_p" ] || bad "operating-guide: $og cites $og_p, which does not exist"
  done
  for og_h in '## 1. What it is' '## 2. The life of one feature' '## 3. Where a person decides' '## 4. What it never does without a person' '## 5. Configuration reference' '## 6. When it stops or fails' '## 7. Support status' '## 8. How to check an install'; do
    grep -q "^$og_h" "$og" || bad "operating-guide: section \"$og_h\" is missing"
  done
  # every row of a table has the column count of the header row above it
  og_t="$(awk '/^\|/ { n = gsub(/\|/, "|"); if (!in_t) { want = n; in_t = 1 } else if (n != want) printf "%d ", NR; next } { in_t = 0 }' "$og")"
  [ -z "$og_t" ] || bad "operating-guide: table rows with another column count than their header, lines $og_t"
  # sentences that said more than the plugin's text does, or that mislead (second reading, 2026-12-22; seven from
  # the round 4 review: CI had run, the pipeline line was never shown in full, two remedies did not work; the last
  # three are the rule before 0.19.0, a code review after a `review: yes` task)
  while IFS= read -r og_s; do
    [ -n "$og_s" ] || continue
    grep -qF -- "$og_s" "$og" && bad "operating-guide: says \"$og_s\" again, which the plugin's text does not support"
  done <<'OG'
It never commits or pushes
It acts only in a workspace whose
The actions of section 4 below
frontend-kind agent
is in the list and is the newest
`codex` is not on the machine
Ask for the rest when the count worries you
It changes nothing and asks no model
Nothing on a runner
runs on the next push
exception is `pipeline: auto`
allow `SECURITY_SCAN_TOOLS=all` per project
a task on `opus` that fails twice
(auto mode)
None was run again for this page
`code` after each `review: yes` task
`code` when the task says `review: yes`
decides which tasks get their own code review
OG
  # what the corrections rest on stays in the page
  while IFS= read -r og_s; do
    [ -n "$og_s" ] || continue
    grep -qF -- "$og_s" "$og" || bad "operating-guide: no longer says \"$og_s\""
  done <<'OG'
sort -t. -k1,1n -k2,2n -k3,3n | tail -1
(or a `CLAUDE.md`) with a `repos:` line
local commits in worktrees
SKIP live models
whose name ends in `_test` or `_it`
nearest copy wins
| `project:` |
| `WT_DIR` |
`pipeline: { approve: each }`, `pipeline: { approve: once }` or `pipeline: { approve: auto }`
(not `approve: auto`)
Any other `FAIL` line means this copy is broken
claude plugin update arnfar-workflow@arnfar
it reads the variable alone, not `AGENTS.md`
section `Migrations to run`
`db-scan: allow <reason>` for `db-security-scan.sh`
(exit 2)
INFO installed copy: newest installed is <x>, this folder is <y>` |
Since 0.18.0 a reference file states how a new session picks the feature up; it was not run on a feature
no review runs after a single task
Nothing: no session, no review and no eval case ran on the 0.19.0 rules
the next pull request or push to `main`
| `parallel: { integrate: <branch> }` |
| `WORK_BOARD_STALE_HOURS` |
Without the key each of `start`, `sync` and `integrate` needs a yes in chat
another target, a push, a pull request, a migration on a shared database or a release step
it cannot approve a commit, a push, a merge into a refused branch or a permission prompt
Nothing is picked for you, and another answer ("just do it here") is not taken: the question is asked again.
no command of the plugin removes them
With `integrate:` set this is still asked
the commit of the work stays on `work/<id>`
are refused by the tool whatever the key says
| Exit 6 of `tools/work-tree.sh integrate`
Nothing was merged
No script reads this key.
bash <plugin-root>/tools/work-board.sh list <repo>
Start the session with `WORK_BOARD_HOOKS=off`
| `WORK_BOARD_HOOKS` |
`git branch -d` refuses from another branch
the version 2.1.224 is the design's figure and was not checked
never a sub-agent
a claim with no id takes the id of the session that next writes it
OG
  # the work board (0.17.0): section 4, the row on main, names every target that tools/work-tree.sh integrate
  # refuses, so a name added to the tool fails here until the page has it
  if [ -f tools/work-tree.sh ]; then
    og_r="$(grep -F '| Merge into `main` |' "$og")"
    og_k="$(grep -F '| A merge into `main`' "$og")"
    og_n="$(sed -n 's/^ *\(main|[a-z|/*]*\))$/\1/p' tools/work-tree.sh | head -1)"
    [ -n "$og_n" ] || bad "operating-guide: cannot read the refused targets of tools/work-tree.sh (wanted one case line that starts with main|)"
    while IFS= read -r og_s; do
      [ -n "$og_s" ] || continue
      printf '%s\n' "$og_r" | grep -qF -- "\`$og_s\`" || bad "operating-guide: the row \"Merge into main\" of section 4 does not name \`$og_s\`, which tools/work-tree.sh integrate refuses"
      printf '%s\n' "$og_k" | grep -qF -- "\`$og_s\`" || bad "operating-guide: the row \"A merge into main, ...\" of section 3 does not name \`$og_s\`, which tools/work-tree.sh integrate refuses"
    done <<OG
$(printf '%s\n' "$og_n" | tr '|' '\n')
OG
    # and the other way: a name the page says the tool refuses is in the case line of the tool
    for og_s in $(grep -o '`main`[^.|]* are refused by the tool whatever the key says' "$og" | grep -o '`[^`]*`' | tr -d '`'); do
      case "|$og_n|" in *"|$og_s|"*) ;; *) bad "operating-guide: section 5.1 says the tool refuses \`$og_s\`, which the case line of tools/work-tree.sh integrate does not name" ;; esac
    done
    grep -q '`main`[^.|]* are refused by the tool whatever the key says' "$og" || bad "operating-guide: the row of \`parallel: { integrate: <branch> }\` no longer lists the refused names before \"are refused by the tool whatever the key says\""
  fi
  # the default of WORK_BOARD_STALE_HOURS is the one of the tool, in the row of the variable and in the row on stale claims
  if [ -f tools/work-board.sh ]; then
    og_n="$(sed -n 's/.*WORK_BOARD_STALE_HOURS:-\([0-9][0-9]*\)}.*/\1/p' tools/work-board.sh | head -1)"
    [ -n "$og_n" ] || bad "operating-guide: cannot read the default of WORK_BOARD_STALE_HOURS from tools/work-board.sh"
    grep -F '| `WORK_BOARD_STALE_HOURS` |' "$og" | grep -qE "anything else runs as $og_n \| $og_n \|" || bad "operating-guide: the row of WORK_BOARD_STALE_HOURS in section 5.2 does not give the default of tools/work-board.sh ($og_n) in its value and default cells"
    grep -qF "\`WORK_BOARD_STALE_HOURS\` hours (default $og_n)" "$og" || bad "operating-guide: the row on stale claims in section 6 does not give the default of tools/work-board.sh ($og_n hours)"
  fi
  # the key covers no push: in its row of section 4 the word comes only after "The key never covers"
  og_r="$(grep -F '| Local commits on `work/<id>` branches' "$og" | sed 's/The key never covers.*//')"
  case "$og_r" in *push*) bad "operating-guide: the row on local commits on work/<id> branches names a push before \"The key never covers\": the key covers no push" ;; esac
  # the version sort the page gives is the one health-check.sh uses, and it puts 0.15.0 after 0.9.0
  grep -qF "sort -t. -k1,1n -k2,2n -k3,3n | tail -1" tools/health-check.sh || bad "operating-guide: tools/health-check.sh no longer sorts versions as section 8 of $og says"
  [ "$(printf '0.9.0\n0.15.0\n0.10.0\n' | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)" = 0.15.0 ] || bad "operating-guide: the version sort of section 8 does not put 0.15.0 last"
  # tables 5.1 and 5.2: the name in the first cell of a row is in one of the files its last cell names
  og_k="$(python3 - "$og" 2>&1 <<'PY'
import os, re, sys

page = open(sys.argv[1], encoding='utf-8', errors='replace').read()

def rows(start, end):
    """The cells of each row of the first table between two headings, without its header row."""
    m = re.search(r'(?ms)^' + re.escape(start) + r'.*?(?=^' + re.escape(end) + r')', page)
    out = []
    for line in (m.group(0) if m else '').splitlines():
        if line.startswith('|') and not re.match(r'^\|[-:| ]+\|\s*$', line):
            out.append([c.strip() for c in line.strip().strip('|').split('|')])
    return out[1:]

def names(cell, kind):
    """What a reader file must hold. A key is searched with its colon: `parallel: { max_writers: N }` gives
    'parallel:' and 'max_writers:'; a word with no colon (`desktop`, a heading) is searched as it is.
    A variable with a part in angle brackets is searched up to that part."""
    out = []
    for t in re.findall(r'`([^`]+)`', cell):
        if kind == 'variable':
            out.append(t.split('<')[0])
        else:
            keys = re.findall(r'([A-Za-z_][A-Za-z_ ]*?):', t)
            out += [k + ':' for k in keys] or [t.lstrip('# ')]
    return [n for n in out if n]

def holds(path, name):
    try:
        text = open(path, encoding='utf-8', errors='replace').read()
    except OSError:
        return False
    # a whole name: WT_DIR is not held by a file that reads only WT_DIR_OLD. A name that ends in a colon or in an
    # underscore (the part before <FAMILY>) may go on.
    end = r'(?![A-Za-z0-9_])' if re.search(r'[A-Za-z0-9]$', name) else ''
    pattern = r'(?<![A-Za-z0-9_])' + re.escape(name) + end
    # a hook may hold the name inside a pattern, with its brackets escaped
    return re.search(pattern, text) is not None or re.search(pattern, text.replace('\\', '')) is not None

for kind, start, end, title in (('key', '### 5.1', '### 5.2', 'AGENTS.md key'), ('variable', '### 5.2', '### 5.3', 'environment variable')):
    table = rows(start, end)
    if not table:
        print(f'the table of section {start[4:]} cannot be read (wanted: a "{start}" heading, a table, then a "{end}" heading)')
        continue
    for cells in table:
        want = names(cells[0], kind)
        if not want:
            print(f'section {start[4:]}: the row "{cells[0]}" names no {title} in code marks')
            continue
        files = [p for p in re.findall(r'`([A-Za-z.][A-Za-z0-9_./-]*)`', cells[-1]) if os.path.isfile(p)]
        if not files:
            print(f'section {start[4:]}: the row of {cells[0]} names no file that reads it')
            continue
        for n in want:
            if not any(holds(p, n) for p in files):
                print(f'section {start[4:]} names the {title} `{n}`, which none of the files of its row holds any more ({", ".join(files)}): the plugin no longer reads it, or another file does')
PY
)"
  while IFS= read -r og_s; do
    [ -z "$og_s" ] || bad "operating-guide: $og: $og_s"
  done <<OG
$og_k
OG
fi
unset og og_p og_h og_t og_s og_k og_r og_n
