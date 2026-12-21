#!/usr/bin/env bash
# db-security-scan.sh <backend folder> [file...]: grep tripwire for the database mistakes of skills/database-security.
# With files (paths relative to the folder, such as the files of a diff) only those are scanned; without, the whole folder.
# Prints "BLOCK|WARN <rule> <file>:<line>: <text>". Exit 1 on any BLOCK, 0 otherwise, 2 on a bad argument.
# A line carrying "db-scan: allow <reason>" is skipped. Tests, node_modules and build output are not scanned.
# Raw SQL in scripts/ and database/ (hand-written migrations) and dev passwords for localhost are WARN, not BLOCK.
# It reads one line at a time: exit 0 means no pattern matched, not that the code is safe.
dir="${1:-}"; [ -d "$dir" ] || { echo "usage: db-security-scan.sh <backend folder> [file...]" >&2; exit 2; }
cd "$dir" || exit 2
shift
only=("$@")
block=0; warn=0

files() {
  local roots=(.) f
  if [ ${#only[@]} -gt 0 ]; then
    roots=()
    for f in "${only[@]}"; do [ -f "$f" ] && roots+=("./${f#./}"); done  # a deleted file has nothing to scan
    [ ${#roots[@]} -gt 0 ] || return 0
  fi
  find "${roots[@]}" \( -name node_modules -o -name dist -o -name build -o -name coverage -o -name .git -o -name __tests__ -o -name tests -o -name test-support \) -prune -o \
    -type f \( -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.mjs' \) \
    ! -name '*.test.*' ! -name '*.spec.*' ! -name '*.harness.*' -print0
}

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
    printf '%s %s %s\n' "$lv" "$rule" "$hit" | cut -c1-220
    if [ "$lv" = BLOCK ]; then block=$((block + 1)); else warn=$((warn + 1)); fi
  done < <(files | xargs -0 grep $flags -e "$re" /dev/null 2>/dev/null | grep -v 'db-scan: allow' | grep -vE '^[^:]+:[0-9]+:[[:space:]]*(//|\*|/\*)')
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
    echo "BLOCK drizzle-version $pkg: $v, upgrade to 0.45.2 or later (CVE-2026-39356)"; block=$((block + 1))
  fi
fi

echo "db-security-scan: $block blocking, $warn warnings"
[ "$block" = 0 ]
