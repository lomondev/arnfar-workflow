#!/usr/bin/env bash
# skill-checklist.sh: print the review checklist of one skill, for a code reviewer.
#   skill-checklist.sh <skill name or path> [repo folder]
# A name is resolved as tools/resolve-skill.sh does (project, user, then this plugin), from the repo folder
# (default: $PWD). An argument with a "/" in it, or one that ends in .md, is a path: a SKILL.md or its folder.
# Prints, on stdout:
#   line 1   the absolute path of the SKILL.md
#   line 2   "Sections:" and every "## " and "### " heading of the file with its line number
#   then     each checklist section, every line with its real line number (the format of cat -n)
# A checklist section is a "## " heading, outside a code fence, whose title has the word "checklist",
# "checklists", "smell" or "smells" (any case), with its text up to the next "# " or "## " heading. When one of
# those titles also has the word "review", only the titles with "review" are printed (a build checklist beside a
# review checklist).
# A skill outside this plugin's skills/ folder (a project's or a user's own) counts only with "review" in the
# title ("## Review checklist"): the checklists of this plugin are checked against their skills, and a setup or
# release checklist of another skill is not a list a reviewer can use in place of the skill.
# Exit: 0 printed, 1 skill not found, 2 usage, 3 no review checklist (nothing on stdout, one line on stderr:
# the reviewer then reads the skill in full). Reads files only. Written for bash 3.2 and POSIX awk.
set -u

here="$(cd "$(dirname "$0")" && pwd -P)"

case "${1:-}" in
  -h|--help|"") sed -n '2,18p' "$0"; exit 2 ;;
esac
[ $# -le 2 ] || { echo "usage: skill-checklist.sh <skill name or path> [repo folder]" >&2; exit 2; }

arg="$1"; start="${2:-$PWD}"
case "$arg" in
  */*|*.md)
    file="$arg"
    [ -d "$file" ] && file="${file%/}/SKILL.md"
    [ -f "$file" ] || { echo "NOT FOUND: no skill file at $arg" >&2; exit 1; }
    ;;
  *)
    file="$(bash "$here/resolve-skill.sh" "$arg" "$start")" || exit 1
    ;;
esac
# the physical path, so a link into this plugin counts as this plugin's skill
file="$(cd "$(dirname "$file")" && pwd -P)/$(basename "$file")"
own=1
case "$file" in "$(cd "$here/.." && pwd -P)/skills/"*) own=0 ;; esac

out="$(awk -v own="$own" '
  function title_of(s) { sub(/^###? +/, "", s); return s }
  function has_word(s, re) { return (" " tolower(s) " ") ~ ("[^a-z]" re "[^a-z]") }
  { sub(/\r$/, ""); line[NR] = $0 }
  END {
    n = NR; fence = 0; front = (line[1] == "---"); heads = 0; picks = 0; any_review = (own == 1)
    for (i = 1; i <= n; i++) {
      l = line[i]
      if (front) { if (i > 1 && l == "---") front = 0; continue }
      if (l ~ /^[ \t]*(```|~~~)/) { fence = !fence; continue }
      if (fence) continue
      if (l ~ /^# /) { stop[i] = 1; continue }
      if (l ~ /^### /) { heads++; head_at[heads] = i; continue }
      if (l ~ /^## /) {
        stop[i] = 1; heads++; head_at[heads] = i
        t = title_of(l)
        if (has_word(t, "(checklists?|smells?)")) {
          picks++; pick_at[picks] = i; pick_review[picks] = has_word(t, "review(s|er|ers)?")
          if (pick_review[picks]) any_review = 1
        }
      }
    }
    if (!picks) exit 3
    printf "Sections:"
    for (h = 1; h <= heads; h++) printf "%s %d %s", (h > 1 ? " |" : ""), head_at[h], title_of(line[head_at[h]])
    printf "\n"
    for (p = 1; p <= picks; p++) {
      if (any_review && !pick_review[p]) continue
      last = pick_at[p]
      for (j = pick_at[p] + 1; j <= n && !(j in stop); j++) if (line[j] !~ /^[ \t]*(---+)?[ \t]*$/) last = j
      if (last == pick_at[p]) continue
      printf "\n"
      for (j = pick_at[p]; j <= last; j++) printf "%6d\t%s\n", j, line[j]
      shown++
    }
    if (!shown) exit 3
  }
' "$file")"
rc=$?
if [ "$rc" = 3 ] || { [ "$rc" = 0 ] && [ -z "$out" ]; }; then
  if [ "$own" = 1 ]; then
    echo "NO CHECKLIST: $file is not a skill of this plugin and has no section headed as a review checklist; read the skill in full" >&2
  else
    echo "NO CHECKLIST: $file has no checklist section; read the skill in full" >&2
  fi
  exit 3
fi
[ "$rc" = 0 ] || { echo "skill-checklist.sh: cannot read $file" >&2; exit 1; }
printf '%s\n%s\n' "$file" "$out"
