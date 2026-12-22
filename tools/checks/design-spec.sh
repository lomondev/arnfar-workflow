# shellcheck shell=bash
# design-spec: the 01-design.md template, its reviewers' line names, size classes and the token rule agree
# (runs from the repo root; needs only grep, sed, awk and wc)
ds="$(mktemp -d)"; dt=agents-src/designer.md; du=skills/ui-design
# the template is the ```markdown block of the designer source
awk '/^```markdown$/{on=1;next} on&&/^```$/{exit} on' "$dt" > "$ds/tpl"
[ -s "$ds/tpl" ] || bad "designer.md: no \`\`\`markdown template block found"
# a every per-screen line name that reviewers match on is in the template, in this order
want="Differs by platform
Reuses
Elements
States
Reference
Visual
Icons
Motion
Images
Effects
Accessibility
Responsive"
got="$(sed -n 's/^- \([A-Z][A-Za-z ]*\): .*/\1/p' "$ds/tpl" | grep -v '^<list')"
[ "$got" = "$want" ] || bad "designer.md template: the per-screen line names changed (handoff.md, ux.md and ui-design section 8 match on them), got: $(printf '%s' "$got" | tr '\n' ',')"
# a2 the names are copied as given: a run wrote "- Elements, top to bottom:" and another "- Offline (R3, desktop):", and a
#    reviewer or grader that matches on "Elements:" then finds no such line. Step 4 says so and shows the first form
#    as written and the second without its rule id ("- Offline (desktop):"), and no line name of the template itself
#    has a comma or a bracket before its colon
# shellcheck disable=SC2016
grep '^4\. Write `docs/handoffs/<feature>/01-design.md` from the template below' "$dt" | grep -F 'Copy each line name of a screen block as given' | grep -F 'with nothing between the name and the colon' | grep -F 'never `- Elements, top to bottom:` or `- Offline (desktop):`' | grep -qF 'a note goes after the colon' || bad "designer.md step 4 does not say that each line name of a screen block is copied as given, with nothing between the name and the colon"
sed -n '/^### /,/^## i18n keys/p' "$ds/tpl" | grep '^- ' | grep -v '^- [A-Z][A-Za-z ]*: ' | grep -q . && bad "designer.md template: a per-screen line does not start with '- <Name>: ' (a comma, a bracket or a missing space before the colon)"
grep -q '^- Role:' "$ds/tpl" && bad "designer.md template: '- Role:' is back; a screen has one block with 'Differs by platform:'"
# b the header and the Screens table carry the platforms
grep -q '^Platforms: .*; primary: .*; tokens: ' "$ds/tpl" || bad "designer.md template: no 'Platforms: ...; primary: ...; tokens: ...' header line"
[ "$(grep -n '^Direction: ' "$ds/tpl" | cut -d: -f1)" -lt "$(grep -n '^Platforms: ' "$ds/tpl" | cut -d: -f1)" ] 2>/dev/null || bad "designer.md template: Platforms: must follow Direction:"
grep -q '^| Screen | Platforms | Route | Purpose |$' "$ds/tpl" || bad "designer.md template: the Screens table has no Platforms column"
grep -q 'Locales other than `lo` and `en`' "$ds/tpl" || bad "designer.md template: the line about locales other than lo and en is missing under the i18n table"
# c the prompt is paid on every designer launch: size guard, one never-read list, both platform references named
#   (tools/checks/headroom.sh reads the limit below and prints a WARN line above 95 percent of it)
[ "$(wc -c < "$dt" | tr -d ' ')" -le 21000 ] || bad "designer.md is over 21000 bytes ($(wc -c < "$dt" | tr -d ' ')): move text to agent-refs/ instead"
[ "$(grep -o 'figma-component-audit' "$dt" | wc -l | tr -d ' ')" = 1 ] || bad "designer.md: the never-read skill list must appear once"
for r in designer-mobile designer-desktop; do
  grep -q "cat {{PLUGIN_ROOT}}/agent-refs/$r.md" "$dt" || bad "designer.md does not tell the designer to cat agent-refs/$r.md"
done
grep -q 'record URL and node id only' "$dt" && bad "designer.md step 3 still says to record a Figma link only; it reads the files the orchestrator saved"
# d every line name ui-design section 8 asks for exists in the template (or in a platform reference for the desktop and offline lines)
for n in $(sed -n '/^## 8\. /,/^## 9\. /p' "$du/SKILL.md" | grep -o '`[A-Z][A-Za-z ]*:`' | tr -d '`' | tr ' ' '_' | sort -u); do
  l="$(printf '%s' "$n" | tr '_' ' ')"
  case "$l" in
    Offline:) grep -q -- "- $l <" agent-refs/designer-mobile.md || bad "ui-design section 8 asks for '$l' but designer-mobile.md does not define it" ;;
    Keys:|Window:|Menus:) [ ! -f agent-refs/designer-desktop.md ] || grep -q -- "$l" agent-refs/designer-desktop.md || bad "ui-design section 8 asks for '$l' but designer-desktop.md does not define it" ;;
    *) grep -q -- "^- $l\|^$l" "$ds/tpl" || bad "ui-design section 8 asks for a '$l' line the designer template does not have" ;;
  esac
done
# e responsive.md names widths by size class and its spec line follows
for c in compact medium expanded large; do
  grep -q "^| $c | " "$du/references/responsive.md" || bad "responsive.md section 2 has no row for the size class $c"
done
grep -q '^## 3\. Input' "$du/references/responsive.md" || bad "responsive.md section 3 must be about input (touch and pointer)"
grep -q 'Responsive: <primary device, layout at compact / medium / expanded' "$du/references/responsive.md" || bad "responsive.md section 7: the Responsive line is not written per size class"
grep -q '320 / tablet / desktop' "$du/references/responsive.md" && bad "responsive.md still names layouts by device (320 / tablet / desktop)"
grep -q 'section 7, by size class (compact, medium, expanded)' "$ds/tpl" || bad "designer.md template: Responsive: does not ask for the size classes of responsive.md section 7"
grep -q 'Desktop window' "$du/references/responsive.md" && grep -q 'desktop\.md' "$du/references/responsive.md" || bad "responsive.md: no desktop-window cell or no pointer to desktop.md"
# f one token source: the rule in section 7, the reference file, the drift line; no example names that no stack has
[ -f "$du/references/tokens.md" ] || bad "skills/ui-design/references/tokens.md is missing"
grep -q 'references/tokens\.md' "$du/SKILL.md" || bad "ui-design SKILL.md does not point to references/tokens.md"
grep -q 'Token drift:' "$du/SKILL.md" && grep -q 'Token drift:' "$du/references/tokens.md" || bad "the 'Token drift:' line is not named in ui-design SKILL.md and tokens.md"
grep -q 'tokens: per role (drift unchecked)' "$du/SKILL.md" && grep -q 'per role (drift unchecked)' "$ds/tpl" || bad "the Platforms value 'tokens: per role (drift unchecked)' differs between ui-design and the designer template"
grep -q 'space-4\|theme\.spacing(' "$du/SKILL.md" && bad "ui-design SKILL.md names a token (space-4, theme.spacing) that exists in neither stack"
# g every file of ui-design/references is named in SKILL.md, and no sentence sends a builder to a stack file that does not exist
for f in "$du"/references/*.md; do b="${f##*/}"
  grep -q "\`$b\`\|references/$b" "$du/SKILL.md" && continue
  bad "ui-design SKILL.md does not name references/$b"
done
# g2 the table of section 9 is the whole rule for when a reference file is read: each file has its own row there (a file
#    named only by another reference file, as desktop-extras.md once was, is read or skipped with no rule), and the row
#    of desktop-extras.md gives the cases desktop.md sends a reader there for
sed -n '/^## 9\. /,$p' "$du/SKILL.md" > "$ds/s9"
for f in "$du"/references/*.md; do b="${f##*/}"
  grep -q "^| \`$b\` | " "$ds/s9" || bad "ui-design section 9: the reference table has no row for \`$b\`"
done
# shellcheck disable=SC2016
grep -qxF '| `desktop-extras.md` | `desktop.md` sends you there: a second window, a tray, a notification, drag and drop or a shortcut that works outside the app, or a row that starts a top-level menu the app does not have yet | none of those |' "$ds/s9" || bad "ui-design section 9: the row of desktop-extras.md does not give the cases of desktop.md section 2 (second window, tray, notification, drag and drop, a shortcut outside the app, a new top-level menu)"
grep -qF '`desktop-extras.md` (beside this file): read it before a screen uses' "$du/references/desktop.md" || bad "desktop.md section 2 no longer sends a reader to desktop-extras.md"
grep -n "of the stack's UI skill\|theme skill of the stack\|belongs to the theme skill" "$du/SKILL.md" "$du"/references/*.md >/dev/null && bad "ui-design still sends a builder to references of a stack skill that do not exist"
grep -q 'desktop role uses the web column' "$du/SKILL.md" || bad "ui-design section 6 does not say which icon column a desktop role uses"
# h designer references: mobile adds entries instead of replacing; resolved stack has the desktop line
grep -q 'replace the web wording' agent-refs/designer-mobile.md && bad "designer-mobile.md still replaces the web wording; it adds the mobile entries of each screen block"
grep -q -- '- Offline: <' agent-refs/designer-mobile.md || bad "designer-mobile.md does not define the Offline: line"
grep -q '^ *desktop: <bundled | remote' agent-refs/designer-resolved-stack.md || bad "designer-resolved-stack.md has no 'desktop: <bundled | remote ...' line (the form desktop-app section 3 and plan-desktop write)"
# h2 text that only some designer runs need lives in agent-refs/: designer.md sends to every file there with a cat
#    line and a condition, the file holds the text, and the text is not in both places
for f in agent-refs/designer-*.md; do r="${f##*/}"
  grep -q "cat {{PLUGIN_ROOT}}/agent-refs/$r" "$dt" || bad "designer.md does not tell the designer to cat agent-refs/$r"
done
ds_has() { ds_f="$1"; shift; [ -f "$ds_f" ] || { bad "no $ds_f"; return 0; }
  for ds_w in "$@"; do grep -qF -- "$ds_w" "$ds_f" || bad "$ds_f lacks: $ds_w"; done; }
ds_has agent-refs/designer-reference.md 'names a prototype, a Figma file or an image' 'the files the orchestrator saved' 'record URL and node id in `Reference:`' 'A reference may cover only some screens' 'mark it `not in reference`' 'use `ui-design` only for the gaps' 'A text glyph in a reference' '`none (code wins)`' 'never change the reference silently' '`in it: <UI states and data statuses shown>`'
for n in 3 3a 3b 3c 3d; do grep -q "^$n\. " agent-refs/designer-reference.md 2>/dev/null || bad "designer-reference.md has no entry $n (it adds to step $n of designer.md)"; done
ds_has agent-refs/designer-motion.md '`references/motion.md` section 1a' 'Never raise a level yourself' 'check `package.json` for a motion library' 'never write it into the brief'
ds_has agent-refs/designer-brand.md 'Apply the creative-direction rules of `frontend-design` only for marketing pages' 'list two or three directions as options under `Open questions`' 'List this file under Skills read'
ds_has agent-refs/designer-built-feature.md 'write the spec from that code' 'grouped by prefix with the locale file named'
# h3 desktop.md keeps what every desktop spec needs; the defaults only some screens need are in desktop-extras.md,
#    named in desktop.md with the condition, and not in both files. The designer writes each command id out.
ds_has "$du/references/desktop-extras.md" 'Read only when `desktop.md` sends you here' '**Second window:** only for a document or record' '**Tray:** only when the feature has background work' '**Notifications:** permission asked before the first one' '**Drag and drop:** always with a menu item or button that does the same' '**Menu order.** macOS: App, File, Edit, Format, View' 'Settings and Exit under File' 'A shortcut that works outside the app'
ds_has "$du/references/desktop.md" 'a second window, a tray, a notification, drag and drop or a shortcut that works outside the app' 'or a row starts a top-level menu the app does not have yet' '**Window chrome:**' '**Single instance:**' 'as a decision for the user'
# a second window, a tray and a shortcut outside the app are each a deviation that needs the user's decision, also
# when they keep their own line (the review row of desktop-app fails one "with no decision"); "beyond the lines above" lost that
ds_has "$du/references/desktop-extras.md" 'A second window, a tray and a shortcut that works outside the app are each a deviation, also when they keep their line below.' 'Write a deviation as that section says.' '**A shortcut that works outside the app:** none by default.'
grep -qF 'beyond the lines above' "$du/references/desktop-extras.md" && bad "desktop-extras.md: a second window or a tray is a deviation only 'beyond the lines above' (each one is, and goes to Open questions)"
for ds_w in '**Tray:**' '**Notifications:**' '**Drag and drop:**' '**Second window:**' '**Menu order.**'; do
  grep -qF -- "$ds_w" "$du/references/desktop.md" && bad "desktop.md holds text again that lives in desktop-extras.md ($ds_w): keep it in one place"
done
ds_has agent-refs/designer-desktop.md '`Keys:` and `Menus:` name row ids only, never an action without a row.' 'Each id is written out; never `all` or a count.' 'Do not restate the fixed defaults of `desktop.md` section 2' 'its first lines say where a deviation goes'
ds_has "$dt" 'names a prototype, a Figma file or an image, run `cat {{PLUGIN_ROOT}}/agent-refs/designer-reference.md` first' 'whose motion goes beyond its component'"'"'s built-in motion, run `cat {{PLUGIN_ROOT}}/agent-refs/designer-motion.md` first' 'otherwise write `Motion: none`' 'In case (a) or (b) also run `cat {{PLUGIN_ROOT}}/agent-refs/designer-brand.md`' 'Without a reference, design all of it.' 'A screen with no reference writes `Reference: none`'
for ds_w in 'A text glyph in a reference' 'never change the reference silently' 'Never raise a level yourself' 'two or three directions' 'grouped by prefix'; do
  grep -qF -- "$ds_w" "$dt" && bad "designer.md holds text again that lives in agent-refs/ ($ds_w): keep it in one place"
done
unset ds_f ds_w
# i plan-design: the orchestrator reads Figma and saves files; the pipeline pointer is word for word
pd=skills/plan-design/SKILL.md
grep -q 'docs/handoffs/<feature>/reference/' "$pd" || bad "plan-design: the Figma step does not save under docs/handoffs/<feature>/reference/"
grep -q 'the designer reads it with the Figma tools' "$pd" && bad "plan-design still tells the designer to use Figma tools it does not have"
grep -qF 'With `pipeline:` other than `each` in `AGENTS.md`, read `<plugin-root>/skills/agent-workflow/references/pipeline.md` before this step: it says which of the stops and questions merge.' "$pd" || bad "plan-design: the pipeline pointer sentence is missing or reworded"
rm -rf "$ds"
