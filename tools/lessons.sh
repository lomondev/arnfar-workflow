#!/usr/bin/env bash
# lessons.sh: the project's lessons file (skills/skill-lessons/SKILL.md). One line per lesson:
#   - <date> | <skill> | <scope> | <status> | <feature>/<task> | <rule>
# scope: project | general      status: open | applied | rejected
#   lessons.sh add <handoff-root> <skill|none> <project|general> <source> "<rule>"   append; refuses a duplicate
#   lessons.sh list <handoff-root> [skill]      open lessons, numbered (nothing printed when there are none)
#   lessons.sh pending <handoff-root>           general lessons still open: the queue for the plugin's skills
#   lessons.sh mark <handoff-root> <n> <open|applied|rejected>
#   lessons.sh drop <handoff-root> <n>          remove line n (to merge two lessons into one)
# <handoff-root> is <workspace>/docs/handoffs (or <workspace>/plans in Arnfar platform mode). <n> is the number
# `list` and `pending` print: the position among all lesson lines of the file.
set -u
cmd="${1:-}"; root="${2:-}"
[ -n "$cmd" ] && [ -n "$root" ] || { sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
f="$root/lessons.md"; max_open=40
one_line() { printf '%s' "$1" | tr '\n\r\t|' '    ' | sed 's/  */ /g; s/^ //; s/ $//'; }
norm() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr -cd '[:alnum:]'; }
rows() { [ -f "$f" ] && grep -n '^- [0-9]\{4\}-[0-9][0-9]-[0-9][0-9] | ' "$f"; }   # "<file line>:<lesson line>"
show() { # <awk condition on fields: $2 skill, $3 scope, $4 status> [skill, compared as ENVIRON["WANT"]]
  # The condition is program text and always one of the fixed strings below. A value from the caller
  # goes in through the environment: pasted into the program, a skill name could run a command.
  rows | WANT="${2:-}" awk -F' [|] ' -v OFS=' | ' "{ n++; sub(/^[0-9]+:- /, \"\", \$1) } $1 { print n \". \" \$2, \$3, \$4, \$5, \$6 }"
}
case "$cmd" in
  add)
    skill="$(one_line "${3:-}")"; scope="${4:-}"; src="$(one_line "${5:-}")"; rule="$(one_line "${6:-}")"
    [ -n "$skill" ] && [ -n "$src" ] && [ -n "$rule" ] || { echo "lessons.sh add: skill, source and rule are required" >&2; exit 2; }
    case "$scope" in project|general) ;; *) echo "lessons.sh add: scope must be project or general" >&2; exit 2;; esac
    [ "${#rule}" -le 200 ] || { echo "lessons.sh add: the rule has ${#rule} characters (max 200): say it shorter" >&2; exit 2; }
    key="$(norm "$skill$rule")"
    while IFS= read -r line; do
      l="${line#*:}"; s="$(printf '%s' "$l" | awk -F' [|] ' '{print $2}')"; r="$(printf '%s' "$l" | awk -F' [|] ' '{print $6}')"
      [ "$(norm "$s$r")" = "$key" ] && { echo "duplicate, kept: $l"; exit 0; }
    done <<EOF
$(rows)
EOF
    mkdir -p "$root" || exit 2
    [ -f "$f" ] || printf '# Lessons\n\nOne line per lesson, written by tools/lessons.sh of the arnfar-workflow plugin (skill: skill-lessons). Plans read the open lines.\n\n' > "$f"
    line="- $(date +%Y-%m-%d) | $skill | $scope | open | $src | $rule"
    printf '%s\n' "$line" >> "$f" && echo "added: $line"
    open="$(rows | grep -c ' | open | ')"
    [ "$open" -gt "$max_open" ] && echo "note: $open open lessons (max $max_open): merge the closest ones (drop, then add)"
    exit 0 ;;
  list)
    want="${3:-}"
    if [ -n "$want" ]; then show '$4 == "open" && $2 == ENVIRON["WANT"]' "$(one_line "$want")"; else show '$4 == "open"'; fi ;;
  pending) show '$4 == "open" && $3 == "general"' ;;
  mark|drop)
    n="${3:-}"; st="${4:-}"
    case "$n" in ''|*[!0-9]*) echo "lessons.sh $cmd: give the lesson number" >&2; exit 2;; esac
    ln="$(rows | sed -n "${n}p" | cut -d: -f1)"
    [ -n "$ln" ] || { echo "lessons.sh $cmd: no lesson $n in $f" >&2; exit 1; }
    tmp="$(mktemp)" || exit 2
    if [ "$cmd" = drop ]; then awk -v ln="$ln" 'NR != ln' "$f" > "$tmp"
    else
      case "$st" in open|applied|rejected) ;; *) rm -f "$tmp"; echo "lessons.sh mark: status must be open, applied or rejected" >&2; exit 2;; esac
      awk -F' [|] ' -v OFS=' | ' -v ln="$ln" -v st="$st" 'NR == ln { $4 = st } { print }' "$f" > "$tmp"
    fi
    cat "$tmp" > "$f" && rm -f "$tmp" && echo "$cmd $n: done" ;;
  *) echo "lessons.sh: unknown command $cmd" >&2; exit 2 ;;
esac
