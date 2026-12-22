# shellcheck shell=bash
# db-security-scan.sh and its file list (DB-SCAN-1, found in a review run of 0.16.0): a list given as one argument was read
# as one missing file, and the scan printed "0 blocking, 0 warnings" with exit 0 while a named file held sql.raw with input.
# One case per way to name files, the SKIP lines, the last line and the exit code 3 of a scan that read nothing.
# DB-SCAN-2 (second engineer): a named file below tests/, __tests__/ or build/ was read and blocked although a whole-folder
# scan leaves it out; the folder named as "." printed every path with "./" before it; a full path that reaches the folder
# through a link was "no such file".
# DB-SCAN-3 (fourth round): a named folder with a backslash in its name, a file name with a line break, a line cut inside
# a character, and the header's sentence on exit 0.
dbs_d="$(mktemp -d)"
mkdir -p "$dbs_d/src/repo" "$dbs_d/src/my dir" "$dbs_d/drizzle" "$dbs_d/src/tests" "$dbs_d/src/__tests__" "$dbs_d/build"
printf '%s\n' 'export const q = (x: string) => db.execute(sql.raw(`select ${x}`));' | tee "$dbs_d/src/repo/bad.ts" "$dbs_d/src/repo/bad.test.ts" "$dbs_d/src/tests/helper.ts" "$dbs_d/src/__tests__/a.ts" "$dbs_d/build/out.js" > "$dbs_d/src/my dir/sp ace.ts"
printf '%s\n' 'export const ok = (x: string) => db.execute(sql`select ${x}`);' > "$dbs_d/src/repo/good.ts"
printf 'create table t ();\n' > "$dbs_d/drizzle/0001.sql"; printf '{}\n' > "$dbs_d/package.json"
dbs_run() { dbs_o="$(bash tools/db-security-scan.sh "$dbs_d" "$@" 2>&1)"; dbs_rc=$?; dbs_last="$(printf '%s\n' "$dbs_o" | tail -1)"; }
dbs_has() { printf '%s\n' "$dbs_o" | grep -qE -- "$1"; }
# the list as one argument: one file per line (also with CR LF), and cut at spaces when the line names no file
dbs_run "$(printf 'src/repo/bad.ts\nsrc/repo/good.ts')"
{ [ "$dbs_rc" = 1 ] && dbs_has '^BLOCK sql-raw src/repo/bad.ts:1:' && [ "$dbs_last" = "db-security-scan: 1 blocking, 0 warnings, 2 of 2 named files read" ]; } || bad "db-security-scan: a file list given as one argument, one file per line, must be read (DB-SCAN-1): $dbs_last, exit $dbs_rc"
dbs_run "$(printf 'src/repo/bad.ts\r\nsrc/repo/good.ts\r\n')"
{ [ "$dbs_rc" = 1 ] && [ "$dbs_last" = "db-security-scan: 1 blocking, 0 warnings, 2 of 2 named files read" ]; } || bad "db-security-scan: a file list with CR LF line ends must be read (DB-SCAN-1): $dbs_last, exit $dbs_rc"
dbs_run "src/repo/bad.ts src/repo/good.ts"
{ [ "$dbs_rc" = 1 ] && dbs_has '^BLOCK sql-raw src/repo/bad.ts:1:' && [ "$dbs_last" = "db-security-scan: 1 blocking, 0 warnings, 2 of 2 named files read" ]; } || bad "db-security-scan: a file list given as one argument with spaces between the files must be read (DB-SCAN-1): $dbs_last, exit $dbs_rc"
# one argument per file, a name with a space, a folder, ./ before a name, the full path of a file below the folder
dbs_run src/repo/good.ts
{ [ "$dbs_rc" = 0 ] && [ "$dbs_o" = "db-security-scan: 0 blocking, 0 warnings, 1 of 1 named files read" ]; } || bad "db-security-scan: a clean named file is exit 0 and one line that says 1 of 1 named files read: $dbs_last, exit $dbs_rc"
dbs_run src/repo "src/my dir/sp ace.ts" ./src/repo/good.ts "$dbs_d/src/repo/bad.ts"
{ [ "$dbs_rc" = 1 ] && dbs_has '^BLOCK sql-raw src/my dir/sp ace.ts:1:' && [ "$dbs_last" = "db-security-scan: 2 blocking, 0 warnings, 4 of 4 named files read" ] && ! dbs_has 'bad\.test\.ts'; } || bad "db-security-scan: a named folder, a file name with a space, ./ before a name and a full path below the folder: 4 paths read, 2 hits, no test file: $dbs_last, exit $dbs_rc"
# a scan that read nothing is not a pass: SKIP lines and exit 3
dbs_run backend/src/repo/bad.ts
{ [ "$dbs_rc" = 3 ] && dbs_has "^SKIP backend/src/repo/bad.ts: no such file under $dbs_d\$" && [ "$dbs_last" = "db-security-scan: 0 blocking, 0 warnings, 0 of 1 named files read" ]; } || bad "db-security-scan: a named path that is not there must print SKIP, 0 of 1 named files read and exit 3: $dbs_last, exit $dbs_rc"
dbs_run drizzle/0001.sql package.json src/repo/bad.test.ts
{ [ "$dbs_rc" = 3 ] && dbs_has '^SKIP drizzle/0001.sql: not scanned, not a \.ts, \.tsx, \.js or \.mjs file$' && dbs_has '^SKIP src/repo/bad.test.ts: not scanned, a test file$' && [ "$dbs_last" = "db-security-scan: 0 blocking, 0 warnings, 0 of 3 named files read" ]; } || bad "db-security-scan: named files it never reads must each print SKIP with the reason, and exit 3 when none was read: $dbs_last, exit $dbs_rc"
dbs_run ""
{ [ "$dbs_rc" = 3 ] && [ "$dbs_o" = "db-security-scan: 0 blocking, 0 warnings, 0 of 0 named files read" ]; } || bad "db-security-scan: an empty file list reads nothing: exit 3, and the whole folder is not scanned in its place: $dbs_last, exit $dbs_rc"
dbs_run nope.ts src/repo/good.ts package.json
{ [ "$dbs_rc" = 0 ] && dbs_has '^SKIP nope.ts: no such file under ' && [ "$dbs_last" = "db-security-scan: 0 blocking, 0 warnings, 1 of 3 named files read" ]; } || bad "db-security-scan: one file read and two not: exit 0, and the last line says 1 of 3: $dbs_last, exit $dbs_rc"
# DB-SCAN-2: a named path at or below a folder the scan leaves out is not read, as in a whole-folder scan
dbs_run src/tests/helper.ts src/__tests__/a.ts build/out.js src/tests
{ [ "$dbs_rc" = 3 ] && dbs_has '^SKIP src/tests/helper.ts: not scanned, at or below tests/ ' && dbs_has '^SKIP src/__tests__/a.ts: not scanned, at or below __tests__/ ' && dbs_has '^SKIP build/out.js: not scanned, at or below build/ ' && dbs_has '^SKIP src/tests: not scanned, at or below tests/ ' && ! dbs_has '^BLOCK' && [ "$dbs_last" = "db-security-scan: 0 blocking, 0 warnings, 0 of 4 named files read" ]; } || bad "db-security-scan: a named file below tests/, __tests__/ or build/ must print SKIP and not be read, as a whole-folder scan leaves it out (DB-SCAN-2): $dbs_last, exit $dbs_rc"
dbs_run src/tests/helper.ts src/repo/good.ts
{ [ "$dbs_rc" = 0 ] && [ "$dbs_last" = "db-security-scan: 0 blocking, 0 warnings, 1 of 2 named files read" ]; } || bad "db-security-scan: a test helper beside a clean file: 1 of 2 read, exit 0 (DB-SCAN-2): $dbs_last, exit $dbs_rc"
# the folder named as ".": the same lines as with no file named, then the count
dbs_all="$(bash tools/db-security-scan.sh "$dbs_d" 2>&1 | grep -v '^db-security-scan: ')"
dbs_run .
{ [ "$dbs_rc" = 1 ] && [ "$(printf '%s\n' "$dbs_o" | grep -v '^db-security-scan: ')" = "$dbs_all" ] && ! dbs_has '^BLOCK [a-z-]* \./' && [ "$dbs_last" = "db-security-scan: 2 blocking, 0 warnings, 1 of 1 named files read" ]; } || bad "db-security-scan: the folder named as . must print the same lines as a whole-folder scan, with no ./ before a path (DB-SCAN-2): $dbs_last, exit $dbs_rc"
# a full path that reaches the folder through a link (on macOS /tmp and /var are links)
dbs_p="$(cd "$dbs_d" && pwd -P)"
if ln -s "$dbs_p" "$dbs_d.link" 2>/dev/null; then
  dbs_o="$(bash tools/db-security-scan.sh "$dbs_d.link" "$dbs_p/src/repo/bad.ts" 2>&1)"; dbs_rc=$?; dbs_last="$(printf '%s\n' "$dbs_o" | tail -1)"
  { [ "$dbs_rc" = 1 ] && dbs_has '^BLOCK sql-raw src/repo/bad.ts:1:' && [ "$dbs_last" = "db-security-scan: 1 blocking, 0 warnings, 1 of 1 named files read" ]; } || bad "db-security-scan: a full path below the folder must be read also when the folder was given through a link (DB-SCAN-2): $dbs_last, exit $dbs_rc"
  rm -f "$dbs_d.link"
fi
# no file named: the whole folder, the last line as before
dbs_run
{ [ "$dbs_rc" = 1 ] && [ "$dbs_last" = "db-security-scan: 2 blocking, 0 warnings" ]; } || bad "db-security-scan: with no file named the whole folder is scanned and the last line has no file count: $dbs_last, exit $dbs_rc"
bash tools/db-security-scan.sh "$dbs_d/none" >/dev/null 2>&1; [ $? = 2 ] || bad "db-security-scan: a missing folder must exit 2"
# DB-SCAN-3 (fourth round), on a folder of its own:
# a named folder with a backslash in its name was scanned and still reported as not scanned and not counted (awk -v read
# the backslash as an escape), so a clean folder of that kind ended with exit 3
dbs_e="$(mktemp -d)"; mkdir -p "$dbs_e/a/src/a\\tb" "$dbs_e/b/src" "$dbs_e/c/src"
printf '%s\n' 'export const ok = (x: string) => db.execute(sql`select ${x}`);' > "$dbs_e/a/src/a\\tb/q.ts"
dbs_o="$(bash tools/db-security-scan.sh "$dbs_e/a" 'src/a\tb' 2>&1)"; dbs_rc=$?
{ [ "$dbs_rc" = 0 ] && [ "$dbs_o" = "db-security-scan: 0 blocking, 0 warnings, 1 of 1 named files read" ]; } || bad "db-security-scan: a named folder with a backslash in its name was read: 1 of 1 named files read, exit 0, no SKIP line (DB-SCAN-3): $(printf '%s' "$dbs_o" | tr '\n' '|'), exit $dbs_rc"
# a file whose name holds a line break was printed as two report lines and counted twice: it is left out, with a SKIP line
for dbs_p in one two "new
line"; do printf '%s\n' 'export const q = (x: string) => db.execute(sql.raw(`select ${x}`));' > "$dbs_e/b/src/$dbs_p.ts"; done
if [ -f "$dbs_e/b/src/new
line.ts" ]; then
  dbs_o="$(bash tools/db-security-scan.sh "$dbs_e/b" 2>&1)"; dbs_rc=$?
  { [ "$dbs_rc" = 1 ] && [ "$(printf '%s\n' "$dbs_o" | grep -c '^BLOCK ')" = 2 ] && printf '%s\n' "$dbs_o" | grep -qx 'SKIP src/new?line.ts: not scanned, a line break in the file name' && [ "$(printf '%s\n' "$dbs_o" | tail -1)" = "db-security-scan: 2 blocking, 0 warnings" ]; } || bad "db-security-scan: a file with a line break in its name must be left out with one SKIP line, and the other two files give 2 blocking (DB-SCAN-3): $(printf '%s' "$dbs_o" | tr '\n' '|'), exit $dbs_rc"
fi
# a report line is cut at 220 bytes, and never inside a character: three lines of Lao letters (3 bytes each) that start
# 1, 2 and 3 bytes apart
dbs_p="$(printf '\340\272\252%.0s' 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20)"; dbs_p="$dbs_p$dbs_p$dbs_p$dbs_p$dbs_p"
printf 'const a = "%s"; db.execute(sql.raw(q));\n' "$dbs_p" > "$dbs_e/c/src/f1.ts"; printf 'const ab = "%s"; db.execute(sql.raw(q));\n' "$dbs_p" > "$dbs_e/c/src/f2.ts"; printf 'const abc = "%s"; db.execute(sql.raw(q));\n' "$dbs_p" > "$dbs_e/c/src/f3.ts"
# dbs_lao: for each "BLOCK sql-raw src/f" line its length in bytes and the number of bytes above \177 left when every
# whole Lao letter is taken out (0: the line does not end inside a letter)
dbs_q="$(printf '\340\272\252')"
dbs_lao() {
  local l
  while IFS= read -r l; do
    case "$l" in "BLOCK sql-raw src/f"*) printf '%s/%s ' "$(printf '%s' "$l" | wc -c | tr -d ' ')" "$(printf '%s' "${l//$dbs_q/}" | LC_ALL=C tr -d '\000-\177' | wc -c | tr -d ' ')" ;; esac
  done
}
dbs_o="$(bash tools/db-security-scan.sh "$dbs_e/c" 2>&1 | dbs_lao | tr ' ' '\n' | grep . | sort | tr '\n' ' ')"
[ "$dbs_o" = "218/0 219/0 220/0 " ] || bad "db-security-scan: a report line cut at 220 bytes must not end inside a character: three lines of Lao text must be 218, 219 and 220 bytes long with no part of a letter at the end, got: $dbs_o(DB-SCAN-3)"
# the header says what exit 0 means as SECURITY.md and security-scan.sh do: no BLOCK line (a WARN line also ends with exit 0)
dbs_p="$(sed -n '2,/^dir=/p' tools/db-security-scan.sh)"
{ printf '%s\n' "$dbs_p" | grep -qF 'exit 0 means no BLOCK line was printed (WARN lines may be), not that the code is safe.' && ! printf '%s\n' "$dbs_p" | grep -q 'exit 0 means no pattern matched'; } || bad "db-security-scan.sh: the header must say that exit 0 means no BLOCK line was printed, not that no pattern matched (a WARN match also ends with exit 0)"
rm -rf "$dbs_d" "$dbs_e"
