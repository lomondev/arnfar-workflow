#!/usr/bin/env bash
# security-scan.sh <repo folder> [--base <ref>] [file or folder...]: tripwire for the (S) checks of skills/review-standards/references/security-*.md.
# With --base only the lines added since that ref (git diff -U0) plus untracked files are scanned; with files or folders (paths
# relative to the folder) only those; with neither the whole folder. --base and paths together: the added lines below those paths.
# --base HEAD in a git repo with no commit yet scans everything: every line is new.
# Prints "BLOCK|WARN <rule> <file>:<line>: <text>", "RAN <tool> <version>: exit <code>" and "SKIP <tool>: <why>" ("not installed"
# for a missing tool), and for a given path "SKIP <path>: no such file" when it is not there or "SKIP <path>: never scanned, <why>"
# when it is one the scan always leaves out (below node_modules, .next, .expo or .git, a lockfile, a .min.js, .map, .svg or
# .snap file), a binary file named in the file list, a named file whose name cannot be read line by line (see below), or a
# named folder that gave no line to read (it is empty, or holds only files that git ignores, binary files or files the
# scan leaves out).
# Build output: in a git repo git says what it is. A file that git ignores is not scanned unless it is named, and a
# folder called dist, build, coverage or target that git does not ignore is read like any other (src/target is source).
# Where there is no git those four names are left out, as a named path too ("SKIP <path>: never scanned, below dist/"),
# and each such folder that holds a file gets one line "SKIP <folder>: never scanned, a folder named like build output".
# That line is not about a given path and does not count for exit 3.
# The Electron, Expo and Next.js rules run below every package.json that depends on electron or expo and below every
# next.config.*, at any depth.
# One path per argument. An argument that holds several lines (a list passed as "$FILES", or unquoted from zsh, which does
# not split a variable) is one path per line. A line that names nothing and holds a space or a tab is cut at them. A path
# below the folder given with the full name of the folder is made relative; any other full path, or one with "..", is exit 2.
# Last line: "security-scan: <n> blocking, <m> warnings". Exit codes:
#   0  no BLOCK line, and when paths were given at least one of them has no "SKIP <path>" line. A WARN line, a RAN line
#      and a SKIP line for a tool or for some of the paths do not change it. With --base only a path that is missing or
#      always left out gets a SKIP line: a given path with no added line (a binary or empty one too) is exit 0.
#   1  one BLOCK line or more, also when some given path was not read.
#   2  a bad call: the first argument is not a folder or cannot be entered, an unknown option, --base with no ref, with a
#      ref that does not exist or outside a git repo, a path outside the folder (see above), SECURITY_SCAN_TOOLS other
#      than local, all or none, SECURITY_SCAN_TIMEOUT that is not a whole number of seconds from 1 up, or no temporary
#      folder. A line on stderr says which; no report and no last line are printed.
#   3  paths were given, every one of them has a "SKIP <path>" line (see above) or the list is empty, and there is no
#      BLOCK line: nothing was checked, so it is not a pass and not a finding. A line on stderr says so.
# A line carrying "sec-scan: allow <reason>" is skipped. Tests, fixtures and .md files are WARN, never BLOCK.
# A check of a whole file (a key that is missing, two settings that are bad together) stays BLOCK with --base when the base
# version of the file did not have the same hit, and is WARN when it did. The base version of a renamed file is read under its
# old name, and only the lines the change added to it are scanned. That holds for a file moved with git mv and for one moved
# with plain mv (deleted under the old name, untracked under the new one), as far as git pairs the two names: the content
# is the same for half or more. A file moved in from outside the scanned folder counts as new.
# It needs bash, grep, sed, awk, find, sort, cut, tr and xargs, in the BSD, GNU or busybox kind (awk: the BSD one, gawk, mawk or
# busybox), and git for --base. Its output is the same under each of them (tools/checks/security-mode.sh compares every awk
# it finds on the machine).
# A matched secret is never printed: secret rules print "[redacted]" and what was found, no other rule prints the text of a line
# that a secret rule matched, and the text of every printed line is masked again (the text only, never the file path).
# A file whose name git prints in quotes (a quote, a backslash, a control character) or that holds a colon is not read:
# "WARN unscanned-file <name>:0: ..." says so, and such a file named in the file list also gets its "SKIP <path>" line.
# No printed line ends inside a character: a line is cut at 240 bytes, less the bytes of a character the cut would split.
# After the built-in rules it runs the scanners that are already installed and whose trigger is in the scanned files. It never
# installs or updates a tool, and each one gets SECURITY_SCAN_TIMEOUT seconds (default 120). SECURITY_SCAN_TOOLS chooses which:
#   local (default)  gitleaks (or trufflehog, without verification) only: nothing leaves the machine and nothing is fetched
#   all              also osv-scanner and bun audit, which send the names and versions of the dependencies (private package
#                    names included) to their advisory service, cargo audit, which downloads its advisory database, semgrep,
#                    which downloads its rule packs, and trivy (misconfig and secret), which downloads its checks bundle.
#                    The owner decides this once per project.
#   none             the built-in rules only
# It reads one line at a time (expo-asyncstorage-secret and web-storage-secret alone follow a call over up to 6 lines):
# exit 0 means no BLOCK line was printed (WARN lines may be), not that the code is safe.
umask 077
export LC_ALL=C
usage() { echo "usage: security-scan.sh <repo folder> [--base <ref>] [file or folder...]" >&2; exit 2; }
dir="${1:-}"; [ -d "$dir" ] || usage
cd "$dir" || exit 2
shift
base=""; only=(); given=0
NL='
'
TAB="$(printf '\t')"; CR="$(printf '\r')"; seen="$NL"; phys="$(pwd -P)"
# addpath <path>: one given path, once (phys: the name of the folder with every link followed, as git and realpath print it)
addpath() {
  local f="$1"
  f="${f#"$PWD"/}"; f="${f#"$phys"/}"
  case "/$f/" in //*|*/../*) echo "security-scan: file paths are relative to the folder: $f" >&2; exit 2 ;; esac
  while [ "${f#./}" != "$f" ]; do f="${f#./}"; done
  while [ "${f%/}" != "$f" ]; do f="${f%/}"; done
  [ -n "$f" ] || f=.
  case "$seen" in *"$NL$f$NL"*) return 0 ;; esac
  seen="$seen$f$NL"; only+=("$f")
}
while [ $# -gt 0 ]; do
  case "$1" in
    --base) [ $# -ge 2 ] || usage; base="$2"; shift 2; case "$base" in ""|-*) usage ;; esac ;;
    -*) usage ;;
    *) given=$((given + 1))
       while IFS= read -r f || [ -n "$f" ]; do
         f="${f%"$CR"}"
         case "$f" in *[!\ "$TAB"]*) ;; *) continue ;; esac  # an empty line
         if [ -e "$f" ]; then addpath "$f"; continue; fi
         case "$f" in
           *[\ "$TAB"]*) set -f; for w in $f; do addpath "$w"; done; set +f ;;  # a list in one line
           *) addpath "$f" ;;
         esac
       done <<LIST
$1
LIST
       shift ;;
  esac
done
if [ "$given" -gt 0 ] && [ ${#only[@]} -eq 0 ]; then
  echo "security-scan: the list of paths is empty: nothing was read" >&2; echo "security-scan: 0 blocking, 0 warnings"; exit 3
fi
isgit=0; git rev-parse --is-inside-work-tree >/dev/null 2>&1 && isgit=1
# HEAD in a repo with no commit yet: every line is new, so the whole folder (or the given paths) is scanned
if [ "$base" = HEAD ] && [ "$isgit" = 1 ] && ! git rev-parse --verify --quiet HEAD >/dev/null 2>&1; then base=""; fi
if [ -n "$base" ]; then
  { [ "$isgit" = 1 ] && git rev-parse --verify --quiet "$base^{commit}" >/dev/null; } || { echo "security-scan: --base needs a git repo and a ref that exists: $base" >&2; exit 2; }
fi
tmp="$(mktemp -d)" || exit 2
trap 'rm -rf "$tmp"' EXIT
tl="${SECURITY_SCAN_TIMEOUT:-120}"
# (a value that is not a number, such as 2m, ended the watchdog loop at once: every scanner was stopped before it started)
case "$tl" in *[!0-9]*) tl=0 ;; esac
[ "$tl" -gt 0 ] 2>/dev/null || { echo "security-scan: SECURITY_SCAN_TIMEOUT is a whole number of seconds, 1 or more" >&2; exit 2; }
mode=all; [ ${#only[@]} -gt 0 ] && mode=list; [ -n "$base" ] && mode=base
paths=(.); [ ${#only[@]} -gt 0 ] && paths=("${only[@]}")
gitq() { git -c core.quotepath=off "$@"; }
has() { command -v "$1" >/dev/null 2>&1; }
# $tmp/out: the report lines as they are found. A control character ends the part of a line that is never masked: \037 (SEP)
# before a text that this script or a scanner made, \036 before a line of a scanned file (written by fmt only).
# $tmp/seclines: "file:line" of every line a secret rule matched. $tmp/odd: the file names that cannot be read line by line.
SEP="$(printf '\037')"
# CLIP: the awk function clip(s, n): the first n bytes of s, less the bytes of a last character that the cut would split
# (UTF-8: a lead byte \300 to \367 with fewer bytes after it than it announces). Lao, Thai and other text of several bytes
# a character then never ends in half a character, which a strict reader of the report refuses. Bytes are compared as
# strings, not with a regex: no awk reads a bracket with bytes above \177 the same way.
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
: > "$tmp/out"; : > "$tmp/seclines"; : > "$tmp/odd"; : > "$tmp/renames"

# $tmp/files: every file in scope. $tmp/lines: "file:line:text" for every line to scan. $tmp/added: "file:line" of those lines.
# BUILDD: dist, build, coverage and target are left out by their name only where there is no git. In a git repo git says
# what is build output (it lists no ignored file), and a folder of source with such a name (src/target, modules/build) is
# read like any other. Before, a changed file below such a folder was never scanned and no line said so.
BUILDD='dist|build|coverage|target|'; [ "$isgit" = 1 ] && BUILDD=''
SKIPRE='(^|/)('"$BUILDD"'node_modules|\.next|\.expo|\.git)/|(^|/)(bun\.lockb?|package-lock\.json|yarn\.lock|pnpm-lock\.yaml|Cargo\.lock)$|\.(min\.js|map|svg|snap)$'
# whole: "file:line:text" for every line of the files named on its input. A binary file (one with a NUL byte) is left out:
# grep -I does that. Where grep has no -I (busybox, which also ends a line at a NUL byte) the files with a NUL byte are found
# first, in one pass: every file is followed by a marker line, tr turns NUL into \002, and awk names the files that show it.
# (asked of grep itself: busybox takes -I and does nothing with it. With -I a text file counts 1 line and a binary one 0 or nothing.)
printf 'a\n' > "$tmp/probe.txt"; printf 'a\000b\n' > "$tmp/probe.bin"; GI=0
if [ "$(grep -cI -e '' "$tmp/probe.txt" 2>/dev/null)" = 1 ]; then case "$(grep -cI -e '' "$tmp/probe.bin" 2>/dev/null)" in ""|0) GI=1 ;; esac; fi
whole() {
  grep -vE "$SKIPRE" > "$tmp/in"
  if [ "$GI" = 1 ]; then tr '\n' '\0' < "$tmp/in" | xargs -0 grep -nHI -e '' -- /dev/null 2>/dev/null; return 0; fi
  local mark; mark="$(printf '\003sec-scan-%s-%s\003' "$$" "$RANDOM")"
  printf '\n%s\n' "$mark" > "$tmp/mark"
  awk -v m="$tmp/mark" '{ print; print m }' "$tmp/in" | tr '\n' '\0' | xargs -0 cat -- /dev/null 2>/dev/null | tr '\000' '\002' \
    | awk -v mark="$mark" 'BEGIN { k = 1 } $0 == mark { k++; next } index($0, "\002") && !(k in bin) { bin[k] = 1; print k }' > "$tmp/bin"
  awk 'FILENAME == ARGV[1] { bin[$0] = 1; next } !(FNR in bin)' "$tmp/bin" "$tmp/in" | tr '\n' '\0' | xargs -0 grep -nH -e '' -- /dev/null 2>/dev/null
}
kept() { grep -vE "$SKIPRE" "$tmp/files" > "$tmp/kept"; awk -F: 'FILENAME == ARGV[1] { ok[$0] = 1; next } ($1 in ok)' "$tmp/kept" -; }
# sane: the names that can be read line by line pass, once each; the others go to $tmp/odd. Git prints a name with a quote, a
# backslash or a control character inside quotes, walk marks a line break in a name with \001, and a colon in a name cannot be
# told from the separator of "file:line:text".
sane() { awk -v odd="$tmp/odd" '/^"/ || index($0, ":") || index($0, "\001") { gsub("\001", "?"); print >> odd; next } !seen[$0]++'; }
# walk <folder>: the files below it, where there is no git to list them
# (sorted: find gives the names in the order of the file system, which is not the same on every machine)
walk() { find "$1" \( -name node_modules -o -name dist -o -name build -o -name coverage -o -name target -o -name .git \) -prune -o -type f -print0 | tr '\n\000' '\001\n' | sed 's#^\./##' | sort; }
# a given path that is not there (a deleted file has nothing to scan), then each given path that the scan always leaves out
for f in "${only[@]}"; do
  if [ ! -e "$f" ]; then printf 'SKIP %s: no such file%s\n' "$f" "$SEP" >> "$tmp/out"; elif [ -d "$f" ]; then printf '%s/\n' "$f"; else printf '%s\n' "$f"; fi
done > "$tmp/named"
grep -E "$SKIPRE" "$tmp/named" | awk -v sep="$SEP" -v bd="$BUILDD" '{ p = $0; why = "a file the scan leaves out"
  if (match(p, "(^|/)(" bd "node_modules|[.]next|[.]expo|[.]git)/")) { d = substr(p, RSTART, RLENGTH); gsub("/", "", d); why = "below " d "/, a dependency or build folder" }
  else if (p ~ /(^|\/)(bun\.lockb?|package-lock\.json|yarn\.lock|pnpm-lock\.yaml|Cargo\.lock)$/) why = "a lockfile"
  else if (match(p, /\.(min\.js|map|svg|snap)$/)) why = "a " substr(p, RSTART) " file"
  sub(/\/$/, "", p); print "SKIP " p ": never scanned, " why sep }' >> "$tmp/out"
case "$mode" in
  base)
    gitq ls-files --others --exclude-standard -- "${paths[@]}" | sane > "$tmp/untracked"
    # A file moved with plain mv, or by a tool that runs no git command, is a deleted file and an untracked one: git pairs
    # the two only when the new name is in the index. So where a file was deleted and a file is untracked, the untracked
    # names are added, with no content (git add -N), to a copy of the index under $tmp, and the diffs read that copy
    # (gix). The repository is not written to: the index stays as it is and the object git makes for add -N goes to $tmp.
    # First every untracked file is added, to learn which ones git pairs with a deleted file ($tmp/moved); the copy the
    # diffs read ($tmp/ix2) holds only those, so every other untracked file is still read whole, as before.
    ix=""; gix() { if [ -n "$ix" ]; then GIT_INDEX_FILE="$ix" gitq "$@"; else gitq "$@"; fi; }
    rens() { awk -F'\t' '$1 ~ /^R/ && NF == 3 && $2 !~ /^"|:/ && $3 !~ /^"|:/ { print $3 "\t" $2 }'; }
    ita() { GIT_INDEX_FILE="$1" GIT_OBJECT_DIRECTORY="$tmp/obj" GIT_ALTERNATE_OBJECT_DIRECTORIES="$odir${GIT_ALTERNATE_OBJECT_DIRECTORIES:+:$GIT_ALTERNATE_OBJECT_DIRECTORIES}" GIT_LITERAL_PATHSPECS=1 xargs -0 git add -N -- >/dev/null 2>&1; }
    if [ -s "$tmp/untracked" ] && [ -n "$(gitq diff --name-only --relative --diff-filter=D "$base" | head -1)" ]; then
      idx="$(git rev-parse --git-path index 2>/dev/null)"; odir="$(cd "$(git rev-parse --git-path objects 2>/dev/null)" 2>/dev/null && pwd)"
      if [ -n "$odir" ] && mkdir "$tmp/obj" && cp "$idx" "$tmp/ix1" 2>/dev/null && cp "$idx" "$tmp/ix2" 2>/dev/null; then
        gitq ls-files -z --others --exclude-standard -- "${paths[@]}" | ita "$tmp/ix1"
        GIT_INDEX_FILE="$tmp/ix1" gitq diff -M --name-status --relative --diff-filter=R "$base" 2>/dev/null | rens \
          | awk -F'\t' 'FILENAME == ARGV[1] { u[$0] = 1; next } ($1 in u) { print $1 }' "$tmp/untracked" - > "$tmp/moved"
        if [ -s "$tmp/moved" ] && tr '\n' '\0' < "$tmp/moved" | ita "$tmp/ix2"; then
          ix="$tmp/ix2"; awk 'FILENAME == ARGV[1] { m[$0] = 1; next } !($0 in m)' "$tmp/moved" "$tmp/untracked" > "$tmp/u2"; mv "$tmp/u2" "$tmp/untracked"
        fi
      fi
    fi
    # -M: a renamed file is one file, so only the lines the change added to it are scanned, whatever diff.renames says.
    # $tmp/renames: "new name<tab>old name". Git pairs a rename only when it sees both names, so the old name of each renamed
    # file at or below a given path is added to the paths of the two diffs.
    gix diff -M --name-status --relative --diff-filter=R "$base" | rens > "$tmp/renames"
    spec=("${paths[@]}")
    if [ ${#only[@]} -gt 0 ]; then
      while IFS= read -r f; do spec+=(":(literal)$f"); done < <(awk -F'\t' 'FILENAME == ARGV[1] { p[$0] = 1; next } { for (x in p) if (x == "./" || $1 == x || (x ~ /\/$/ && index($1, x) == 1)) { print $2; next } }' "$tmp/named" "$tmp/renames")
    fi
    gix diff -M --name-only --relative --diff-filter=d "$base" -- "${spec[@]}" | sane > "$tmp/files"
    cat "$tmp/untracked" >> "$tmp/files"
    # --inter-hunk-context=0: the user's diff.interHunkContext would fuse hunks and put context lines between the added ones
    { gix diff -M -U0 --inter-hunk-context=0 --relative --no-color --no-ext-diff --no-textconv --src-prefix=a/ --dst-prefix=b/ --diff-filter=d "$base" -- "${spec[@]}" | awk '
        /^diff --git /{ hdr = 1; next }
        hdr && /^\+\+\+ /{ f = substr($0, 5); sub(/^b\//, "", f); sub(/\t$/, "", f); next }
        hdr && !/^@@ /{ next }
        /^@@ /{ hdr = 0; split($3, a, ","); n = substr(a[1], 2) + 0; next }
        /^ /{ n++; next }
        /^\+/{ if (!index(f, ":")) print f ":" n ":" substr($0, 2); n++ }' | kept
      whole < "$tmp/untracked"; } > "$tmp/raw" ;;
  list)
    for f in "${only[@]}"; do
      if [ -d "$f" ]; then  # a folder: every file below it
        if [ "$isgit" = 1 ]; then gitq ls-files -co --exclude-standard -- "$f"; else walk "$f"; fi
      elif [ -f "$f" ]; then printf '%s\n' "$f"; fi
    done | sane > "$tmp/files"
    whole < "$tmp/files" > "$tmp/raw" ;;
  all)
    if [ "$isgit" = 1 ]; then gitq ls-files -co --exclude-standard; else walk .; fi | sane > "$tmp/files"
    whole < "$tmp/files" > "$tmp/raw" ;;
esac
awk "$CLIP"'{ print (length($0) > 2000) ? clip($0, 2000) : $0 }' "$tmp/raw" > "$tmp/lines"; rm -f "$tmp/raw"
if [ "$mode" = list ]; then  # a given file that has bytes and gave no line
  grep -v '/$' "$tmp/named" | grep -vE "$SKIPRE" | while IFS= read -r f; do [ -s "$f" ] && printf '%s\n' "$f"; done > "$tmp/want"
  cut -d: -f1 "$tmp/lines" | sort -u > "$tmp/got"
  awk -v sep="$SEP" -v n=1 'n == 1 { got[$0] = 1; next } n == 2 { odd[$0] = 1; next } !($0 in got) && !($0 in odd) { print "SKIP " $0 ": never scanned, a binary file (it holds a NUL byte) or one that cannot be read" sep }' "$tmp/got" n=2 "$tmp/odd" n=3 "$tmp/want" >> "$tmp/out"
  # a given file whose name cannot be read line by line ($tmp/odd): it was not read, so it gets a SKIP line and counts
  # as not read (before, the WARN unscanned-file line was all it got, and a list of only such files ended with exit 0)
  grep -v '/$' "$tmp/named" | grep -vE "$SKIPRE" | awk -v sep="$SEP" -v n=1 'n == 1 { odd[$0] = 1; next } ($0 in odd) { print "SKIP " $0 ": never scanned, a quote, a backslash, a control character or a colon in its name" sep }' "$tmp/odd" n=2 - >> "$tmp/out"
  # a given folder that gave no line: nothing below it was read, so it must not look like a pass
  # (a file of $tmp/odd is not a line that was read: a folder that holds only such files gets its SKIP line too)
  grep '/$' "$tmp/named" | grep -vE "$SKIPRE" > "$tmp/wantd"
  cp "$tmp/got" "$tmp/seenf"
  awk -v sep="$SEP" -v n=1 'n == 1 { f[k++] = $0; next } { ok = (k > 0 && $0 == "./"); for (i = 0; i < k && !ok; i++) if (index(f[i], $0) == 1) ok = 1
    if (!ok) { p = $0; sub(/\/$/, "", p); print "SKIP " p ": never scanned, a folder with no line to read (it is empty, or holds only files that git ignores, binary files or files the scan leaves out)" sep } }' "$tmp/seenf" n=2 "$tmp/wantd" >> "$tmp/out"
fi
# unread: the given paths with a SKIP line (missing, always left out, binary, an unreadable name, a folder with no line);
# no tool has written one yet
unread="$(grep -c '^SKIP ' "$tmp/out")"
# Where there is no git, a folder named dist, build, coverage or target is left out by its name alone. One line for each
# such folder that holds a file, so that source below one (src/target) is not passed over in silence. It is written after
# the count above: such a folder is not one of the given paths (a given one has its own line already).
if [ "$isgit" = 0 ]; then
  for f in "${paths[@]}"; do
    [ -d "$f" ] || continue
    printf '%s/\n' "$f" | grep -qE "$SKIPRE" && continue
    find "$f" \( -name node_modules -o -name .git -o -name .next -o -name .expo \) -prune -o -type d \( -name dist -o -name build -o -name coverage -o -name target \) -prune -print 2>/dev/null
  done | sed 's#^\./##' | sort -u | while IFS= read -r f; do
    [ -n "$(find "$f" -type f 2>/dev/null | head -1)" ] && printf 'SKIP %s: never scanned, a folder named like build output (dist, build, coverage, target) where no git says what is ignored%s\n' "$f" "$SEP"
  done >> "$tmp/out"
fi
sed -E 's/^([^:]*:[0-9]+):.*/\1/' "$tmp/lines" > "$tmp/added"
sort -u "$tmp/odd" | grep -vE "$SKIPRE" | while IFS= read -r f; do
  printf 'WARN unscanned-file %s:0: %sa quote, a backslash, a control character or a colon in the file name: the built-in rules did not read this file\n' "$f" "$SEP"
done >> "$tmp/out"

# fmt <BLOCK|WARN> <rule> <kind> [message] [new]: reads "file:line:text" hits and appends report lines to $tmp/out.
# kind c = code line (the text is printed, comment lines are dropped); s = secret (the text is never printed, the place goes
# to $tmp/seclines); f = a check of the whole file (the message is printed; with --base it is WARN unless its line was added
# or the caller passes "new": the base version of the file did not have the hit).
# The rule name and the message go to awk through the environment: they can hold text of the scanned repo (a dependency
# name, the rule id or message of a scanner report), and awk -v turns a backslash and n in such a text into a line break,
# so the scanned content could write report lines of its own. Control characters in them become a space.
fmt() {
  grep -v 'sec-scan: allow' | FMT_RULE="$2" FMT_MSG="${4:-}" awk -v lv="$1" -v kind="$3" -v keep="${5:-}" -v base="${base:+1}" -v idx="$tmp/added" -v sec="$tmp/seclines" '
    BEGIN { rule = ENVIRON["FMT_RULE"]; msg = ENVIRON["FMT_MSG"]; gsub("[\001-\037\177]", " ", rule); gsub("[\001-\037\177]", " ", msg)
      if (kind == "f" && base != "" && keep == "") while ((getline a < idx) > 0) added[a] = 1 }
    { i = index($0, ":"); f = substr($0, 1, i - 1); r = substr($0, i + 1); j = index(r, ":"); n = substr(r, 1, j - 1); t = substr(r, j + 1)
      if (kind == "c" && t ~ /^[ \t]*(\/\/|\*|\/\*|#|<!--)/) next
      l = lv
      if (kind == "f" && base != "" && keep == "" && !((f ":" n) in added)) l = "WARN"
      if (f ~ /(^|\/)(__tests__|tests?|test-support|__fixtures__|fixtures?|__mocks__|mocks?|e2e|testdata)\// || f ~ /\.(test|spec|harness|stories)\.[a-z]+$/ || f ~ /\.(md|mdx)$/) l = "WARN"
      sub(/^[ \t]+/, "", t); sep = "\037"
      if (kind == "s") { nm = ""; if (rule ~ /^public-env/ && match(t, /(NEXT|EXPO)_PUBLIC_[A-Z0-9_]+/)) nm = " " substr(t, RSTART, RLENGTH); t = "[redacted] " msg nm
        if (rule != "env-file") print f ":" n >> sec }  # env-file names a file, not a line
      else if (kind == "f") t = msg
      else sep = "\036"
      print l " " rule " " f ":" n ": " sep t }' >> "$tmp/out"
}
# rule <BLOCK|WARN> <name> <kind> <path regex> <text regex> [i] [message] [exclude regex, tried on the whole "file:line:text"]
rule() {
  local flags="-E"; [ "${6:-}" = i ] && flags="-Ei"
  grep -E -e "^($4):[0-9]+:" "$tmp/lines" | grep $flags -e "$5" > "$tmp/hits"
  [ -s "$tmp/hits" ] || return 0  # most rules match nothing: start no more programs for them
  if [ -n "${8:-}" ]; then grep -vE -e "$8" "$tmp/hits"; else cat "$tmp/hits"; fi | fmt "$1" "$2" "$3" "${7:-}"
}
infiles() { grep -E -e "^($1)\$" "$tmp/files" | while IFS= read -r f; do [ -f "$f" ] && printf '%s\n' "$f"; done; }
lineof() { local n; n="$(grep -nE -m1 -e "$2" "$1" 2>/dev/null | cut -d: -f1)"; printf '%s' "${n:-1}"; }
# hit <BLOCK|WARN> <rule> <file> <line> <message> [new]: one finding of a whole-file check
hit() { printf '%s:%s:%s\n' "$3" "$4" "$(sed -n "${4}p" "$3" 2>/dev/null | cut -c1-300)" | fmt "$1" "$2" f "$5" "${6:-}"; }
# fresh <file> <test...>: prints "new" when the test, fed the base version of the file on one line, fails: the change made
# the hit, also by deleting a line or adding another one (a file that is new in the change has no base version).
# Prints nothing without --base. A test reads the text from its input.
fresh() { local f="$1"; shift; [ -n "$base" ] || return 0; git show "$base:./$(was "$f")" 2>/dev/null | tr '\n' ' ' | "$@" || echo new; }
# was <file>: the name the file had at the base: its old name after a rename, else its own
was() { WAS_F="$1" awk -F'\t' '$1 == ENVIRON["WAS_F"] { print $2; hit = 1; exit } END { if (!hit) print ENVIRON["WAS_F"] }' "$tmp/renames"; }
# under <marker, an extended regex over package.json, or a file name glob>: a path regex for the files below the folders that hold the marker
under() {
  local d out=""
  while IFS= read -r d; do
    [ -n "$d" ] || continue
    d="$(dirname "$d")"; d="${d#./}"
    if [ "$d" = . ]; then printf '%s' '[^:]*'; return 0; fi
    out="$out|$(printf '%s' "$d" | sed 's/[][\.*^$()+?{|]/\\&/g')/"
  done
  [ -n "$out" ] && printf '(%s)[^:]*' "${out#|}"
}
# marks <file name, may hold *>: the files of that name anywhere below the folder. No depth limit: an app may lie several
# folders down (apps/desktop/shell), and with a limit of 3 the Electron, Expo and Next.js rules did not run for it at all.
# Git lists the files where there is one, so no ignored folder is walked.
marks() {
  if [ "$isgit" = 1 ]; then gitq ls-files -co --exclude-standard -- "$1" "*/$1" 2>/dev/null | grep -v '^"'
  else find . \( -name node_modules -o -name .git -o -name dist -o -name build -o -name coverage -o -name target -o -name .next -o -name .expo \) -prune -o -type f -name "$1" -print 2>/dev/null; fi \
    | sed 's#^\./##' | grep -vE '(^|/)(node_modules|\.next|\.expo)/' | sort
}
pkgs() { marks package.json | tr '\n' '\0' | xargs -0 grep -lE -e "\"$1\"[[:space:]]*:" /dev/null 2>/dev/null | sort; }

ANY='[^:]*'
JS='\.(ts|tsx|js|jsx|mjs|cjs)'
CODE="$ANY$JS"
PKG='([^:]*/)?package\.json'
TAURI='([^:]*/)?tauri[^/:]*\.conf\.json5?'
CAP='([^:]*/)?capabilities/[^/:]*\.(json|json5|toml)'
WF='([^:]*/)?\.github/workflows/[^/:]*\.ya?ml'
DOCKER='([^:]*/)?(Dockerfile[^/:]*|[^/:]*\.dockerfile)'
Q="[\"']"

# --- secrets (every file)
rule BLOCK private-key s "$ANY" '-----BEGIN ([A-Z0-9]+ )*PRIVATE KEY( BLOCK)?-----' '' 'private key'
# (the cheap first grep keeps the long pattern off most lines: it is slow in BSD grep)
grep -E -e 'AKIA|ASIA|gh[pousr]_|github_pat_|glpat-|xox[baprs]-|[sr]k_live_|AIza|sk-ant-|sk-proj-|npm_|hvs\.' "$tmp/lines" \
  | grep -E -e '(^|[^A-Za-z0-9_])((AKIA|ASIA)[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{22}|glpat-[A-Za-z0-9_-]{20}|xox[baprs]-[A-Za-z0-9-]{10}|[sr]k_live_[A-Za-z0-9]{16}|AIza[0-9A-Za-z_-]{35}|sk-ant-[A-Za-z0-9_-]{20}|sk-proj-[A-Za-z0-9_-]{20}|npm_[A-Za-z0-9]{36}|hvs\.[A-Za-z0-9_-]{24})' \
  | fmt BLOCK provider-key s 'key with a provider prefix'
# (not in an example file when the value is a placeholder: lower-case letters and - _ / . ~ only)
rule BLOCK tauri-signing-key s "$ANY" "TAURI_SIGNING_PRIVATE_KEY[A-Z_]*${Q}?[[:space:]]*[:=][[:space:]]*${Q}?[A-Za-z0-9+/=_-]{12}" '' 'Tauri updater signing key' \
  "^[^:]*\\.(example|sample|template|dist):[0-9]+:[^#]*TAURI_SIGNING_PRIVATE_KEY[A-Z_]*${Q}?[[:space:]]*[:=][[:space:]]*${Q}?[a-z][a-z/_.~-]*${Q}?[[:space:]]*(#.*)?\$"
rule BLOCK public-env-secret s "$ANY" '(NEXT|EXPO)_PUBLIC_[A-Z0-9_]*(SECRET|TOKEN|PASSWORD|PRIVATE)' '' 'secret-looking name in a variable shipped to the client:'
rule WARN public-env-key s "$ANY" '(NEXT|EXPO)_PUBLIC_[A-Z0-9_]*KEY' '' 'key in a variable shipped to the client, check that it is a public one:' '_PUBLIC_[A-Z0-9_]*(SECRET|TOKEN|PASSWORD|PRIVATE|PUBLISHABLE|ANON|PUBLIC_KEY|SITE_?KEY)'
rule WARN secret-literal s "$ANY" "(password|passwd|pwd|secret|token|api[_-]?key)[a-z0-9_]*${Q}?[[:space:]]*[:=][[:space:]]*${Q}[^\"'[:space:]\$<{]{8,}$Q" i 'password, secret, token or key set to a string literal' '^[^:]*(locales?|messages|i18n|translations)/'
infiles '([^:]*/)?\.env(\.[^/]*)?' | grep -vE '\.(example|sample|template|dist)$' | while IFS= read -r f; do
  lv=BLOCK
  if [ "$isgit" = 1 ]; then git check-ignore -q -- "$f" 2>/dev/null && continue; else lv=WARN; fi  # an ignored .env never reaches a commit
  printf '%s:1:\n' "$f" | fmt "$lv" env-file s 'env file in the change, keep it out of the repository'
done

# --- dependencies added since --base (supply-chain 1, 3, 5)
deps() { awk '/"(dependencies|devDependencies|optionalDependencies|peerDependencies)"[ \t]*:[ \t]*\{[ \t]*$/ { on = 1; next } on && /\}/ { on = 0 } on && match($0, /"[^"]+"[ \t]*:/) { k = substr($0, RSTART + 1); sub(/".*/, "", k); print k "\t" NR }'; }
trusted() { tr '\n' ' ' | sed -n 's/.*"trustedDependencies"[[:space:]]*:[[:space:]]*\[\([^]]*\)\].*/\1/p' | tr ',' '\n' | sed -n 's/.*"\([^"]*\)".*/\1/p'; }
newer() { awk -F'\t' 'FILENAME == ARGV[1] { old[$1] = 1; next } !($1 in old)' "$1" "$2"; }
: > "$tmp/newdeps"
if [ "$mode" = base ]; then
  infiles "$PKG" | while IFS= read -r f; do
    o="$(was "$f")"
    git show "$base:./$o" 2>/dev/null | deps | cut -f1 > "$tmp/old"; deps < "$f" > "$tmp/new"
    newer "$tmp/old" "$tmp/new" | while IFS="$(printf '\t')" read -r name n; do
      printf '%s\n' "$name" >> "$tmp/newdeps"
      printf '%s:%s:%s\n' "$f" "$n" "$(sed -n "${n}p" "$f")" | fmt WARN new-dependency c
      sed -n "${n}p" "$f" | grep -qE ':[[:space:]]*"(git\+|git://|github:|https?://|file:)' && hit WARN dependency-url "$f" "$n" "$name is installed from a URL, not from the registry"
    done
    git show "$base:./$o" 2>/dev/null | trusted > "$tmp/old"; trusted < "$f" > "$tmp/new"
    newer "$tmp/old" "$tmp/new" | while IFS= read -r name; do
      hit WARN trusted-dependency "$f" "$(lineof "$f" '"trustedDependencies"')" "$name may now run its install scripts (decision)"
    done
  done
  LOCKS='(^|/)(bun\.lockb?|package-lock\.json|yarn\.lock|pnpm-lock\.yaml)$'
  if [ -s "$tmp/newdeps" ] && ! grep -qE "$LOCKS" "$tmp/files"; then
    hit WARN lockfile-mismatch "$(infiles "$PKG" | head -1)" 1 "a dependency was added and no lockfile changed"
  fi
  if grep -qE "$LOCKS" "$tmp/files" && ! grep -qE '(^|/)package\.json$' "$tmp/files"; then
    hit WARN lockfile-mismatch "$(grep -E "$LOCKS" "$tmp/files" | head -1)" 1 "the lockfile changed and no package.json did"
  fi
fi
infiles '([^:]*/)?src-tauri/Cargo\.toml' | while IFS= read -r f; do
  l="${f%Cargo.toml}Cargo.lock"
  if [ ! -f "$l" ] || { [ "$isgit" = 1 ] && git check-ignore -q -- "$l" 2>/dev/null; }; then hit WARN lockfile-missing "$f" 1 "Cargo.lock of the app is missing or ignored"; fi
done

# --- Tauri (security-tauri.md 1, 2, 3, 4, 5, 8, 9, 10)
rule BLOCK tauri-csp c "$TAURI" "\"csp\"[[:space:]]*:[[:space:]]*null|'unsafe-eval'|script-src(\"[[:space:]]*:[[:space:]]*\")?[^;\"]*('unsafe-inline'|[[:space:]\"']data:|[[:space:]\"']blob:|https?://)"
rule BLOCK tauri-asset-csp c "$TAURI" '"dangerousDisableAssetCspModification"[[:space:]]*:[[:space:]]*(true|\[[[:space:]]*")'
rule BLOCK tauri-global c "$TAURI" '"withGlobalTauri"[[:space:]]*:[[:space:]]*true'
rule BLOCK tauri-insecure-transport c "$TAURI" '"dangerousInsecureTransportProtocol"[[:space:]]*:[[:space:]]*true'
rule WARN tauri-remote-urls c "$CAP" '"?remote"?[[:space:]]*[:=]'
rule WARN tauri-scope-broad c "($TAURI|$CAP)" '"(\$[A-Z]+)?/?\*\*(/\*)?"'
# the whole-file tests (they read the file on one line): the same test runs on the base version of the file, see fresh
t_nokey() { local t; t="$(cat)"; printf '%s' "$t" | grep -q '"updater"' && ! printf '%s' "$t" | grep -q '"pubkey"'; }
t_http() { grep -qE '"endpoints"[[:space:]]*:[[:space:]]*\[[^]]*"http://'; }
t_capwild() { local t; t="$(cat)"; printf '%s' "$t" | grep -qE '"?windows"?[[:space:]]*[:=][[:space:]]*\[[[:space:]]*"\*"' && printf '%s' "$t" | grep -qE '"(fs|shell|http|opener):'; }
t_prhead() { local t; t="$(cat)"; printf '%s' "$t" | grep -q 'pull_request_target' && printf '%s' "$t" | grep -qE 'github\.event\.pull_request\.head\.'; }
infiles "$TAURI" | while IFS= read -r f; do
  flat="$(tr '\n' ' ' < "$f")"
  printf '%s' "$flat" | grep -q '"csp"' || hit WARN tauri-csp-missing "$f" "$(lineof "$f" '"security"')" "no app.security.csp: the webview runs without a content security policy"
  if printf '%s' "$flat" | grep -q '"updater"'; then
    printf '%s' "$flat" | t_nokey && hit BLOCK tauri-updater "$f" "$(lineof "$f" '"updater"')" "updater configured without plugins.updater.pubkey" "$(fresh "$f" t_nokey)"
    printf '%s' "$flat" | t_http && hit BLOCK tauri-updater "$f" "$(lineof "$f" '"http://')" "updater endpoint over http" "$(fresh "$f" t_http)"
  fi
  printf '%s' "$flat" | grep -qE '"assetProtocol"[[:space:]]*:[[:space:]]*\{[^}]*"enable"[[:space:]]*:[[:space:]]*true' && hit WARN tauri-asset-protocol "$f" "$(lineof "$f" '"assetProtocol"')" "asset protocol enabled: check that its scope is narrow"
done
infiles "$CAP" | while IFS= read -r f; do
  tr '\n' ' ' < "$f" | t_capwild && hit BLOCK tauri-capability-wildcard "$f" "$(lineof "$f" '"\*"')" 'windows ["*"] together with fs, shell, http or opener permissions' "$(fresh "$f" t_capwild)"
done

# --- Electron (security-electron.md 1, 2, 5, 8, 10, 11), only below a package.json that depends on electron
EL="$(pkgs electron | under)"
if [ -n "$EL" ]; then
  rule BLOCK electron-webprefs c "$EL$JS" '(nodeIntegration[A-Za-z]*|allowRunningInsecureContent|experimentalFeatures)[[:space:]]*:[[:space:]]*true|(contextIsolation|sandbox|webSecurity)[[:space:]]*:[[:space:]]*false|enableBlinkFeatures[[:space:]]*:'
  rule BLOCK electron-http-load c "$EL$JS" "loadURL[[:space:]]*\\([[:space:]]*[\"'\`]http://" '' '' 'http://(localhost|127\.0\.0\.1|\[::1\])'
  rule WARN electron-file-load c "$EL$JS" 'loadURL[[:space:]]*\([^)]*file://'
  rule WARN electron-open-external c "$EL$JS" 'shell\.openExternal[[:space:]]*\(' '' '' "openExternal[[:space:]]*\\([[:space:]]*[\"'\`]https://[^\"'\`\$]*[\"'\`][[:space:]]*\\)"
  rule BLOCK electron-fuse c "$EL" "(RunAsNode|EnableNodeOptionsEnvironmentVariable|EnableNodeCliInspectArguments)[]\"']*[[:space:]]*:[[:space:]]*true|(EnableEmbeddedAsarIntegrityValidation|OnlyLoadAppFromAsar)[]\"']*[[:space:]]*:[[:space:]]*false"
  # WARN: it is wrong only when the app serves no file:// page
  rule WARN electron-fuse c "$EL" "GrantFileProtocolExtraPrivileges[]\"']*[[:space:]]*:[[:space:]]*true"
  rule WARN electron-version c "${EL}package\.json" '"electron"[[:space:]]*:[[:space:]]*"'
  pkgs electron | sed 's#^\./##' | while IFS= read -r f; do
    grep -qxF -- "$f" "$tmp/files" || continue
    # (find, not grep -r with its option to leave folders out: busybox grep has no such option)
    find "$(dirname "$f")" \( -name node_modules -o -name .git \) -prune -o -type f -print0 2>/dev/null | xargs -0 grep -lE -e '@electron/fuses|RunAsNode|OnlyLoadAppFromAsar' /dev/null 2>/dev/null | grep -q . || hit WARN electron-fuses-missing "$f" "$(lineof "$f" '"electron"')" "no fuses in the packaging config"
  done
fi

# stored <call regex>: reads "file:line:text" and prints the lines where that call stores a credential.
# The call is cut into its key (the first argument) and its value (the rest); a call that does not end on its line takes up
# to 5 of the lines that follow it. A hit when the value names a credential (a token, password, secret, jwt, credential, or
# an api, private, access, signing or encryption key), or when the key does and the value is not a short constant ('1',
# true, a number). Not a credential: a name that says when or whether (pushTokenAsked, hasToken, tokenExpired,
# tokenExpiresAt, passwordChangedAt), design tokens (tokens.dark, themeTokens), a tokenizer or a count of model tokens
# (tokenizer.encode, maxTokens) and a word inside a quoted value.
# (the call regex has no alternative that is the start of another one: see the note on mawk at the mask)
stored() {
  awk -v call="$1" '
      function norm(s,    i, c, p, o) {  # camelCase and a-b become camel_case and a_b, in lower case
        o = ""; p = ""
        for (i = 1; i <= length(s); i++) { c = substr(s, i, 1); if (c ~ /[A-Z]/ && p ~ /[a-z0-9]/) o = o "_"; p = c; if (c == "-") c = "_"; o = o tolower(c) }
        return o
      }
      function cred(s,    id) {
        s = norm(s)
        gsub(/(design|theme|colou?r|spacing|font|style|ui|css|typography|layout)_?tokens?/, " ", s)
        gsub(/tokens[.](dark|light|colou?rs?|spacing|space|theme|fonts?|typography|radius|radii|sizes?|shadows?|palette|breakpoints|motion|z_index)/, " ", s)
        gsub(/tokeni[sz][a-z0-9_]*/, " ", s); gsub(/(input|output|max|total|prompt|completion|cached|used)_tokens/, " ", s)  # a tokenizer, a count of model tokens
        while (match(s, /[a-z0-9_]+/)) {
          id = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
          if (id !~ /(token|passw|secret|jwt|credential|(api|private|access|signing|encryption)_?key)/) continue
          if (id ~ /^(has|is|show|hide|did|should|needs|was|asked|seen)_/) continue
          if (id ~ /(token|passw|secret|jwt|credential|key).*_(asked|prompted|seen|shown|dismissed|enabled|disabled|requested|registered|granted|denied|declined|skipped|sent|synced|checked|status|count|type|version|expiry|expires|expired|expiration|ttl|length|strength|policy|visible|visibility|reminder|banner|prompt|tip|at|time|timestamp|date)$/) continue
          return 1 }
        return 0
      }
      function constant(v) {
        if (v ~ /^[0-9.]+$/ || v ~ /^(true|false|null|undefined)$/) return 1
        if (v ~ /^(String|JSON[.]stringify)[(](true|false|[0-9]+|Date[.]now[(][)])[)]$/ || v ~ /^Date[.]now[(][)]([.]toString[(][)])?$/ || v ~ /^new Date[(][)][.]toISOString[(][)]$/) return 1
        return length(v) < 10 && (v ~ /^"[^"$]*"$/ || v ~ "^\047[^\047$]*\047$" || v ~ /^`[^`$]*`$/)
      }
      # args(t): 1 when the call in t ends there, 0 when it goes on, -1 when it is not a call. K: its key, V: its value
      function args(t,    i, c, d, q, st) {
        if (!match(t, call)) return -1
        t = substr(t, RSTART + RLENGTH)
        if (t !~ /^[ \t]*[(]/) return -1
        sub(/^[ \t]*[(]/, "", t); d = 0; q = ""; st = 0; K = t; V = ""
        for (i = 1; i <= length(t); i++) { c = substr(t, i, 1)
          if (q != "") { if (c == "\\") i++; else if (c == q) q = ""; continue }
          if (c == "\"" || c == "\047" || c == "`") { q = c; continue }
          if (c == "(" || c == "[" || c == "{") d++
          else if (c == ")" || c == "]" || c == "}") { if (d == 0) { if (st) V = substr(t, st, i - st); else K = substr(t, 1, i - 1); return 1 }; d-- }
          else if (c == "," && d == 0 && !st) { K = substr(t, 1, i - 1); st = i + 1 } }
        if (st) V = substr(t, st)
        return 0
      }
      function judge(    v, w, x) {
        v = V; gsub(/^[ \t]+/, "", v); gsub(/[ \t,;]+$/, "", v)
        w = v  # a quoted property name ("token": t) is a name, any other quoted text is not
        while (match(w, "[\"\047][A-Za-z_][A-Za-z0-9_]*[\"\047]:")) { x = substr(w, RSTART + 1, RLENGTH - 3); w = substr(w, 1, RSTART - 1) " " x " : " substr(w, RSTART + RLENGTH) }
        gsub(/"[^"]*"/, " ", w); gsub("\047[^\047]*\047", " ", w)
        if (cred(w) || (cred(K) && !constant(v))) print pf ":" pn ":" buf
      }
      # buf: the text that is printed, from the start of the line. cb: the same from the call that is still open
      { i = index($0, ":"); f = substr($0, 1, i - 1); r = substr($0, i + 1); j = index(r, ":"); n = substr(r, 1, j - 1) + 0; t = substr(r, j + 1)
        if (open && f == pf && n == pn + more + 1 && more < 5) { sub(/^[ \t]+/, "", t); buf = buf " " t; cb = cb " " t; more++; if (args(cb) == 1) { judge(); open = 0 }; next }
        if (open) { judge(); open = 0 }
        pf = f; pn = n; buf = t; more = 0; cb = t
        while (match(cb, call)) {  # every call of the line; the last one may go on
          cb = substr(cb, RSTART); cl = RLENGTH; a = args(cb)
          if (a == 0) { open = 1; break }
          if (a == 1) judge()
          cb = substr(cb, cl + 1) } }
      END { if (open) judge() }'
}

# --- Expo (security-expo.md 1, 2, 6, 8, 9, 12), only below a package.json that depends on expo
EX="$(pkgs expo | under)"
if [ -n "$EX" ]; then
  # a credential stored in AsyncStorage: see stored
  if grep -q -e 'AsyncStorage\.setItem' "$tmp/lines"; then
    grep -E -e "^($EX$JS):[0-9]+:" "$tmp/lines" | stored 'AsyncStorage[.]setItem' | fmt BLOCK expo-asyncstorage-secret c
  fi
  rule BLOCK expo-cleartext c "$EX" "usesCleartextTraffic${Q}?[[:space:]]*[:=][[:space:]]*$Q?true|NSAllowsArbitraryLoads${Q}?[[:space:]]*:[[:space:]]*true|<key>NSAllowsArbitraryLoads</key>"
  rule BLOCK expo-http-url c "$EX" "(API|BASE|SERVER|BACKEND)[A-Za-z_]*URL[A-Za-z_]*${Q}?[[:space:]]*[:=][[:space:]]*[\"'\`]?http://" i '' 'http://(localhost|127\.0\.0\.1|10\.|192\.168\.|\[::1\])'
  rule BLOCK expo-webview-origin c "$EX$JS" "originWhitelist[[:space:]]*=[[:space:]]*\\{[[:space:]]*\\[[[:space:]]*$Q\\*$Q"
  infiles "${EX%'[^:]*'}"'app(\.config)?\.(json|js|ts)' | while IFS= read -r f; do
    grep -qE '"?updates"?[[:space:]]*:' "$f" || continue
    { grep -q 'codeSigningCertificate' "$f" && grep -q 'codeSigningMetadata' "$f"; } || hit WARN expo-update-signing "$f" "$(lineof "$f" '"?updates"?[[:space:]]*:')" "expo-updates without updates.codeSigningCertificate and codeSigningMetadata (decision)"
  done
fi

# --- Next.js (security-next.md 1, 2, 4, 9), only below a next.config.*
NX="$(marks 'next.config.*' | under)"
if [ -n "$NX" ]; then
  rule WARN next-server-action c "$NX$JS" "$Q""use server$Q;?[[:space:]]*\$"
  rule BLOCK next-allowed-origins c "$NX" "allowedOrigins[[:space:]]*:[[:space:]]*\\[[^]]*$Q\\*$Q"
  infiles "$NX$JS" | tr '\n' '\0' | xargs -0 grep -lE -e "^[[:space:]]*$Q""use client$Q" /dev/null 2>/dev/null > "$tmp/client"
  awk -F: 'FILENAME == ARGV[1] { c[$0] = 1; next } ($1 in c)' "$tmp/client" "$tmp/lines" | grep -E 'process\.env\.[A-Z0-9_]+' | sed -E 's/process\.env\.(NEXT_PUBLIC_[A-Z0-9_]+|NODE_ENV)//g' | grep -E 'process\.env\.[A-Z0-9_]+' | fmt WARN next-client-env c
  # the first such line of each file, then one grep over all of those files for the ones that import server-only
  grep -E -e "^($NX$JS):[0-9]+:.*process\\.env\\.[A-Z0-9_]*(SECRET|TOKEN|PASSWORD|PRIVATE|API_KEY|DATABASE_URL)" "$tmp/lines" | grep -vE '^[^:]*(route|proxy|middleware|next\.config)\.[a-z]+:|process\.env\.NEXT_PUBLIC_' | awk -F: '!seen[$1]++' > "$tmp/srv"
  if [ -s "$tmp/srv" ]; then
    cut -d: -f1 "$tmp/srv" | tr '\n' '\0' | xargs -0 grep -l -e 'server-only' /dev/null 2>/dev/null > "$tmp/guarded"
    awk -F: -v n=1 'n < 3 { skip[$0] = 1; next } !($1 in skip)' "$tmp/client" n=2 "$tmp/guarded" n=3 "$tmp/srv" | fmt WARN next-server-only c
  fi
fi

# --- every platform: CSP, HTML injection, a credential in web storage (security-next.md 14, security-tauri.md 15,
#     security-electron.md 14, security-expo.md 12), certificate checks, weak randomness
rule WARN csp-unsafe c "$ANY" "script-src[^;\"]*('unsafe-inline'|'unsafe-eval')" '' '' "^($TAURI):"
rule WARN inner-html c "$CODE" 'dangerouslySetInnerHTML'
# A credential written to localStorage or sessionStorage, where any script of the page can read it. WARN, not BLOCK: the
# web build of an Expo app keeps its token there on purpose (security-expo.md 12), and the answer may be an accepted risk.
if grep -qE -e '(local|session)Storage\??\.setItem' "$tmp/lines"; then
  grep -E -e "^($CODE):[0-9]+:" "$tmp/lines" | stored '(localStorage|sessionStorage)[?]?[.]setItem' | fmt WARN web-storage-secret c
fi
# (the key may be quoted, as in a JSON config or process.env["..."])
rule BLOCK tls-unverified c "$ANY" "rejectUnauthorized${Q}?[[:space:]]*:[[:space:]]*false|NODE_TLS_REJECT_UNAUTHORIZED${Q}?\\]?[[:space:]]*[:=][[:space:]]*$Q?0"
rule WARN weak-random c "$CODE" '(token|secret|password|otp|nonce|session|salt)[a-z0-9_]*[[:space:]]*[:=][^=].*Math\.random[[:space:]]*\(' i

# --- workflows and images (security-supply-chain.md 2, 6, 7)
rule WARN workflow-unpinned-action c "$WF" 'uses:[[:space:]]*[^[:space:]#@./][^[:space:]#@]*@[^[:space:]#]+' '' '' '@[0-9a-f]{40}([[:space:]]|$)|uses:[[:space:]]*docker://'
# (not a line that is only "key: ${{ ... }}", and not the keys that no shell reads: name, run-name, group, if)
rule BLOCK workflow-injection c "$WF" '\$\{\{[^}]*github\.event\.[a-z_.]*(title|body|message|name|email|ref|label)' '' '' ":[0-9]+:[[:space:]]*-?[[:space:]]*[A-Za-z0-9_-]+[[:space:]]*:[[:space:]]*$Q?\\\$\\{\\{[^}]*\\}\\}${Q}?[[:space:]]*\$|:[0-9]+:[[:space:]]*-?[[:space:]]*(name|run-name|group|if)[[:space:]]*:"
rule BLOCK workflow-injection c "$WF" "run:[[:space:]]*$Q?\\\$\\{\\{[^}]*github\\.event\\.[^}]*\\}\\}${Q}?[[:space:]]*\$"
rule WARN unfrozen-install c "($WF|$DOCKER)" 'bun[[:space:]]+(install|i)([[:space:]]|$)' '' '' 'frozen-lockfile|bun[[:space:]]+(install|i)[[:space:]]+(-g|--global|[a-z@])'
rule WARN unfrozen-install c "($WF|$DOCKER)" 'cargo[[:space:]]+(build|install|test)([[:space:]]|$)' '' '' '--locked'
rule WARN pipe-to-shell c "($WF|$DOCKER|[^:]*\.sh)" '(curl|wget)[^|]*\|[[:space:]]*(sudo[[:space:]]+)?(ba|z|da)?sh([[:space:]]|$)'
infiles "$WF" | while IFS= read -r f; do
  grep -qE '^[[:space:]]*permissions:' "$f" || hit WARN workflow-permissions "$f" 1 "no permissions: block, the token keeps its default rights"
  if grep -q 'pull_request_target' "$f"; then
    if grep -qE 'github\.event\.pull_request\.head\.' "$f"; then hit BLOCK workflow-pr-target "$f" "$(lineof "$f" 'pull_request_target')" "pull_request_target with a checkout of the pull request head" "$(fresh "$f" t_prhead)"
    else hit WARN workflow-pr-target "$f" "$(lineof "$f" 'pull_request_target')" "pull_request_target: check that no code of the pull request runs"; fi
  fi
  if grep -qE '(npm|bun|pnpm|yarn)[[:space:]]+publish' "$f" && ! grep -qE 'id-token:[[:space:]]*write' "$f"; then
    hit WARN workflow-provenance "$f" "$(lineof "$f" '(npm|bun|pnpm|yarn)[[:space:]]+publish')" "publishes a package without id-token: write (no provenance)"
  fi
done

# --- installed scanners (all of this section is inside scanners(), so SECURITY_SCAN_TOOLS=none can leave it out)
scanners() {
# limit <command...>: run it for at most $tl seconds (exit 143 when stopped)
limit() {
  local pid dog rc n=0
  "$@" &
  pid=$!
  ( while [ "$n" -lt "$tl" ]; do sleep 1; n=$((n + 1)); done; kill "$pid" 2>/dev/null ) >/dev/null 2>&1 &
  dog=$!
  wait "$pid" 2>/dev/null; rc=$?
  kill "$dog" 2>/dev/null; wait "$dog" 2>/dev/null
  return "$rc"
}
ver() { local v; v="$("$@" --version 2>/dev/null </dev/null | head -1)"; [ -n "$v" ] || v="$("$@" version 2>/dev/null </dev/null | head -1)"; printf '%s' "${v:-version unknown}"; }
# ran <tool> <exit code> <version command...>: the RAN line, or SKIP when the time limit stopped it (then return 1)
ran() {
  local t="$1" rc="$2"; shift 2
  if [ "$rc" = 143 ]; then echo "SKIP $t: stopped at the time limit of $tl s" >> "$tmp/out"; return 1; fi
  echo "RAN $t $(ver "$@"): exit $rc" >> "$tmp/out"
}
# noreport <tool> <exit code> <report>: a tool that failed and wrote no report checked nothing (a bad flag, a crash): say so
noreport() { [ "$2" != 0 ] && [ ! -s "$3" ] && echo "WARN $1 .:0: it exited $2 and wrote no report: nothing was checked by it" >> "$tmp/out"; return 0; }
trigger() { grep -qE -e "$1" "$tmp/files"; }
# online <tool> <what it sends or fetches>: true with SECURITY_SCAN_TOOLS=all; otherwise the SKIP line that says how to allow it
online() { [ "${SECURITY_SCAN_TOOLS:-local}" = all ] && return 0; echo "SKIP $1: not run, it $2 (SECURITY_SCAN_TOOLS=all allows it)" >> "$tmp/out"; return 1; }
js="$(command -v node || command -v bun)"
# sarif <tool> <report> <prefix to strip from its paths> <secret|other>: one line per result. BLOCK for a secret or level "error".
sarif() {
  local lv lvl rid uri line msg
  [ -s "$2" ] || return 0
  if [ -z "$js" ]; then echo "WARN $1 .:0: its report has findings that were not read (no node or bun to parse it)" >> "$tmp/out"; return 0; fi
  SARIF="$2" STRIP="$3" "$js" -e '
    const fs = require("fs"); let d; try { d = JSON.parse(fs.readFileSync(process.env.SARIF, "utf8")); } catch (e) { process.exit(0); }
    const strip = [process.env.STRIP, process.cwd() + "/"].filter(Boolean); let n = 0;
    for (const run of d.runs || []) for (const r of run.results || []) {
      if (++n > 50) break;
      const loc = ((r.locations || [])[0] || {}).physicalLocation || {};
      let uri = String((loc.artifactLocation || {}).uri || ".").replace(/^file:\/\//, "");
      for (const s of strip) if (uri.startsWith(s)) uri = uri.slice(s.length);
      uri = uri.replace(/^(\.?\/)+/, "") || ".";
      const msg = String((r.message || {}).text || "").replace(/\s+/g, " ").slice(0, 120);
      console.log([r.level || "warning", String(r.ruleId || "finding").replace(/\s+/g, "-"), uri, (loc.region || {}).startLine || 0, msg].join("\t"));
    }' 2>/dev/null | while IFS="$(printf '\t')" read -r lvl rid uri line msg; do
    if [ "$mode" != all ] && [ "$3" = "" ] && ! grep -qxF -- "$uri" "$tmp/files"; then continue; fi  # a finding outside the scanned files
    lv=WARN; { [ "$4" = secret ] || [ "$lvl" = error ]; } && lv=BLOCK
    # a secret: its message is not printed, and no built-in rule prints the text of that line either
    if [ "$4" = secret ]; then msg="[redacted] secret"; printf '%s:%s\n' "$uri" "$line" >> "$tmp/seclines"; fi
    printf '%s:%s:\n' "$uri" "$line" | fmt "$lv" "$1:$rid" f "$msg"
  done
}
# tree: the scanned lines as files under $tmp/tree, each line at its own number, so a secret scanner reads nothing else
tree() {
  mkdir "$tmp/tree" || return 1
  cut -d: -f1 "$tmp/lines" | sort -u | while IFS= read -r f; do mkdir -p "$tmp/tree/$(dirname "$f")"; done
  awk -v root="$tmp/tree/" '{ i = index($0, ":"); f = substr($0, 1, i - 1); r = substr($0, i + 1); j = index(r, ":"); n = substr(r, 1, j - 1) + 0; t = substr(r, j + 1)
    if (f != cur) { if (cur != "") close(root cur); cur = f; at = 1 }
    while (at < n) { print "" > (root f); at++ }
    print t > (root f); at++ }' "$tmp/lines"
}

if has gitleaks; then
  target=.; strip=""
  if [ "$mode" != all ]; then tree; target="$tmp/tree"; strip="$tmp/tree/"; fi
  limit gitleaks dir "$target" --redact -f sarif -r "$tmp/gitleaks.sarif" >/dev/null 2>&1; rc=$?
  ran gitleaks "$rc" gitleaks && noreport gitleaks "$rc" "$tmp/gitleaks.sarif" && sarif gitleaks "$tmp/gitleaks.sarif" "$strip" secret
  has trufflehog || echo "SKIP trufflehog: not installed" >> "$tmp/out"
else
  echo "SKIP gitleaks: not installed" >> "$tmp/out"
  if ! has trufflehog; then echo "SKIP trufflehog: not installed" >> "$tmp/out"
  elif [ "$mode" != base ]; then echo "SKIP trufflehog: it reads commits, give --base" >> "$tmp/out"
  else
    # It reads the commits since the base only: lines not committed yet are covered by the built-in rules alone. Its output holds the raw secret and is never printed.
    limit trufflehog git "file://$PWD" --since-commit "$base" --branch HEAD --no-verification --no-update --fail --json >/dev/null 2>&1; rc=$?
    ran trufflehog "$rc" trufflehog && [ "$rc" = 183 ] && echo "BLOCK trufflehog .:0: [redacted] secret in a commit since $base; run trufflehog yourself to see the place$SEP" >> "$tmp/out"
  fi
fi

if ! has osv-scanner; then echo "SKIP osv-scanner: not installed" >> "$tmp/out"
elif ! trigger '(^|/)(bun\.lock|Cargo\.lock)$'; then echo "SKIP osv-scanner: no bun.lock or Cargo.lock in the scanned files" >> "$tmp/out"
elif ! online osv-scanner 'sends the dependency list to its advisory service'; then :
else
  args=(); while IFS= read -r f; do [ -f "$f" ] && args+=(-L "$f"); done < <(grep -E '(^|/)(bun\.lock|Cargo\.lock)$' "$tmp/files")
  if [ ${#args[@]} -gt 0 ]; then
    limit osv-scanner scan "${args[@]}" --format sarif --output-file "$tmp/osv.sarif" >/dev/null 2>&1; rc=$?
    ran osv-scanner "$rc" osv-scanner && noreport osv-scanner "$rc" "$tmp/osv.sarif" && sarif osv-scanner "$tmp/osv.sarif" "" other
  fi
fi

# the folder of the nearest bun.lock at or above a file
lockdir() { local d; d="$(dirname "$1")"; while :; do [ -f "$d/bun.lock" ] && { printf '%s\n' "$d"; return 0; }; [ "$d" = . ] && return 1; d="$(dirname "$d")"; done; }
if ! has bun; then echo "SKIP bun audit: not installed" >> "$tmp/out"
elif ! trigger '(^|/)(package\.json|bun\.lock)$'; then echo "SKIP bun audit: no package.json or bun.lock in the scanned files" >> "$tmp/out"
elif ! online 'bun audit' 'sends the dependency list to the registry'; then :
else
  grep -E '(^|/)(package\.json|bun\.lock)$' "$tmp/files" | while IFS= read -r f; do lockdir "$f"; done | sort -u > "$tmp/lockdirs"
  [ -s "$tmp/lockdirs" ] || echo "SKIP bun audit: no bun.lock beside the package.json" >> "$tmp/out"
  while IFS= read -r d; do
    ( cd "$d" && limit bun audit --json ) > "$tmp/audit.json" 2>/dev/null; rc=$?
    ran "bun audit" "$rc" bun || continue
    # high and critical only; BLOCK for a package this change adds (every package without --base), WARN for the rest
    AUDIT="$tmp/audit.json" bun -e '
      let d; try { d = JSON.parse(require("fs").readFileSync(process.env.AUDIT, "utf8")); } catch (e) { process.exit(0); }
      for (const [name, list] of Object.entries(d)) for (const a of Array.isArray(list) ? list : [])
        console.log([a.severity || "unknown", name, a.url || "-", String(a.title || "").replace(/\s+/g, " ").slice(0, 100)].join("\t"));' 2>/dev/null </dev/null > "$tmp/audit.tsv"
    low="$(grep -cvE '^(high|critical)' "$tmp/audit.tsv")"
    if [ "$rc" != 0 ] && [ ! -s "$tmp/audit.tsv" ]; then echo "WARN bun-audit ${d#./}/bun.lock:1: ${SEP}bun audit gave no result, the lockfile was not audited" | sed 's#\./##' >> "$tmp/out"; fi
    grep -E '^(high|critical)' "$tmp/audit.tsv" | while IFS="$(printf '\t')" read -r sev name url title; do
      lv=BLOCK; [ -n "$base" ] && ! grep -qxF -- "$name" "$tmp/newdeps" && lv=WARN
      f="${d#./}/package.json"; f="${f#./}"; n="$(grep -nF -m1 -e "\"$name\"" "$f" 2>/dev/null | cut -d: -f1)"
      [ -n "$n" ] || { f="${f%package.json}bun.lock"; n=1; }
      echo "$lv bun-audit $f:$n: $SEP$name $sev: $title $url" >> "$tmp/out"
    done
    [ "$low" = 0 ] || echo "WARN bun-audit ${d#./}/bun.lock:1: $SEP$low more advisories below high" | sed 's#\./##' >> "$tmp/out"
  done < "$tmp/lockdirs"
fi

if ! has cargo-audit; then echo "SKIP cargo audit: not installed" >> "$tmp/out"
elif ! trigger '(^|/)Cargo\.(lock|toml)$'; then echo "SKIP cargo audit: no Cargo.lock or Cargo.toml in the scanned files" >> "$tmp/out"
elif ! online 'cargo audit' 'downloads its advisory database'; then :
else
  grep -E '(^|/)Cargo\.(lock|toml)$' "$tmp/files" | sed -E 's/Cargo\.toml$/Cargo.lock/' | sort -u | while IFS= read -r f; do
    [ -f "$f" ] || continue
    limit cargo audit --json --file "$f" >/dev/null 2>&1; rc=$?
    ran "cargo audit" "$rc" cargo audit || continue
    lv=BLOCK; [ -n "$base" ] && lv=WARN  # an advisory cannot be tied to an added line
    [ "$rc" = 0 ] || echo "$lv cargo-audit $f:1: advisories found (exit $rc); run: cargo audit --file $f$SEP" >> "$tmp/out"
  done
fi

if ! has semgrep; then echo "SKIP semgrep: not installed" >> "$tmp/out"
elif ! trigger "$JS\$|\\.rs\$"; then echo "SKIP semgrep: no code file in the scanned files" >> "$tmp/out"
elif ! online semgrep 'downloads its rule packs'; then :
else
  args=()
  if [ "$mode" != all ]; then
    while IFS= read -r f; do [ -f "$f" ] && args+=("$f"); done < <(grep -E "$JS\$|\\.rs\$" "$tmp/files" | grep -vE "$SKIPRE" | head -400)
  fi
  [ ${#args[@]} -gt 0 ] || args=(.)
  # No --baseline-commit: the line filter of this script does that without touching the working tree.
  limit semgrep scan --config p/security-audit --config p/owasp-top-ten --config p/typescript --metrics=off --oss-only --sarif-output="$tmp/semgrep.sarif" "${args[@]}" >/dev/null 2>&1; rc=$?
  ran semgrep "$rc" semgrep && noreport semgrep "$rc" "$tmp/semgrep.sarif" && sarif semgrep "$tmp/semgrep.sarif" "" other
fi

if ! has trivy; then echo "SKIP trivy: not installed" >> "$tmp/out"
elif ! trigger '(^|/)(Dockerfile[^/]*|[^/]*\.dockerfile|(docker-)?compose[^/]*\.ya?ml|[^/]*\.tf)$|(^|/)(k8s|kubernetes|helm|charts)/.*\.ya?ml$'; then echo "SKIP trivy: no Dockerfile, compose, Kubernetes or Terraform file in the scanned files" >> "$tmp/out"
elif ! online trivy 'downloads its checks bundle'; then :
else
  # misconfig and secret only: dependencies belong to the audits above, and the vuln scanner would fetch a database as well.
  limit trivy fs --scanners misconfig,secret --format sarif --output "$tmp/trivy.sarif" --severity HIGH,CRITICAL --skip-dirs node_modules . >/dev/null 2>&1; rc=$?
  ran trivy "$rc" trivy && noreport trivy "$rc" "$tmp/trivy.sarif" && sarif trivy "$tmp/trivy.sarif" "" other
fi

}
case "${SECURITY_SCAN_TOOLS:-local}" in local|all|none) ;; *) echo "security-scan: SECURITY_SCAN_TOOLS is local, all or none" >&2; exit 2 ;; esac
if [ "${SECURITY_SCAN_TOOLS:-}" = none ]; then echo "SKIP scanners: SECURITY_SCAN_TOOLS=none, built-in rules only" >> "$tmp/out"; else scanners; fi

# Mask, then count. Only the text of a line is masked, never "<level> <rule> <file>:<line>: ": a long file name is not a
# secret, and a masked path names no file. The text of a scanned line is not printed at all where a secret rule or a secret
# scanner matched that line. Masked in every text, in this order:
#   1 what follows the header of a private key
#   2 the password of ://user:password@ (up to the last @ of the word, so it may hold @ or /; "host:port/" is left alone), and of
#     a DSN with no "://": user:password@tcp(, @unix(, @udp(, @(, @/ and @host:port
#   3 the password of curl -u, --user, -U and --proxy-user
#   4 a key with a provider prefix (not a prefix followed by lower-case words only, as in npm_config_registry)
#   5 a JSON web token, and the path of a Slack or Discord webhook URL
#   5a the default of an environment variable with a secret name: process.env.JWT_SECRET || "value" (also ??, env["NAME"],
#     NAME! and (NAME as string) before the || or ??, getenv("NAME", "value") and environ.get("NAME", "value")), and the value
#     of X-Amz-Signature= and X-Goog-Signature= (8 characters or more) and of ?signature= in a URL (the same, with a digit in it or 24 characters or more)
#   6 the value after a name that holds pass, pwd, secret, token, key, credential or a session id, or that is cookie,
#     authorization, pw, sig, otp, pin, jwt or salt (those four: the whole name or its last word, as in userPin and
#     user_pin, also before Code, Hash, Value or Number, as in pinCode and otp_code; not when the value is under 4
#     characters, a text under 24 characters with no digit, or a version number): a
#     quoted one everywhere, a bare one outside code files, and in a code file "name=value" inside a string, as in a query or a
#     connection string, and "name: value" at the end of a string, as in a header. In a dependency line only right of the
#     package name. Authorization keeps its scheme word, and a Cookie header loses the value of each pair. Not masked: the
#     value of a name that ends in a word for a place or a setting (KEYS_DIR, tokenUrl, PASSWORD_FILE, keyType, passwordLabel);
#     true, false, read, write and the like; credentials: "include"; and a short value made of words, with no digit, under key or a name
#     such as rowKey, accessorKey or i18nKey (key="row")
#   7 auth: "user:password", and _auth= of an .npmrc
#   8 the value after --password, --token, --secret, --api-key and the like, after -p of mysql and mariadb, -a of redis-cli
#     and -p of sshpass
#   9 a Bearer or Basic value
#  10 a base64 value of 40 or more characters, which may hold / and - (digits, both cases and mixed like random text), and a
#     run of 32 or more letters and digits that holds a digit. Not when it is made of words, as a long name or a path is: 8 in
#     10 of its letters and digits stand in words of 3 or more letters that have vowels, and at most 1 in 12 is a digit.
# A secret under a name that is none of these (refresh:, access:, auth: "value" with no colon in it, a pair such as
# ("user", "password"), a value on the line after its name) is not known here and is printed when another rule prints its line. The awk regexes use no interval
# and no character class: mawk has neither. A regex with / inside brackets is written as a string: busybox awk reads the \ of
# "\/" there as one more character of the set. No regex given to match() has an alternative that is the start of another one
# before a loop: with (pwd|pw)[a-z]* mawk 1.3.4 gives a later match and not the leftmost, so the name before it kept its
# value. That is why N has pw and no pwd, and step 8 has mysql and no mysqldump. A word added to N must not start another
# word of N, and none may start it.
awk -v sec="$tmp/seclines" "$CLIP"'
  # mixed(w): w reads like random text, not like a path or a name made of words: a third or more of its neighbouring
  # characters differ in kind (lower, upper, digit, other), and it holds fewer than one / or - in 12 characters
  function mixed(w,    i, n, c, k, p, d) {
    n = 0; p = 0; d = 0
    for (i = 1; i <= length(w); i++) { c = substr(w, i, 1); k = (c ~ /[a-z]/) ? 1 : (c ~ /[A-Z]/) ? 2 : (c ~ /[0-9]/) ? 3 : 4; if (i > 1 && k != p) n++; p = k; if (c == "/" || c == "-") d++ }
    return n * 3 >= length(w) && d * 12 < length(w)
  }
  # wordy(w): w is made of words. It is cut into words at a change of case, a digit or a sign; a word of 3 or more letters
  # counts when 1 in 5 of its letters is a vowel and no 5 consonants stand in a row (wn: letters in such words, wbad: the
  # words that fail). True when 8 in 10 of the letters and digits are in such words and at most 1 in 12 is a digit.
  function wclose(    lw, v) {
    if (length(cur) >= 3) { lw = tolower(cur); v = gsub(/[aeiouy]/, "&", lw)
      if (v * 5 >= length(cur) && lw !~ /[^aeiouy][^aeiouy][^aeiouy][^aeiouy][^aeiouy]/) wn += length(cur); else wbad++ }
    cur = ""; up = 0
  }
  function wordy(w,    i, c, l) {
    wn = 0; wbad = 0; wtot = 0; wdig = 0; cur = ""; up = 0
    for (i = 1; i <= length(w); i++) { c = substr(w, i, 1)
      if (c ~ /[a-z]/) { wtot++
        if (up && length(cur) > 1) { l = substr(cur, length(cur)); cur = substr(cur, 1, length(cur) - 1); wclose(); cur = l }
        cur = cur c; up = 0 }
      else if (c ~ /[A-Z]/) { wtot++; if (cur != "" && !up) wclose(); cur = cur c; up = 1 }
      else { wclose(); if (c ~ /[0-9]/) { wtot++; wdig++ } } }
    wclose()
    return wtot > 0 && wn * 10 >= wtot * 8 && wdig * 12 <= wtot
  }
  # plain(v): a short value made of words, with no digit: a label, a column name or a list key, not a secret
  function plain(v) { if (length(v) >= 24 || v !~ "^[A-Za-z_.:/ -]+$") return 0; wordy(v); return wbad == 0 && (length(v) <= 3 || wn * 2 >= wtot) }
  # meta(t): t, what follows the secret word in a name, says that the value is a place or a setting, not the secret itself
  function meta(t,    l) { l = tolower(t); return l ~ ("^s?_?" MW "s?$") || l ~ ("_" MW "s?$") || t ~ ("[a-z0-9]" MC "s?$") }
  # harmless(v): under otp, pin, jwt or salt this is no secret: under 4 characters, a short text with no digit ("string",
  # "sms", "top-left"), or a version
  function harmless(v) { return length(v) < 4 || (length(v) < 24 && v ~ "^[A-Za-z_.:/ -]+$") || v ~ /^[~^=<>v]*[0-9]+[.][0-9x*]+([.][0-9A-Za-z*-]+)*$/ }
  # envsec(nm, v): nm, the name of an environment variable, is the name of a secret, and v, its default, is not harmless.
  # A long secret word may stand anywhere in the name; pass, pwd, pw and key are a whole word of it; otp, pin, jwt, salt,
  # auth, sig, signature and cookie are its last word, or the one before a last word CODE (ADMIN_PIN, PIN_CODE: not
  # SHIPPING, JWT_EXPIRES_IN, COOKIE_MAX_AGE or AUTH_PORT, whose default is a setting).
  function envsec(nm, v,    l, i, n, part, strong, weak, last) {
    if (v == "" || substr(v, 1, 1) == "$" || meta(nm)) return 0
    l = tolower(nm); strong = (l ~ /(passw|secret|token|credential|apikey)/); weak = 0
    n = split(l, part, "_")
    for (i = 1; i <= n; i++) if (part[i] ~ /^(pass|pwd|pw|keys?)$/) strong = 1
    last = part[n]; if (n > 1 && last == "code") last = part[n - 1]
    weak = (last ~ /^(otp|pin|jwt|salt|auth|sig|signature|cookie)$/)
    if (strong) return !(l ~ UI && plain(v))
    return weak && !harmless(v)
  }
  function mask(s, code, dep,    o, m, st, len, rest, k, w, c, v, head, b, lead, nm, wd, tail, i, val, end, r, x, e, inq, comma, hdr, ui, shw, weak, bare) {
    if (match(s, /-----BEGIN [A-Z0-9 ]*PRIVATE KEY( BLOCK)?-----/)) s = substr(s, 1, RSTART + RLENGTH - 1) " [redacted]"
    o = ""
    while (match(s, "://[^/:@ \t]*:[^ \t\"\047`]*@")) {
      m = substr(s, RSTART, RLENGTH); k = index(substr(m, 4), ":") + 3
      if (substr(m, k + 1) ~ "^[0-9]+[/?#]") { o = o substr(s, 1, RSTART + k - 1); s = substr(s, RSTART + k); continue }  # host:port, the @ comes later in the path
      o = o substr(s, 1, RSTART - 1) substr(m, 1, k) "[redacted]@"; s = substr(s, RSTART + RLENGTH) }
    s = o s; o = ""
    while (match(s, "[A-Za-z0-9_.-]+:[^ \t\"\047`/@:]+@((tcp|udp|unix)?[(]|/|[A-Za-z0-9.-]+:[0-9]+([/?) \t\"\047`]|$))")) {
      st = RSTART; m = substr(s, RSTART, RLENGTH); rest = substr(s, RSTART + RLENGTH); i = index(m, ":"); k = index(m, "@"); v = substr(m, i + 1, k - i - 1)
      if (v != "[redacted]" && substr(v, 1, 1) != "$") m = substr(m, 1, i) "[redacted]" substr(m, k)
      o = o substr(s, 1, st - 1) m; s = rest }
    s = o s; o = ""
    while (match(s, "curl[^|;&]*[ \t](-u|--user|--proxy-user|-U)[ \t=]*[\"\047]?[^ \t\"\047:$]+:[^ \t\"\047]+")) {
      st = RSTART; m = substr(s, RSTART, RLENGTH); rest = substr(s, RSTART + RLENGTH)
      if (match(m, ":[^ \t\"\047]+$") && substr(m, RSTART + 1, 1) != "$") m = substr(m, 1, RSTART) "[redacted]"
      o = o substr(s, 1, st - 1) m; s = rest }
    s = o s; o = ""
    while (match(s, P "[A-Za-z0-9_./+=-]+")) {
      st = RSTART; m = substr(s, RSTART, RLENGTH); rest = substr(s, RSTART + RLENGTH)
      match(m, "^" P); if (length(m) - RLENGTH >= 8 && substr(m, RLENGTH + 1) !~ "^[a-z_./-]+$") m = substr(m, 1, RLENGTH) "[redacted]"
      o = o substr(s, 1, st - 1) m; s = rest }
    s = o s; o = ""
    gsub(/eyJ[A-Za-z0-9_-]+[.]eyJ[A-Za-z0-9_-]+([.][A-Za-z0-9_-]*)?/, "[redacted]", s)
    while (match(s, "(hooks[.]slack[.]com/services/|discord(app)?[.]com/api/webhooks/)[A-Za-z0-9_/-]+")) {
      st = RSTART; m = substr(s, RSTART, RLENGTH); rest = substr(s, RSTART + RLENGTH)
      match(m, "/(services|webhooks)/"); o = o substr(s, 1, st - 1) substr(m, 1, RSTART + RLENGTH - 1) "[redacted]"; s = rest }
    s = o s; o = ""
    for (e = 1; e <= 2; e++) {  # EP: the two ways to write the default of an environment variable, one regex each
      while (match(s, EP[e])) {
        st = RSTART; m = substr(s, RSTART, RLENGTH); rest = substr(s, RSTART + RLENGTH); c = substr(m, length(m)); k = index(rest, c)
        nm = m; sub("^env[.]", "", nm); sub("^[a-z.]+[[(][ \t]*[\"\047]", "", nm); sub("[^A-Za-z0-9_].*$", "", nm)
        if (k > 1 && envsec(nm, substr(rest, 1, k - 1))) { m = m "[redacted]"; rest = substr(rest, k) }
        o = o substr(s, 1, st - 1) m; s = rest }
      s = o s; o = "" }
    while (match(tolower(s), "(x-(amz|goog)-signature|[?&]signature)=[a-z0-9%._~+/-]+")) {
      st = RSTART; m = substr(s, RSTART, RLENGTH); rest = substr(s, RSTART + RLENGTH); k = index(m, "=")
      if (length(m) - k >= 8 && (m ~ /^[Xx]-/ || substr(m, k + 1) ~ /[0-9]/ || length(m) - k >= 24)) m = substr(m, 1, k) "[redacted]"  # not ?signature=required
      o = o substr(s, 1, st - 1) m; s = rest }
    s = o s; o = ""; head = ""
    if (dep && (k = index(s, ":"))) { head = substr(s, 1, k); s = substr(s, k + 1) }
    while (match(tolower(s), N "[a-z0-9_]*[\"\047`]?[ \t]*(!?[:=]=*|,)[ \t]*")) {
      st = RSTART; len = RLENGTH; m = substr(s, st, len); b = o substr(s, 1, st - 1)
      lead = ""; if (match(b, /[A-Za-z0-9_-]+$/)) lead = substr(b, RSTART)
      nm = m; sub("[\"\047`]?[ \t]*(!?[:=]=*|,)[ \t]*$", "", nm); comma = (m ~ /,[ \t]*$/)
      w = tolower(nm); match(w, "^" N); wd = substr(w, 1, RLENGTH); tail = substr(nm, RLENGTH + 1)
      if (wd == "pw" && substr(w, 3, 1) == "d") { wd = "pwd"; tail = substr(nm, 4) }  # N has no pwd, see the note above
      o = b m; s = substr(s, st + len); c = substr(s, 1, 1)
      hdr = (wd == "authorization" && tail == "") || (wd == "cookie" && tolower(tail) ~ /^s?$/)
      shw = (wd ~ /^(pw|sig|otp|pin|jwt|salt)$/)
      bare = (tail == "" || (shw && wd != "pw" && wd != "sig" && tolower(tail) ~ /^_?(code|hash|value|number)$/))  # pinCode, otp_code, saltValue
      weak = (shw && bare && wd != "pw" && wd != "sig")
      # a name that only starts like cookie, authorization or a short word (cookieConsent, authorizationUrl, pwa, signal, pinned,
      # salty) or only holds one (shipping, spin), and holds no secret word: step over that word alone, so that a name of
      # this list later in the same name (jwtCookie, signalCookie) is still found
      if ((shw || wd == "cookie" || wd == "authorization") && !hdr && !(shw && bare && (lead !~ /[A-Za-z0-9]$/ || (nm ~ /^[A-Z]/ && lead ~ /[a-z0-9]$/))) && tolower(tail) !~ SW) { o = b substr(m, 1, length(wd)); s = substr(m, length(wd) + 1) s; continue }
      if (comma && !(hdr && m ~ "[\"\047`][ \t]*,")) continue  # "Cookie", "..." is a pair; any other name before a comma is not
      if (meta(tail)) continue
      if (substr(s, 1, 10) == "[redacted]") { o = o "[redacted]"; s = substr(s, 11); continue }
      w = tolower(lead nm); gsub(/-/, "_", w); ui = (w ~ UI)  # X-Api-Key is not such a name, data-key is
      if (c == "\"" || c == "\047" || c == "`") {
        v = substr(s, 2); k = index(v, c)
        if (k == 1) { o = o c c; s = substr(v, 2); continue }
        val = (k == 0) ? v : substr(v, 1, k - 1); end = (k == 0) ? "" : c; s = (k == 0) ? "" : substr(v, k + 1)
        if ((ui && plain(val)) || (weak && harmless(val)) || (wd == "credential" && val ~ /^(include|omit|same-origin)$/)) o = o c val end
        else if (wd == "authorization" && match(val, /^[A-Za-z][A-Za-z-]*[ \t]+/)) o = o c substr(val, 1, RLENGTH) (RLENGTH == length(val) || substr(val, RLENGTH + 1, 1) == "$" ? substr(val, RLENGTH + 1) : "[redacted]") end  # "Basic " + x and `Bearer ${x}` hold no value
        else o = o c "[redacted]" end
      } else if (wd == "authorization" && hdr) {
        r = s; inq = match(r, "[\"\047`]"); if (inq) r = substr(r, 1, inq - 1)  # up to the quote that ends the string, or the end of the line
        rest = substr(s, length(r) + 1)
        if (match(r, /^[A-Za-z][A-Za-z-]*[ \t]+/)) {  # a scheme word (letters only), then the value
          x = substr(r, 1, RLENGTH); r = substr(r, RLENGTH + 1)
          if (match(r, "^[A-Za-z0-9._~+/=:-]+") && RLENGTH >= 8 && substr(r, RLENGTH + 1, 1) ~ /^[ \t]?$/) { o = o x "[redacted]"; s = substr(r, RLENGTH + 1) rest }
        } else if (match(r, "^[A-Za-z0-9._~+/=-]+") && RLENGTH >= 8 && (RLENGTH == length(r) ? (inq || !code) : (!code && substr(r, RLENGTH + 1, 1) ~ /^[ \t]$/))) { o = o "[redacted]"; s = substr(r, RLENGTH + 1) rest }
      } else {
        if (hdr) {  # a Cookie header: the value of each name=value up to the quote that ends the string, or the end of the line
          r = s; inq = match(r, "[\"\047`]"); if (inq) r = substr(r, 1, inq - 1)
          rest = substr(s, length(r) + 1); x = ""
          while (match(r, /[A-Za-z0-9_.-]+=[^;= \t]+/)) { e = index(substr(r, RSTART, RLENGTH), "="); x = x substr(r, 1, RSTART + e - 1) "[redacted]"; r = substr(r, RSTART + RLENGTH) }
          if (x != "") { o = o x; s = r rest; continue } }
        if (!code && match(s, /^[^ \t$<{(=>|&][^ \t]*/)) {
          val = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1); v = val; sub(/[,;})]+$/, "", v)
          if (tolower(v) ~ /^(true|false|null|nil|none|yes|no|on|off|read|write)$/ || (ui && plain(v)) || (weak && harmless(v))) o = o val; else o = o "[redacted]"
        } else if (code && match(s, "^[A-Za-z0-9_.~%+/-]+=*")) {
          c = substr(s, RLENGTH + 1, 1); v = substr(s, 1, RLENGTH)
          if (c ~ /^[ \t]$/ && v ~ /^(lambda|None|True|False|true|false|null|nil|undefined|new|function|async|await|self|this|not)$/) continue  # key=lambda x: ..., not a value
          if (weak && harmless(v)) continue
          if ((substr(o, length(o) - 1) ~ /^[A-Za-z0-9_]=$/ && c ~ "^[&; \t\"\047`]?$") || (RLENGTH >= 8 && c ~ "^[\"\047`]$")) { o = o "[redacted]"; s = substr(s, RLENGTH + 1) } } } }
    s = head o s; o = ""
    while (match(s, "(^|[^A-Za-z0-9])_?auth[\"\047`]?[ \t]*[:=][ \t]*[\"\047`][^\"\047`:$]+:[^\"\047`]+")) {
      st = RSTART; m = substr(s, RSTART, RLENGTH); rest = substr(s, RSTART + RLENGTH)
      match(m, "[:=][ \t]*[\"\047`][^\"\047`:$]+:"); o = o substr(s, 1, st - 1) substr(m, 1, RSTART + RLENGTH - 1) "[redacted]"; s = rest }
    s = o s; o = ""
    while (match(s, "_auth[ \t]*=[ \t]*[A-Za-z0-9+/_-]+=*")) {
      st = RSTART; m = substr(s, RSTART, RLENGTH); rest = substr(s, RSTART + RLENGTH)
      match(m, /^_auth[ \t]*=[ \t]*/); if (length(m) - RLENGTH >= 8) m = substr(m, 1, RLENGTH) "[redacted]"
      o = o substr(s, 1, st - 1) m; s = rest }
    s = o s; o = ""
    while (match(tolower(s), "--[a-z-]*(pass|pwd|secret|token|api-?key|access-?key)[a-z-]*[ \t]+[\"\047]?[^] \t\"\047$<{[-][^ \t\"\047]*")) {
      st = RSTART; m = substr(s, RSTART, RLENGTH); rest = substr(s, RSTART + RLENGTH)
      match(m, /^--[A-Za-z-]+/); w = tolower(substr(m, 1, RLENGTH))
      if (w !~ ("-" MW "$") && w !~ /-(stdin|env|prompt)$/) { match(m, "[ \t]+[\"\047]?"); m = substr(m, 1, RSTART + RLENGTH - 1) "[redacted]" }
      o = o substr(s, 1, st - 1) m; s = rest }
    s = o s; o = ""
    while (match(s, "(mysql|mariadb)[^|;&]* -p[^- \t\"\047$][^ \t\"\047]*")) {
      st = RSTART; m = substr(s, RSTART, RLENGTH); rest = substr(s, RSTART + RLENGTH)
      k = 0; while ((i = index(substr(m, k + 1), " -p")) > 0) k += i
      o = o substr(s, 1, st - 1) substr(m, 1, k + 2) "[redacted]"; s = rest }
    s = o s; o = ""
    while (match(s, "redis-cli[^|;&]* -a[ \t]+[\"\047]?[^- \t\"\047$][^ \t\"\047]*")) {
      st = RSTART; m = substr(s, RSTART, RLENGTH); rest = substr(s, RSTART + RLENGTH)
      k = 0; while ((i = index(substr(m, k + 1), " -a")) > 0) k += i
      match(substr(m, k + 3), "^[ \t]+[\"\047]?"); o = o substr(s, 1, st - 1) substr(m, 1, k + 2 + RLENGTH) "[redacted]"; s = rest }
    s = o s; o = ""
    while (match(s, "sshpass[ \t]+-p[ \t]*[\"\047]?[^ \t\"\047$]+")) {
      st = RSTART; m = substr(s, RSTART, RLENGTH); rest = substr(s, RSTART + RLENGTH)
      match(m, "^sshpass[ \t]+-p[ \t]*[\"\047]?"); o = o substr(s, 1, st - 1) substr(m, 1, RLENGTH) "[redacted]"; s = rest }
    s = o s; o = ""
    while (match(s, "([Bb]earer|Basic)[ \t]+[A-Za-z0-9._~+/=-]+")) {
      st = RSTART; m = substr(s, RSTART, RLENGTH); rest = substr(s, RSTART + RLENGTH)
      match(m, /^[A-Za-z]+[ \t]+/); w = substr(m, RLENGTH + 1)
      if (length(w) >= 16 || (length(w) >= 8 && w !~ /^[A-Z]?[a-z]+$/)) m = substr(m, 1, RLENGTH) "[redacted]"  # not a plain word, as in "Basic authentication"
      o = o substr(s, 1, st - 1) m; s = rest }
    s = o s; o = ""
    while (match(s, "[A-Za-z0-9+/=_-]+")) {
      st = RSTART; w = substr(s, RSTART, RLENGTH); rest = substr(s, RSTART + RLENGTH)
      if (length(w) >= 40 && w ~ /[0-9]/ && w ~ /[A-Z]/ && w ~ /[a-z]/ && mixed(w) && !wordy(w)) w = "[redacted]"
      o = o substr(s, 1, st - 1) w; s = rest }
    s = o s; o = ""
    while (match(s, /[A-Za-z0-9+=_]+/)) { st = RSTART; w = substr(s, RSTART, RLENGTH); rest = substr(s, RSTART + RLENGTH); if (length(w) >= 32 && w ~ /[0-9]/ && !wordy(w)) w = "[redacted]"; o = o substr(s, 1, st - 1) w; s = rest }
    return o s
  }
  BEGIN { while ((getline x < sec) > 0) secl[x] = 1
    P = "(AKIA|ASIA|gh[pousr]_|github_pat_|glpat-|xox[baprs]-|[sr]k_live_|AIza|sk-ant-|sk-proj-|npm_|hvs[.])"
    # SW: the secret words that may stand anywhere in a name. N: those and the ones that must be the whole name or its end
    # (cookie, authorization, pw, sig, otp, pin, jwt, salt).
    SW = "(pass|pwd|secret|token|key|credential|sess(ion)?_?id)"; N = "(pass|pw|secret|token|key|credential|sess(ion)?_?id|cookie|authorization|sig|otp|pin|jwt|salt)"
    # MW: the words that end the name of a place or a setting, MC: the same with a capital, as in camelCase
    MW = "dir directory path file filename folder location url uri endpoint host name type format ttl expiry expires expiration length size count algorithm alg header field column prefix enabled disabled required version policy rounds label placeholder title error tooltip"
    n = split(MW, mw, " "); MW = "("; MC = "("
    for (i = 1; i <= n; i++) { MW = MW (i > 1 ? "|" : "") mw[i]; MC = MC (i > 1 ? "|" : "") toupper(substr(mw[i], 1, 1)) substr(mw[i], 2) }
    MW = MW ")"; MC = MC ")"
    EP[1] = "env([.][A-Za-z0-9_]+|[[][\"\047][A-Za-z0-9_]+[\"\047][]])([ \t]+as[ \t]+[A-Za-z]+)?[!)]*[ \t]*([|][|]|[?][?])[ \t]*[\"\047`]"
    EP[2] = "(getenv|environ[.]get)[(][ \t]*[\"\047][A-Za-z0-9_]+[\"\047][ \t]*,[ \t]*[\"\047`]"
    UI = "^((i18n|accessor|query|data|row|sort|cache|storage|primary|foreign|name|item|group|tab|menu|column|col|field|label|translation|message|msg|locale|list|option|section|route|nav|order|index|parent|child|node)_?)?keys?$" }
  { i = index($0, "\037"); j = index($0, "\036"); src = 0
    if (j && (!i || j < i)) { i = j; src = 1 }
    if (i) { pre = substr($0, 1, i - 1); t = substr($0, i + 1) }
    else if ($0 ~ /^(BLOCK|WARN) / && match($0, /:[0-9]+: /)) { pre = substr($0, 1, RSTART + RLENGTH - 1); t = substr($0, RSTART + RLENGTH) }
    else { pre = ""; t = $0 }
    gsub("[\036\037]", "", t)
    if (src) { p = pre; sub(/^[A-Z]+ [^ ]+ /, "", p); sub(/: $/, "", p); if (p in secl) t = "[redacted] this line also matched a secret rule" }
    line = pre mask(t, pre ~ /\.(ts|tsx|js|jsx|mjs|cjs|rs|go|py|rb|java|kt|swift|dart|php|cs|vue|svelte):[0-9]+: $/, pre ~ /^WARN new-dependency /)
    if (!seen[line]++) print clip(line, 240) }' "$tmp/out" > "$tmp/report"
cat "$tmp/report"
block="$(grep -c '^BLOCK ' "$tmp/report")"; warn="$(grep -c '^WARN ' "$tmp/report")"
nothing=0; [ ${#only[@]} -gt 0 ] && [ "$unread" -ge ${#only[@]} ] && nothing=1
[ "$nothing" = 0 ] || echo "security-scan: none of the ${#only[@]} given paths was read (see the SKIP lines): nothing was checked" >&2
echo "security-scan: $block blocking, $warn warnings"
[ "$block" = 0 ] || exit 1
[ "$nothing" = 0 ] || exit 3
exit 0
