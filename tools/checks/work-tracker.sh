# shellcheck shell=bash
# work-tracker mod: static checks (bash 3.2, from the repo root; needs bad()). No temp folder, no node or bun.
wt="${WT_DIR:-mods/work-tracker}"
# a the manifest parses and carries homepage, repository and keywords like the root manifest
python3 -c "import json,sys;m=json.load(open('$wt/.claude-plugin/plugin.json'));sys.exit(0 if all(k in m for k in ('homepage','repository','keywords')) and isinstance(m['keywords'],list) and m['keywords'] else 1)" 2>/dev/null \
  || bad "$wt/.claude-plugin/plugin.json: bad JSON, or no homepage, repository or keywords"
# b each gating hook that only watches ends its registration with .catch (fails open by its own handler)
for ev in prompt.submit tool.call; do
  awk -v ev="$ev" '
    index($0, "  on(\047" ev "\047,") == 1 { inside = 1; next }
    inside && /^  }\)/ { found = 1; ok = ($0 ~ /^  }\)\.catch\(/); inside = 0 }
    END { exit (found && ok) ? 0 : 1 }' "$wt/hooks/register.tsx" || bad "$wt/hooks/register.tsx: the $ev hook has no .catch"
  grep -q "tracker $ev" "$wt/hooks/failsafe.test.tsx" || bad "$wt/hooks/failsafe.test.tsx: no test that the $ev hook fails open and notes it"
done
# c every state key the contract declares has an atom in the module (a key nothing reads or writes is dead)
#   (the keys are the lines of the block at the indent of its first key, whatever that indent is, and a block that
#   gives no key at all is a failure: with a pattern fixed to six spaces a re-indented block gave nothing to test, and
#   the case passed with an atom missing)
wt_keys="$(awk -v q="'" '
  index($0, q "work-tracker" q ": {") { on = 1; next }
  on && /^ *}/ { n = match($0, /[^ ]/); if (!ind || n < ind) exit; next }
  on && /^ *[A-Za-z][A-Za-z0-9]*[?]?:/ { n = match($0, /[^ ]/); if (!ind) ind = n; if (n == ind) { k = substr($0, n); sub(/[?]?:.*/, "", k); print k } }' "$wt/types/index.d.ts")"
[ -n "$wt_keys" ] || bad "$wt/types/index.d.ts: no state key read from the 'work-tracker' block, so no atom was checked"
for k in $wt_keys; do
  grep -q "key: '$k'" "$wt/hooks/register.tsx" || bad "$wt/types/index.d.ts declares state '$k' with no atom in hooks/register.tsx"
done
