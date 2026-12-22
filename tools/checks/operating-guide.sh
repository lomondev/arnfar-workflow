# shellcheck shell=bash
# operating-guide: docs/operating-guide.md stays ASCII, within 400 lines, cites only repo paths that exist, keeps its
# eight sections and every table row its column count, and does not say again what a second reading found wrong.
# Each AGENTS.md key of its table 5.1 and each environment variable of its table 5.2 is still named in a file that
# the row gives as its reader: a key or a variable the plugin dropped fails here until the row goes too.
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
  # sentences that said more than the plugin's text does, or that mislead (second reading, 2026-12-22; the last
  # seven from the round 4 review: CI had run, the pipeline line was never shown in full, two remedies did not work)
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
No skill states how a new session picks the feature up
the next pull request or push to `main`
OG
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
unset og og_p og_h og_t og_s og_k
