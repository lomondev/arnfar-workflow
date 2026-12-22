#!/usr/bin/env bash
# db-security-scan.sh <backend folder> [file...]: grep tripwire for the database mistakes of skills/database-security.
# With files (paths relative to the folder, such as the files of a diff) only those are scanned; without, the whole folder.
# One file per argument. An argument that holds several lines (a list passed as "$FILES", or unquoted from zsh, which does
# not split a variable) is one file per line. A line that names no file and holds a space or a tab is cut at them.
# A named folder is scanned like the whole folder is: every file below it. A named path at or below a folder the scan
# leaves out (tests, __tests__, test-support, node_modules, dist, build, coverage, .git) is not read, as in a whole-folder scan.
# Prints "BLOCK|WARN <rule> <file>:<line>: <text>", and for a named path that was not read "SKIP <path>: no such file under
# <folder>" (a wrong path, or a deleted file) or "SKIP <path>: not scanned, <why>".
# Last line: "db-security-scan: <b> blocking, <w> warnings", and with named files
# "db-security-scan: <b> blocking, <w> warnings, <r> of <n> named files read".
# Exit 1 on any BLOCK, 2 on a bad argument, 3 when files were named and none of them was read (nothing was checked, so it
# is not a pass; an empty file list counts: "0 of 0 named files read", the whole folder is not scanned in its place), 0 otherwise.
# A line carrying "db-scan: allow <reason>" is skipped. Tests, node_modules and build output are not scanned.
# Raw SQL in scripts/ and database/ (hand-written migrations) and dev passwords for localhost are WARN, not BLOCK.
# A file whose name holds a line break is not read: "SKIP <name with ? for the break>: not scanned, a line break in the file name".
# No printed line ends inside a character: a line is cut at 220 bytes, less the bytes of a character the cut would split.
# It reads one line at a time: exit 0 means no BLOCK line was printed (WARN lines may be), not that the code is safe.
dir="${1:-}"; [ -d "$dir" ] || { echo "usage: db-security-scan.sh <backend folder> [file...]" >&2; exit 2; }
cd "$dir" || exit 2
shift
given=$#  # 0: scan the whole folder
block=0; warn=0
tmp="$(mktemp -d)" || exit 2
trap 'rm -rf "$tmp"' EXIT
# A reader that stops early (| grep -q, | head -1) closes the pipe: leave without a "write error" line. say: echo for that case.
trap 'exit 141' PIPE
say() { echo "$1" 2>/dev/null; }
NL='
'
TAB="$(printf '\t')"; CR="$(printf '\r')"

# only: the named paths, once each. A path below this folder given with the full name of the folder is made relative
# (phys: that name with every link followed, as git and realpath print it).
only=(); seen="$NL"; phys="$(pwd -P)"
# left <path>: true when the path is at or below a folder the scan leaves out. LEFT: its name
left() {
  local p="/$1/" d
  for d in node_modules dist build coverage .git __tests__ tests test-support; do
    case "$p" in */"$d"/*) LEFT="$d"; return 0 ;; esac
  done
  return 1
}
name() {
  local f="$1"
  f="${f#"$PWD"/}"; f="${f#"$phys"/}"; while [ "${f#./}" != "$f" ]; do f="${f#./}"; done
  while [ "${f%/}" != "$f" ]; do f="${f%/}"; done
  [ -n "$f" ] || f=.
  case "$seen" in *"$NL$f$NL"*) return 0 ;; esac
  seen="$seen$f$NL"; only+=("$f")
}
for a in "$@"; do
  while IFS= read -r f || [ -n "$f" ]; do
    f="${f%"$CR"}"
    case "$f" in *[!\ "$TAB"]*) ;; *) continue ;; esac  # an empty line
    if [ -e "$f" ]; then name "$f"; continue; fi
    case "$f" in
      *[\ "$TAB"]*) set -f; for w in $f; do name "$w"; done; set +f ;;  # a list in one line
      *) name "$f" ;;
    esac
  done <<LIST
$a
LIST
done
named=${#only[@]}

# $tmp/files: the files that are scanned, one name and a NUL byte each
roots=(.)
if [ "$given" -gt 0 ]; then
  roots=()
  for f in ${only[@]+"${only[@]}"}; do
    case "/$f/" in //*|*/../*) continue ;; esac  # outside the folder
    left "$f" && continue
    [ -e "$f" ] || continue
    if [ "$f" = . ]; then roots+=(.); else roots+=("./$f"); fi
  done
fi
: > "$tmp/files"
if [ ${#roots[@]} -gt 0 ]; then
  find "${roots[@]}" \( -name node_modules -o -name dist -o -name build -o -name coverage -o -name .git -o -name __tests__ -o -name tests -o -name test-support \) -prune -o \
    -type f \( -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.mjs' \) \
    ! -name '*.test.*' ! -name '*.spec.*' ! -name '*.harness.*' -print0 | tr '\n\000' '\001\n' \
    | awk -v odd="$tmp/odd" 'index($0, "\001") { gsub("\001", "?"); print > odd; next } !seen[$0]++' | tr '\n' '\000' > "$tmp/files"  # once each: a file may be named and lie below a named folder
fi
# a file name with a line break: grep would print its hit as two lines, and each would count. It is left out, with a line.
if [ -s "$tmp/odd" ]; then
  while IFS= read -r f; do say "SKIP ${f#./}: not scanned, a line break in the file name"; done < "$tmp/odd"
fi
# every named path that gave no file to scan, with the reason
read_n=0
if [ "$given" -gt 0 ]; then
  tr '\n\000' '\001\n' < "$tmp/files" | sed 's#^\./##' > "$tmp/list"
  for f in ${only[@]+"${only[@]}"}; do
    if [ -f "$f" ] && grep -qxF -e "$f" "$tmp/list"; then read_n=$((read_n + 1)); continue; fi
    if [ -d "$f" ] && { [ "$f" = . ] && [ -s "$tmp/list" ] || DBS_P="$f/" awk 'index($0, ENVIRON["DBS_P"]) == 1 { ok = 1; exit } END { exit !ok }' "$tmp/list"; }; then read_n=$((read_n + 1)); continue; fi
    case "/$f/" in //*|*/../*) say "SKIP $f: no such file under $dir"; continue ;; esac
    if [ ! -e "$f" ]; then say "SKIP $f: no such file under $dir"
    elif left "$f"; then say "SKIP $f: not scanned, at or below $LEFT/ (tests, dependencies and build output are left out)"
    elif [ -d "$f" ]; then say "SKIP $f: not scanned, a folder with no .ts, .tsx, .js or .mjs file to scan"
    else
      case "${f##*/}" in
        *.test.*|*.spec.*|*.harness.*) say "SKIP $f: not scanned, a test file" ;;
        *.ts|*.tsx|*.js|*.mjs) say "SKIP $f: not scanned, it could not be read" ;;
        *) say "SKIP $f: not scanned, not a .ts, .tsx, .js or .mjs file" ;;
      esac
    fi
  done
fi

# CLIP: the awk function clip(s, n): the first n bytes of s, less the bytes of a last character that the cut would split
# (UTF-8: a lead byte \300 to \367 with fewer bytes after it than it announces), so that a line with Lao or Thai text
# never ends in half a character. The same function as in security-scan.sh.
# shellcheck disable=SC2016
CLIP='function clip(s, n,    k, b, need) {
  if (length(s) <= n) return s
  s = substr(s, 1, n); k = 0
  while (k < 3 && k < n) { b = substr(s, n - k, 1); if (b >= "\200" && b <= "\277") k++; else break }
  if (k >= n) return s
  b = substr(s, n - k, 1)
  if (b < "\300" || b > "\367") return s
  need = (b < "\340") ? 2 : (b < "\360") ? 3 : 4
  return (k + 1 < need) ? substr(s, 1, n - k - 1) : s
}
'
# scan <BLOCK|WARN> <rule> <extended regex> [ignore-case]
scan() {
  local level="$1" rule="$2" re="$3" flags="-nHE" hit lv
  [ "${4:-}" = "ignore-case" ] && flags="-nHEi"
  while IFS= read -r hit; do
    [ -n "$hit" ] || continue
    hit="${hit#./}"; lv="$level"
    case "$rule" in
      sql-raw|sql-unsafe|untagged-query|untagged-sql)
        case "${hit%%:*}" in scripts/*|*/scripts/*|database/*|*/database/*) lv=WARN ;; esac
        # A fixed string with no interpolation carries no input.
        [ "$rule" = sql-unsafe ] && printf '%s' "$hit" | grep -qE '\.unsafe[[:space:]]*\([[:space:]]*("[^"$]*"|'"'"'[^'"'"'$]*'"'"')[[:space:]]*\)' && continue ;;
      url-password)
        printf '%s' "$hit" | grep -qE '@(localhost|127\.0\.0\.1|\[::1\])[:/]' && lv=WARN ;;
    esac
    printf '%s %s %s\n' "$lv" "$rule" "$hit" | LC_ALL=C awk "$CLIP"'{ print clip($0, 220) }'
    if [ "$lv" = BLOCK ]; then block=$((block + 1)); else warn=$((warn + 1)); fi
  done < <(xargs -0 grep $flags -e "$re" /dev/null < "$tmp/files" 2>/dev/null | grep -v 'db-scan: allow' | grep -vE '^[^:]+:[0-9]+:[[:space:]]*(//|\*|/\*)')
}

scan BLOCK sql-raw          'sql\.raw[[:space:]]*\('
scan BLOCK sql-unsafe       '\.unsafe[[:space:]]*\('
scan BLOCK untagged-query   '\.(execute|query)[[:space:]]*\([[:space:]]*(`|["'"'"'][^"'"'"']*["'"'"'][[:space:]]*\+)'
scan BLOCK untagged-sql     '(^|[=(,:?+][[:space:]]*)`[[:space:]]*(select[[:space:]].*[[:space:]]from|insert[[:space:]]+into|update[[:space:]].*[[:space:]]set|delete[[:space:]]+from)[[:space:]].*\$\{' ignore-case
scan BLOCK tls-unverified   'rejectUnauthorized[[:space:]]*:[[:space:]]*false|NODE_TLS_REJECT_UNAUTHORIZED|ssl(mode)?[[:space:]]*[:=][[:space:]]*["'"'"']?(require|prefer|allow|no-verify)'
scan BLOCK query-logger     'logger[[:space:]]*:[[:space:]]*true'
scan BLOCK url-password     'postgres(ql)?://[^:/@[:space:]"'"'"'`$]+:[^@[:space:]"'"'"'`$]+@'
scan WARN  sql-identifier   'sql\.identifier[[:space:]]*\('
scan WARN  raw-error-log    'console\.(error|warn|log)[[:space:]]*\(.*[,(][[:space:]]*(err|error|e)[[:space:]]*\)'

# drizzle-orm below 0.45.2 does not escape sql.identifier() / .as() (CVE-2026-39356).
pkg="node_modules/drizzle-orm/package.json"
if [ -f "$pkg" ]; then
  v="$(sed -n 's/^[[:space:]]*"version":[[:space:]]*"\([0-9.]*\).*/\1/p' "$pkg" | head -1)"
  IFS=. read -r ma mi pa <<<"$v"
  if [ "${ma:-1}" = 0 ] && { [ "${mi:-0}" -ge 37 ] && [ "${mi:-0}" -lt 45 ] || { [ "${mi:-0}" = 45 ] && [ "${pa:-0}" -lt 2 ]; }; }; then
    say "BLOCK drizzle-version $pkg: $v, upgrade to 0.45.2 or later (CVE-2026-39356)"; block=$((block + 1))
  fi
fi

if [ "$given" -gt 0 ]; then
  say "db-security-scan: $block blocking, $warn warnings, $read_n of $named named files read"
else
  say "db-security-scan: $block blocking, $warn warnings"
fi
[ "$block" = 0 ] || exit 1
[ "$given" = 0 ] || [ "$read_n" -gt 0 ] || exit 3
exit 0
