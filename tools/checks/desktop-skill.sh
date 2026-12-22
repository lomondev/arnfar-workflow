# shellcheck shell=bash
# desktop-skill: the desktop-app hub skill, its two references, the desktop design rules and the designer reference.
# Runs from the repo root on bash 3.2; calls bad "<message>" on failure.
dsk_tmp="$(mktemp -d "${TMPDIR:-/tmp}/desktop-skill.XXXXXX")" || bad "desktop-skill: cannot make a temp folder"
dsk_hub=skills/desktop-app/SKILL.md
dsk_ui=skills/ui-design/references/desktop.md
dsk_ref=agent-refs/designer-desktop.md
for f in "$dsk_hub" skills/desktop-app/references/electron.md skills/desktop-app/references/release.md "$dsk_ui" "$dsk_ref"; do
  [ -s "$f" ] || bad "desktop-skill: $f is missing or empty"
done
if [ -s "$dsk_hub" ] && [ -s "$dsk_ui" ] && [ -s "$dsk_ref" ]; then
  # a the hub has exactly the twelve section headings other files point to, in order
  cat > "$dsk_tmp/want" <<'DSK'
## 1. When this applies
## 2. Layout
## 3. Embed mode
## 4. IPC contract
## 5. Security
## 6. Plugins
## 7. Desktop UX defaults
## 8. Per-OS differences
## 9. Verify and test
## 10. Release (owner only)
## 11. Review checklist
## 12. Electron fallback
DSK
  grep '^## ' "$dsk_hub" > "$dsk_tmp/got"
  cmp -s "$dsk_tmp/want" "$dsk_tmp/got" || bad "desktop-skill: $dsk_hub does not have the twelve section headings in order"
  # b size limits (characters), and a frontmatter of name and description only with a description of 300 at most
  python3 - "$dsk_hub" "$dsk_ui" "$dsk_ref" > "$dsk_tmp/size" 2>&1 <<'DSK'
import re,sys
hub,ui,ref=sys.argv[1:4]
for p,lim in ((hub,12600),(ui,4500),(ref,1800)):
    n=len(open(p,encoding='utf-8').read())
    if n>lim: print(f'{p} is {n} characters (max {lim})')
s=open(hub,encoding='utf-8').read(); m=re.match(r'---\n(.*?)\n---\n',s,re.S)
if not m: print(f'{hub} has no frontmatter'); sys.exit()
keys=re.findall(r'^([\w-]+):',m.group(1),re.M)
if keys!=['name','description']: print(f'{hub} frontmatter keys are {keys}, wanted name and description')
d=re.search(r'^description:\s*(?:[>|]-?\s*\n)?(.*)\Z',m.group(1),re.S|re.M)
desc=' '.join(d.group(1).split()) if d else ''
if len(desc)>300: print(f'{hub} description is {len(desc)} characters (max 300)')
if 'Use when' not in desc: print(f'{hub} description has no "Use when"')
if len(s[m.end():].splitlines())>500: print(f'{hub} body is over 500 lines')
DSK
  while IFS= read -r l; do [ -n "$l" ] && bad "desktop-skill: $l"; done < "$dsk_tmp/size"
  # c the hub names each of its references, the security checklists and the design rules
  for p in 'references/electron.md' 'references/release.md' '<plugin-root>/skills/review-standards/references/security-tauri.md' '<plugin-root>/skills/review-standards/references/security-electron.md' '<plugin-root>/skills/ui-design/references/desktop.md'; do
    grep -qF "$p" "$dsk_hub" || bad "desktop-skill: $dsk_hub does not name $p"
  done
  # d the decisions the hub must state: the embed mode line, the unconfirmed cookie behaviour, the role example, the owner-only release
  grep -qF 'desktop: bundled | remote' "$dsk_hub" || bad "desktop-skill: section 3 does not give the Resolved stack line 'desktop: bundled | remote'"
  sed -n '/^## 3\. /,/^## 4\. /p' "$dsk_hub" | grep -q 'unconfirmed' || bad "desktop-skill: section 3 does not say cookie behaviour is unconfirmed"
  sed -n '/^## 1\. /,/^## 2\. /p' "$dsk_hub" | grep -qF 'desktop: { path: <folder>, verify: "<command>", note:' || bad "desktop-skill: section 1 has no AGENTS.md role example"
  sed -n '/^## 1\. /,/^## 2\. /p' "$dsk_hub" | grep -q 'stay with the `frontend` agent' || bad "desktop-skill: section 1 does not say who owns the renderer screens"
  dsk_rel="$(sed -n '/^## 10\. /,/^## 11\. /p' "$dsk_hub")"
  for w in 'unsigned debug builds only' 'tauri signer generate' 'TAURI_SIGNING_PRIVATE_KEY' 'upload'; do
    printf '%s\n' "$dsk_rel" | grep -qF "$w" || bad "desktop-skill: section 10 does not cover '$w'"
  done
  sed -n '/^## 11\. /,/^## 12\. /p' "$dsk_hub" | grep -q '^| Smell | Fix |$' || bad "desktop-skill: section 11 is not a Smell and Fix table"
  # d2 section 11 has a row for each rule of sections 2, 5, 8 and 9 that a diff can break (the hub limit was raised for them)
  # shellcheck disable=SC2016
  for w in '| A command not in `AppManifest::commands` or its window'"'"'s capability | section 5 |' '| A secret in `tauri.conf.json`, the frontend bundle, an event or a deep link; tenant data in an event | sections 4, 5 |' '| An edit under `gen/` or `icons/`; per-OS config outside `tauri.<platform>.conf.json` | sections 2, 8 |' '| A validation rule of a command with no Rust unit test | section 9 |'; do
    sed -n '/^## 11\. /,/^## 12\. /p' "$dsk_hub" | grep -qxF -- "$w" || bad "desktop-skill: section 11 has no row '$w'"
  done
  # d3 the verify line of a desktop role is a cargo command with --manifest-path (section 9): check 2 of the profile
  #   review must know that form, or /project-profile fails a role this skill told the user to write
  sed -n '/^## 9\. /,/^## 10\. /p' "$dsk_hub" | grep -qF -- '--manifest-path src-tauri/Cargo.toml' || bad "desktop-skill: section 9 does not give the cargo commands with --manifest-path src-tauri/Cargo.toml"
  # shellcheck disable=SC2016
  grep '^2\. ' skills/review-standards/modes/profile.md | grep -qF -- 'a `cargo` command with `--manifest-path <file>` matches when that `Cargo.toml` exists' || bad "desktop-skill: check 2 of skills/review-standards/modes/profile.md has no cargo form, so the verify line of a desktop role fails the profile review"
  # the file of --manifest-path is looked for below the role's own folder, not below the workspace root (a desktop
  # role in warehouse/desktop has warehouse/desktop/src-tauri/Cargo.toml and writes src-tauri/Cargo.toml)
  # shellcheck disable=SC2016
  grep '^2\. ' skills/review-standards/modes/profile.md | grep -qF -- 'exists (the path counts from that repo'"'"'s `path:`' || bad "desktop-skill: check 2 of skills/review-standards/modes/profile.md does not say that the --manifest-path file is looked for from the repo's path:, so a role outside the workspace root fails"
  # e the Commands table rule has its seven columns, and the four per-screen lines are named in both design files
  grep -qF '| id | label lo / en | menu path | shortcut mac / win-linux | context menu on | toolbar | enabled when |' "$dsk_ui" || bad "desktop-skill: $dsk_ui does not give the seven columns of the Commands table"
  for l in 'Keys:' 'Window:' 'Menus:' 'Offline:'; do
    grep -qF -- "- $l <" "$dsk_ui" || bad "desktop-skill: $dsk_ui does not give the format of the $l line"
    grep -qF "\`$l\`" "$dsk_ref" || bad "desktop-skill: $dsk_ref does not name the $l line"
  done
  grep -qF '`## Commands`' "$dsk_ref" || bad "desktop-skill: $dsk_ref does not name the Commands table"
  grep -q 'Never write a second block' "$dsk_ref" || bad "desktop-skill: $dsk_ref does not forbid a second block for the desktop role"
  # f the designer reference names files as designer-mobile.md does (by skill name, no plugin-folder token), and no host variable anywhere
  grep -n '<plugin-root>\|{{PLUGIN_ROOT}}' "$dsk_ref" >/dev/null && bad "desktop-skill: $dsk_ref writes a plugin-folder token; designer-mobile.md names skills only"
  grep -rn 'CLAUDE_PLUGIN_ROOT\|CLAUDE_SKILL_DIR' skills/desktop-app "$dsk_ui" "$dsk_ref" >/dev/null && bad "desktop-skill: a host variable in the desktop files"
fi
rm -rf "$dsk_tmp"
