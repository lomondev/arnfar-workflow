#!/usr/bin/env bash
# health-check.sh [--live] [--log <file>]: one maintenance report for the plugin. It changes nothing in the repo.
#   Always: tools/check-plugin.sh, shell syntax, shellcheck (when installed), the manifests and the work-tracker
#           tests (claude CLI, when installed), and the model names the plugin uses.
#   --live: one tiny `claude -p` request per model alias, to see that it runs and which model id it is today.
#           Four small real requests on your account, each billed at its model's price. CI never passes this flag.
#           A request with no answer after 120 seconds is stopped and counted as FAIL, so a scheduled run always ends.
#   --log <file>: with --live, a line "date<TAB>alias<TAB>previous id<TAB>current id" is appended when an alias
#           runs on another id than the last line of that file says (the first run records every alias).
# One line per check: PASS | FAIL | SKIP | INFO <check>: <detail>. Exit 1 on any FAIL, 2 on a bad argument.
# A file above 95 percent of a size limit is an "INFO plugin checks: headroom: ..." line, not a failure.
# Run it before a release, after a Claude Code update, and on a schedule (docs/maintenance.md).
start="$PWD"  # a --log path that is not a full path is meant from here, not from the plugin folder
root="$(cd "${0%/*}/.." && pwd -P)"; cd "$root" || exit 2
live=""; log=""
while [ $# -gt 0 ]; do
  case "$1" in
    --live) live=1 ;;
    --log) log="${2:-}"; [ -n "$log" ] || { echo "health-check.sh: --log needs a file" >&2; exit 2; }; shift ;;
    *) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
  esac
  shift
done
[ -z "$log" ] || [ -n "$live" ] || { echo "health-check.sh: --log needs --live" >&2; exit 2; }
case "$log" in ''|/*) ;; *) log="$start/$log" ;; esac
fail=0
say() { printf '%-4s %s: %s\n' "$1" "$2" "$3"; [ "$1" != FAIL ] || fail=1; }
# run <check> <command...>: PASS with the last output line that is not a "WARN  " line. FAIL with the "FAIL  " lines
# of the output (the first five, then how many more there are), or its last five lines when it has none, or the exit
# code when it printed nothing else. A "WARN  " line (check-plugin.sh prints one for a file near its size limit) is shown
# as INFO in both cases, so it never hides a FAIL line and is never lost on a pass.
run() {
  local name="$1" out rc=0 w n; shift
  out="$("$@" 2>&1)" || rc=$?
  if [ "$rc" = 0 ]; then say PASS "$name" "$(printf '%s\n' "$out" | grep -v '^WARN  ' | tail -1)"
  else
    n="$(printf '%s\n' "$out" | grep -c '^FAIL  ')"
    w="$(printf '%s\n' "$out" | grep '^FAIL  ' | head -5 | tr '\n' ' ')"
    [ "$n" -le 5 ] || w="$w(and $((n - 5)) more: run the check itself to see every FAIL line)"
    [ -n "$w" ] || w="$(printf '%s\n' "$out" | grep -v '^WARN  ' | tail -5 | tr '\n' ' ')"
    case "$w" in *[![:space:]]*) ;; *) w="exit code $rc, and it printed no line that says why" ;; esac
    say FAIL "$name" "$w"
  fi
  # not in a pipe: say sets fail in this shell
  while IFS= read -r w; do
    case "$w" in 'WARN  '*) say INFO "$name" "${w#WARN  }" ;; esac
  done <<RUN_EOF
$out
RUN_EOF
}
# limit <seconds> <command...>: the command's exit code, or 124 when it ran too long and was stopped.
limit() {
  local secs="$1" p w rc; shift
  # set -m: the command gets a process group of its own, so what it started is stopped with it.
  set -m; "$@" & p=$!; set +m
  ( sleep "$secs"; kill -- "-$p" 2>/dev/null || kill "$p" 2>/dev/null ) >/dev/null 2>&1 & w=$!
  wait "$p" 2>/dev/null; rc=$?
  pkill -P "$w" 2>/dev/null; kill "$w" 2>/dev/null; wait "$w" 2>/dev/null
  [ "$rc" != 143 ] || rc=124
  return "$rc"
}

echo "arnfar-workflow $(sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' .claude-plugin/plugin.json | head -1), $(date +%Y-%m-%d), $(uname -s), bash ${BASH_VERSION%%(*}"
run "plugin checks" bash tools/check-plugin.sh
syntax() { local f; for f in tools/*.sh tools/checks/*.sh hooks/*.sh skills/*/scripts/*.sh; do bash -n "$f" || return 1; done; echo "$(ls tools/*.sh tools/checks/*.sh hooks/*.sh skills/*/scripts/*.sh | wc -l | tr -d ' ') scripts parse"; }
run "shell syntax" syntax
if command -v shellcheck >/dev/null 2>&1; then
  lint() { shellcheck -S warning tools/*.sh tools/checks/*.sh hooks/*.sh skills/*/scripts/*.sh && echo "no warnings in tools/, hooks/ and skills/*/scripts/"; }
  run "shellcheck" lint
else say SKIP "shellcheck" "not installed"; fi
if command -v claude >/dev/null 2>&1; then
  say INFO "claude" "$(claude --version 2>/dev/null | head -1)"
  validate() { claude plugin validate . >/dev/null && claude plugin validate mods/work-tracker >/dev/null && echo "both manifests are valid"; }
  run "manifests" validate
  tests() { claude plugin test mods/work-tracker 2>&1 | grep -E '^ *[0-9]+ (pass|fail)' | tr '\n' ' '; [ "${PIPESTATUS[0]}" = 0 ]; }
  run "work-tracker tests" tests
else
  say SKIP "manifests" "no claude CLI on PATH"; say SKIP "work-tracker tests" "no claude CLI on PATH"
fi
command -v node >/dev/null 2>&1 || command -v bun >/dev/null 2>&1 || say FAIL "runtime" "neither node nor bun: the model hook, plan-graph.mjs and project-map.mjs do nothing here"

# The installed copy. Claude Code keeps one folder per installed version, so a change released under a version
# that is already installed never reaches that install: 0.15.0 was used for two commits and the second one
# only arrived after a reinstall. Compared: the folders an install runs (not docs, evals or mods).
ver="$(sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' .claude-plugin/plugin.json | head -1)"
inst="$HOME/.claude/plugins/cache/arnfar/arnfar-workflow"
if [ -d "$inst/$ver" ]; then
  n=0; for d in skills hooks agents tools .claude-plugin; do n=$((n + $(diff -rq -x .DS_Store "$inst/$ver/$d" "$d" 2>/dev/null | grep -c .))); done
  if [ "$n" = 0 ]; then say INFO "installed copy" "$ver is installed and equal to this folder"
  else say INFO "installed copy" "$ver is installed and differs from this folder in $n files: release these changes under a new version, or installs keep the old files"; fi
elif [ -d "$inst" ]; then say INFO "installed copy" "newest installed is $(ls "$inst" | sort -t. -k1,1n -k2,2n -k3,3n | tail -1), this folder is $ver"
else say SKIP "installed copy" "arnfar-workflow@arnfar is not installed on this machine"; fi

# Model names. The plugin names aliases only; Claude Code moves an alias to the newest model of its family,
# so there is no model id here to upgrade by hand. check-plugin.sh (17) fails on a pinned id.
aliases="$(sed -n 's/^const RANK = {\(.*\)}$/\1/p' hooks/agent-model.mjs | tr ',' '\n' | sed 's/:.*//; s/ //g' | tr '\n' ' ')"
say INFO "model aliases" "${aliases:-none read}(hooks/agent-model.mjs); agents say: $(sed -n 's/^model: //p' agents-src/*.md | sort | uniq -c | tr -s ' ' | tr '\n' ';')"
for v in ANTHROPIC_DEFAULT_FABLE_MODEL ANTHROPIC_DEFAULT_OPUS_MODEL ANTHROPIC_DEFAULT_SONNET_MODEL ANTHROPIC_DEFAULT_HAIKU_MODEL CLAUDE_CODE_SUBAGENT_MODEL; do
  [ -z "${!v:-}" ] || say INFO "model pin" "$v=${!v} is set in this shell: that alias does not follow new releases here"
done

if [ -n "$live" ]; then
  if ! command -v claude >/dev/null 2>&1; then say FAIL "live models" "no claude CLI on PATH"
  else
    work="$(mktemp -d)"
    # An empty folder, so no project file is read; CLAUDECODE unset, so this works from inside a session.
    ask() { cd "$work" && exec env -u CLAUDECODE claude -p --model "$1" --output-format json --max-turns 1 "Reply with the single word: ok" < /dev/null > "$work/$1.json" 2> "$work/$1.err"; }
    for a in $aliases; do
      limit "${HEALTH_LIVE_SECONDS:-120}" ask "$a"
      [ $? != 124 ] || { say FAIL "live $a" "no answer in ${HEALTH_LIVE_SECONDS:-120} seconds, stopped"; continue; }
      line="$(python3 - "$work/$a.json" "$a" <<'PY'
import json, sys
try:
    d = json.load(open(sys.argv[1]))
except Exception:
    print("FAIL\t-\tno JSON answer"); sys.exit()
ids = sorted(d.get("modelUsage") or {})
mine = [i for i in ids if sys.argv[2] in i] or ids
if d.get("is_error") or not mine:
    print("FAIL\t-\t" + " ".join(str(d.get("result") or d.get("api_error_status") or d.get("subtype") or "no model in the answer").split())[:160])
else:
    print("PASS\t%s\t%s" % (mine[0], "also ran: " + ",".join(i for i in ids if i != mine[0]) if len(ids) > 1 else ""))
PY
)"
      st="${line%%$'\t'*}"; rest="${line#*$'\t'}"; id="${rest%%$'\t'*}"; note="${rest#*$'\t'}"
      if [ "$st" != PASS ]; then say FAIL "live $a" "$note $(head -c 160 "$work/$a.err" 2>/dev/null | tr '\n' ' ')"; continue; fi
      # A full id whose family differs from the alias means the host fell back to another model.
      case "$id" in
        *"$a"*) say PASS "live $a" "runs as $id${note:+ ($note)}" ;;
        *) say FAIL "live $a" "answered by $id: the alias is not available and the host fell back"; continue ;;
      esac
      if [ -n "$log" ]; then
        prev="$(awk -F'\t' -v a="$a" '$2 == a { p = $4 } END { print p }' "$log" 2>/dev/null)"
        if [ "$prev" != "$id" ]; then
          printf '%s\t%s\t%s\t%s\n' "$(date +%Y-%m-%d)" "$a" "${prev:--}" "$id" >> "$log" && say INFO "model change" "$a: ${prev:-first record} -> $id (logged)"
        fi
      fi
    done
    rm -rf "$work"
  fi
else say SKIP "live models" "pass --live to send one small request per alias"; fi

[ $fail = 0 ] && echo "RESULT: healthy" || echo "RESULT: FAIL lines above need a fix before a release"
exit $fail
