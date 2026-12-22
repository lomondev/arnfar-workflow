#!/usr/bin/env bash
# Runs agent-model.mjs on node or bun, whichever the machine has and can run it. With neither, the
# launch goes on unchanged (exit 0, no output): the model rule is then only the skill's.
# The same holds for a runtime that is there but cannot run the script (a node too old for its syntax):
# that used to print the runtime's error on every launch, exit 1, and never try bun. The input is read
# once, so the second runtime gets it too. The script itself exits 0 in every case it handles, so a
# non-zero exit means the runtime failed, not the rule.
here="$(cd "${0%/*}" && pwd -P)"
in="$(cat)"
for js in node bun; do
  command -v "$js" >/dev/null 2>&1 || continue
  if out="$(printf '%s' "$in" | "$js" "$here/agent-model.mjs" "$@" 2>/dev/null)"; then
    [ -z "$out" ] || printf '%s\n' "$out"
    exit 0
  fi
done
exit 0
