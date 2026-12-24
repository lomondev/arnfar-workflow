#!/usr/bin/env bash
# review-instructions.sh <mode file | mode> [step ...]: print what the reviewer of one /review-standards mode follows.
#   <mode file>  the path of the `Review mode:` line of the reviewer's prompt: .../review-standards/modes/<mode>.md
#                (this plugin's copy, or a project's or user's full copy of the skill), or the bare mode name,
#                which reads this plugin's copy. Modes with a reviewer: handoff, code, security, ux.
#   [step ...]   steps of that file that add to the instructions, as the `Add:` line of the prompt names them
#                (code: 4m for an Expo diff, 4i with frontend-i18n, 4d for a desktop diff).
# It prints the text the mode file quotes after `these instructions: "`, then the added part of each named step,
# with <plugin-root> written as this plugin's folder. The `reviewer` agent runs it in its first response, so the
# orchestrator does not write that text into every reviewer prompt (its own output, and its context, once per
# launch). A sub-agent with no such agent file gets the same text pasted by the orchestrator instead.
# It reads that one file and changes nothing. Runs on bash 3.2.
# Exit 0; 1 the file quotes no instructions, or a named step is not one that adds to them; 2 usage, a mode with
# no reviewer, or a path that is not a mode file of review-standards.
# bash 5.2 and later replace an "&" in the new text of ${var//old/new} with the matched text (hooks/session-start.sh).
shopt -u patsub_replacement 2>/dev/null
root="$(cd "${0%/*}/.." && pwd -P)"
usage() { echo "usage: review-instructions.sh <.../review-standards/modes/<mode>.md | handoff | code | security | ux> [step ...]" >&2; exit 2; }
[ $# -ge 1 ] || usage
arg="$1"; shift
mode="${arg##*/}"; mode="${mode%.md}"
case "$mode" in handoff|code|security|ux) ;; *) echo "review-instructions.sh: '$mode' is not a mode with a reviewer (handoff, code, security, ux)" >&2; exit 2 ;; esac
case "$arg" in
  handoff|code|security|ux) file="$root/skills/review-standards/modes/$mode.md" ;;
  */review-standards/modes/"$mode".md) file="$arg" ;;
  *) echo "review-instructions.sh: '$arg' is not a mode file of review-standards" >&2; exit 2 ;;
esac
[ -f "$file" ] || { echo "review-instructions.sh: no such file: $file" >&2; exit 2; }
# The launch step is one line that ends with the closing quote of the instructions (tools/checks/review-checklists.sh
# reads it the same way). A file saved with CRLF line ends is read like one with LF.
text="$(tr -d '\r' < "$file" | sed -n 's/.*these instructions: "\(.*\)"$/\1/p' | head -1)"
[ -n "$text" ] || { echo "review-instructions.sh: $file quotes no reviewer instructions (no line with: these instructions: \"...\")" >&2; exit 1; }
out="Reviewer instructions, mode $mode (from $file):"$'\n'"${text//<plugin-root>/$root}"
for step in "$@"; do
  case "$step" in *[!0-9a-z]*|'') echo "review-instructions.sh: '$step' is not a step id (4m, 4i, 4d)" >&2; exit 2 ;; esac
  line="$(tr -d '\r' < "$file" | grep -E "^$step\. " | head -1)"
  case "$line" in
    *"add to the reviewer's instructions: "*) add="${line#*add to the reviewer\'s instructions: }" ;;
    *) echo "review-instructions.sh: step $step of $file does not add to the reviewer's instructions" >&2; exit 1 ;;
  esac
  out="$out"$'\n\n'"Added by step $step: ${add//<plugin-root>/$root}"
done
printf '%s\n' "$out"
