# shellcheck shell=bash
# agents-token: tool lines, start-up reads and dead text of the agent sources
# Runs from the repo root on bash 3.2. Calls bad "<message>" on failure. Needs no temp folder, node or bun.

# AT1 every agent limits its tools: an allowlist (tools:) or a denylist (disallowedTools:) in the frontmatter
for f in agents-src/*.md; do
  awk 'NR==1 && /^---$/ {f=1; next} f && /^---$/ {exit} f' "$f" | grep -qE '^(tools|disallowedTools): [A-Za-z]' \
    || bad "$f: frontmatter has neither tools: nor disallowedTools: (the agent would inherit every tool of the session)"
done
for n in backend database; do
  grep -qx 'tools: Read, Grep, Glob, Bash, Write, Edit' "agents-src/$n.md" || bad "agents-src/$n.md: tools: line is not the six-tool allowlist"
done
for n in frontend mobile; do
  grep -qx 'disallowedTools: Agent, Skill, Artifact, NotebookEdit' "agents-src/$n.md" || bad "agents-src/$n.md: disallowedTools: line missing or changed (it must keep the browser and simulator tools)"
  grep -q '^tools:' "agents-src/$n.md" && bad "agents-src/$n.md: a tools: allowlist removes the host's browser and simulator tools"
done

# AT2 a coding agent reads AGENTS.md only when the prompt lacks the role's verify: and conventions: lines
for n in backend database frontend mobile; do
  grep -F '**Identify the project.**' "agents-src/$n.md" | grep -qF "the prompt carries the role's \`verify:\` and \`conventions:\` lines" \
    || bad "agents-src/$n.md: rule 1 still reads AGENTS.md when the prompt carries verify: and conventions:"
done

# AT3 rule 3 resolves only a core skill the task does not list, and keeps the rest of the rule
for n in backend database frontend mobile contract; do
  r="$(grep -F '**Resolve skills, then read them by path.**' "agents-src/$n.md")"
  [ -n "$r" ] || { bad "agents-src/$n.md: rule 3 (Resolve skills) not found"; continue; }
  case "$r" in *'that is not listed, run `bash {{PLUGIN_ROOT}}/tools/resolve-skill.sh <name> <repo folder>`'*) ;; *) bad "agents-src/$n.md: rule 3 does not limit resolve-skill.sh to a core skill that is not listed";; esac
  case "$r" in *'Resolve each'*) bad "agents-src/$n.md: rule 3 still resolves every core skill";; esac
  case "$r" in *'were resolved by the plan; read them as given'*) ;; *) bad "agents-src/$n.md: rule 3 lost 'read them as given'";; esac
  case "$r" in *'nearest copy wins'*'read whole'*'does not exist, stop and report it'*) ;; *) bad "agents-src/$n.md: rule 3 lost nearest copy wins, read whole or stop on a missing path";; esac
  case "$r" in *'figma-component-audit'*) ;; *) bad "agents-src/$n.md: rule 3 lost the never-read list";; esac
done

# AT4 an agent that writes markdown only does not run verify:
grep -F '**Verify.**' agents-src/contract.md | grep -qF 'do not run `verify:` or `ReadLints`, and report `Verification: none: no code written`' \
  || bad "agents-src/contract.md: rule 6 must say a markdown-only agent runs no verify: (same wording as designer.md)"
for n in backend database frontend; do
  grep -F '**Verify.**' "agents-src/$n.md" | grep -qF 'Run `ReadLints` on the files you edited if that tool is available.' \
    || bad "agents-src/$n.md: rule 6 lost the ReadLints sentence"
done

# AT5 backend: the Accepted: no explanation is stated once, and the template keeps its three bare lines
[ "$(grep -c '^  Accepted: no$' agents-src/backend.md)" = 3 ] || bad "agents-src/backend.md: the template needs three bare 'Accepted: no' lines"
[ "$(grep -cF 'leave it out under `none`' agents-src/backend.md)" = 1 ] || bad "agents-src/backend.md: the Accepted: no explanation must be stated exactly once"

# AT6 frontend: no repeated start-up reads
grep -qF 'Unless `00-brief.md` has the Resolved stack of your role, read that package' agents-src/frontend.md \
  || bad "agents-src/frontend.md: step 1 reads package.json even when 00-brief.md has the Resolved stack"
grep -qF '(read both only when there is no `01-design.md`, or one of those lines is empty or unclear for the screen)' agents-src/frontend.md \
  || bad "agents-src/frontend.md: step 5b reads accessibility.md and responsive.md on every screen task"
grep -F 'At most 2 rounds' agents-src/frontend.md >/dev/null && { grep -qF 'Rounds: <n of 2>' agents-src/frontend.md || bad "agents-src/frontend.md: the template's round count differs from 'At most 2 rounds'"; }

# AT7 mobile: build step, page checks and locale rule
m=agents-src/mobile.md
grep -q '^3a\. Build the `Motion:`, `Accessibility:` and `Responsive:` lines of `01-design.md`' "$m" || bad "$m: step 3a (Motion, Accessibility, Responsive) missing"
for w in 'react-native-reanimated' 'reduced-motion branch' '`accessibilityLabel` and `accessibilityRole`' 'at least 44 pt' 'system font scale' 'layout by content width'; do
  grep '^3a\. ' "$m" | grep -qF "$w" || bad "$m: step 3a lost '$w'"
done
grep '^Standards check items' "$m" | grep -qF 'step 3a is built as written or each gap is under Open questions' || bad "$m: Standards check has no item for step 3a"
grep '^6\. Visual check' "$m" | grep -qF 'On the Expo web build at 375 px, with a browser tool or an installed Playwright, run the script checks of `ui-audit` (names, labels, targets under 44, overflow, text under body size) and report each' \
  || bad "$m: step 6 does not run the ui-audit script checks on the web build"
grep -qx -- '- iOS: <screenshot path | not checked>' "$m" || bad "$m: template line 'iOS: <screenshot path | not checked>' missing"
grep -qx -- '- Android: not checked (no tool)' "$m" || bad "$m: template line 'Android: not checked (no tool)' missing"
grep '^3\. Implement' "$m" | grep -qF 'Locales other than `lo` and `en` hold the `en` text until translated: list those keys under `Open questions` as `needs translation: <locales>`, and never write a translation you cannot check.' \
  || bad "$m: step 3 lost the rule for locales other than lo and en"
grep '^Standards check items' "$m" | grep -qF 'every key in every locale file' || bad "$m: Standards check lost 'every key in every locale file'"

# AT8 no history or anecdote, and no host variable, in the agent sources
grep -nE 'dry[- ]run (showed|claimed|left|made)|the dental run' agents-src/*.md >/dev/null && bad "agents-src: a history or anecdote sentence (state the rule and its reason instead)"
grep -n 'CLAUDE_PLUGIN_ROOT' agents-src/*.md >/dev/null && bad "agents-src: write {{PLUGIN_ROOT}}, not a host variable"
:
