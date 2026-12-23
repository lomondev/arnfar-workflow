# shellcheck shell=bash
# hygiene: licence files, frontmatter keys, $N in skill text, manifests, repo documents, CI glob, github-flow ci.yml
# Runs from the repo root on bash 3.2. Calls bad "<message>" on failure.

# H1 a license: line that names a file needs that file in the skill folder
for f in skills/*/SKILL.md; do
  lic="$(awk 'NR==1 && /^---$/ {f=1; next} f && /^---$/ {exit} f && /^license:/ {sub(/^license:[ \t]*/, ""); print; exit}' "$f")"
  [ -n "$lic" ] || continue
  for name in $(printf '%s\n' "$lic" | grep -oE '[A-Za-z0-9_-]+\.(txt|md)' || true); do
    [ -f "${f%/SKILL.md}/$name" ] || bad "$f: license names $name, which is not in the skill folder"
  done
done

# H2 frontmatter keys: the Agent Skills specification plus the Claude Code fields this repo uses
for f in skills/*/SKILL.md; do
  for k in $(awk 'NR==1 && /^---$/ {f=1; next} f && /^---$/ {exit} f && /^[A-Za-z_-]+:/ {sub(/:.*/, ""); print}' "$f"); do
    case "$k" in
      name|description|license|compatibility|metadata|allowed-tools) ;;
      argument-hint|disable-model-invocation|user-invocable|when_to_use|paths) ;;
      *) bad "$f: frontmatter key '$k' is not in the Agent Skills specification (put it under metadata:)" ;;
    esac
  done
done

# H3 no $1, $2 ... in a SKILL.md: Claude Code replaces $N when the skill is invoked with arguments
if grep -n '\$[0-9]' skills/*/SKILL.md >/dev/null 2>&1; then
  bad "\$N in a SKILL.md (Claude Code replaces it by an argument): $(grep -n '\$[0-9]' skills/*/SKILL.md | cut -d: -f1,2 | tr '\n' ' ')"
fi

# H4 the Codex and Cursor manifests carry the metadata of the Claude Code manifest; the Codex marketplace source is local
python3 - <<'PY' || bad "manifest metadata differs between hosts (see the lines above)"
import json, sys
rc = 0
a = json.load(open('.claude-plugin/plugin.json'))
for p in ('.codex-plugin/plugin.json', '.cursor-plugin/plugin.json'):
    b = json.load(open(p))
    for k in ('author', 'homepage', 'repository', 'license', 'keywords'):
        if a.get(k) != b.get(k):
            print(f'      {p}: {k} is not the value of .claude-plugin/plugin.json'); rc = 1
# each manifest description names every plan skill by its short name (plan-design is part of contract there) and
# every review mode it lists: 0.16.0 added the desktop role and the security review, and three descriptions missed them
import glob, os, re
for p in ('.claude-plugin/plugin.json', '.codex-plugin/plugin.json', '.cursor-plugin/plugin.json'):
    d = json.load(open(p)).get('description', '')
    want = [os.path.basename(f)[5:] for f in sorted(glob.glob('skills/plan-*')) if not f.endswith('plan-design')]
    want += [m for m in ('code', 'security', 'ux') if os.path.exists(f'skills/review-standards/modes/{m}.md')]
    for n in want:
        if not re.search(r'\b' + re.escape(n) + r'\b', d):
            print(f'      {p}: the description does not name {n}'); rc = 1
for pl in json.load(open('.agents/plugins/marketplace.json')).get('plugins', []):
    s = pl.get('source')
    if not (isinstance(s, dict) and s.get('source') == 'local' and str(s.get('path', '')).startswith('./')):
        print(f'      .agents/plugins/marketplace.json: source of {pl.get("name")} is not {{"source": "local", "path": "./..."}}'); rc = 1
sys.exit(rc)
PY

# H5 repo documents: the changelog has a section for the version of the manifests; the security policy names
#    every script a hook file starts; the hooks start nothing that reaches a network host
hyg_ver="$(sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' .claude-plugin/plugin.json | head -1)"
for f in CHANGELOG.md SECURITY.md CONTRIBUTING.md; do [ -f "$f" ] || bad "$f is missing"; done
if [ -f CHANGELOG.md ]; then
  grep -qE "^## $(printf '%s' "$hyg_ver" | sed 's/\./\\./g')( |\$)" CHANGELOG.md || bad "CHANGELOG.md has no section '## $hyg_ver'"
fi
if [ -f SECURITY.md ]; then
  for s in $(grep -oh 'hooks/[A-Za-z0-9_-]*\.sh' hooks/*.json | sort -u); do
    grep -q "$s" SECURITY.md || bad "SECURITY.md does not describe $s, which a hook file runs"
  done
  for f in hooks/*.json; do grep -q "$f" SECURITY.md || bad "SECURITY.md does not name $f"; done
  # the two tools that write outside a scratch folder when a skill calls them (a worktree and a commit; lessons.md)
  for f in tools/task-worktree.sh tools/lessons.sh; do grep -q "\`$f\`" SECURITY.md || bad "SECURITY.md does not say what $f writes"; done
  # the work board (0.17.0): its two tools write below the git folder of the repo and beside the repo, its two
  # hooks put a notice and the notes of other sessions into a session. The policy names all four, the folder they
  # write, the one way a target branch moves, and what a note can never do.
  for hyg_f in tools/work-board.sh tools/work-tree.sh hooks/work-board-start.sh hooks/work-board-stop.sh; do
    grep -q "\`$hyg_f\`" SECURITY.md || bad "SECURITY.md does not say what $hyg_f reads and writes (work board)"
  done
  while IFS= read -r hyg_s; do
    [ -n "$hyg_s" ] || continue
    grep -qF -- "$hyg_s" SECURITY.md || bad "SECURITY.md (work board) no longer says: $hyg_s"
  done <<'HYG'
`arnfar-work/` in the git folder of the repository
`<repo>-worktrees/work-<id>`
by fast-forward only
It never pushes, never forces, never deletes unmerged work
can never approve a commit, a push, a merge into a refused branch or a permission prompt
anyone who can write into the git folder of the repository
so every file there that git does not ignore is committed
files that git ignores included
only moves note files it has handed over
Every line of note text goes out with `> ` before it
The tool does not read `AGENTS.md`
`WORK_BOARD_HOOKS=off` turns the two hooks off
hands over nothing on a stop whose hook input says `stop_hook_active: true`
a commit or a change that arrives after the merge stays
HYG
  # the numbers of the policy are the numbers of the scripts: the character limit of each work board hook and its
  # time limit in hooks/hooks.json
  for hyg_f in start stop; do
    hyg_s="$(sed -n 's/^limit=\([0-9][0-9]*\)$/\1/p' "hooks/work-board-$hyg_f.sh" 2>/dev/null | head -1)"
    case "$hyg_s" in ''|?|??|???) bad "hygiene check: cannot read limit= from hooks/work-board-$hyg_f.sh"; continue ;; esac
    hyg_w="${hyg_s%???},${hyg_s#"${hyg_s%???}"}"
    grep -qF -- "at most $hyg_w characters" SECURITY.md || bad "SECURITY.md does not give the limit of hooks/work-board-$hyg_f.sh as it is in the script (at most $hyg_w characters)"
    hyg_s="$(awk -v h="work-board-$hyg_f.sh" 'index($0, h) { f = 1; next } f && /"timeout"/ { gsub(/[^0-9]/, ""); print; exit }' hooks/hooks.json 2>/dev/null)"
    [ -n "$hyg_s" ] || { bad "hygiene check: cannot read the timeout of work-board-$hyg_f.sh from hooks/hooks.json"; continue; }
    grep -qF -- "| \`hooks/work-board-$hyg_f.sh\` | $hyg_s seconds |" SECURITY.md || bad "SECURITY.md, the table of hooks, does not give work-board-$hyg_f.sh its time limit of hooks/hooks.json ($hyg_s seconds)"
  done
  # the other limit of each hook must not be given to the wrong one
  grep -qF 'it prints a block of at most 1,500 characters' SECURITY.md || bad "SECURITY.md no longer says that the start hook prints a block of at most 1,500 characters"
  grep -qF 'the notes as text (at most 6,000 characters)' SECURITY.md || bad "SECURITY.md no longer says that the stop hook gives the notes as text (at most 6,000 characters)"
  # every target that tools/work-tree.sh integrate refuses is named in the policy, in the item of that tool
  # (the item of task-worktree.sh names some of the same branches, so the whole file is not the place to look)
  if [ -f tools/work-tree.sh ]; then
    hyg_s="$(sed -n 's/^ *\(main|[a-z|/*]*\))$/\1/p' tools/work-tree.sh | head -1)"
    [ -n "$hyg_s" ] || bad "hygiene check: cannot read the refused targets of tools/work-tree.sh (wanted one case line that starts with main|)"
    hyg_w="$(grep -F -- '- `tools/work-tree.sh` ' SECURITY.md)"
    while IFS= read -r hyg_f; do
      [ -n "$hyg_f" ] || continue
      printf '%s\n' "$hyg_w" | grep -qF -- "\`$hyg_f\`" || bad "SECURITY.md, the item of tools/work-tree.sh, does not name the target \`$hyg_f\`, which integrate refuses"
    done <<HYG
$(printf '%s\n' "$hyg_s" | tr '|' '\n')
HYG
    # and the other way: a target the item says integrate refuses is in the case line of the tool
    for hyg_f in $(printf '%s\n' "$hyg_w" | grep -o 'refuses the targets [^.]*' | head -1 | grep -o '`[^`]*`' | tr -d '`'); do
      case "|$hyg_s|" in *"|$hyg_f|"*) ;; *) bad "SECURITY.md, the item of tools/work-tree.sh, says integrate refuses \`$hyg_f\`, which the case line of the tool does not name" ;; esac
    done
  fi
  unset hyg_f hyg_s hyg_w
fi
if grep -nE 'curl|wget|fetch\(|https?://|/dev/tcp|node:(http|https|http2|net|tls|dgram|dns|child_process)' hooks/*.sh hooks/*.mjs >/dev/null 2>&1; then
  bad "a hook script names a network or process API; SECURITY.md says the hooks reach no network host: $(grep -nE 'curl|wget|fetch\(|https?://|/dev/tcp|node:(http|https|http2|net|tls|dgram|dns|child_process)' hooks/*.sh hooks/*.mjs | cut -d: -f1,2 | tr '\n' ' ')"
fi
if [ -f CONTRIBUTING.md ]; then
  for w in agents-src tools/build-hosts.sh tools/check-plugin.sh tools/health-check.sh .claude-plugin/plugin.json .codex-plugin/plugin.json .cursor-plugin/plugin.json; do
    grep -q -- "$w" CONTRIBUTING.md || bad "CONTRIBUTING.md does not name $w"
  done
fi

# H6 CI and the health check lint the same scripts, the skill scripts included, and CI runs on macOS too
hyg_glob='tools/*.sh tools/checks/*.sh hooks/*.sh skills/*/scripts/*.sh'
grep -qF "shellcheck -S warning $hyg_glob" .github/workflows/check.yml || bad ".github/workflows/check.yml does not run shellcheck over $hyg_glob"
grep -qF "shellcheck -S warning $hyg_glob" tools/health-check.sh || bad "tools/health-check.sh does not run shellcheck over $hyg_glob"
grep -q 'macos-latest' .github/workflows/check.yml || bad ".github/workflows/check.yml does not run on macos-latest"
grep -q 'ubuntu-latest' .github/workflows/check.yml || bad ".github/workflows/check.yml does not run on ubuntu-latest"
for f in skills/*/scripts/*.sh; do [ -f "$f" ] || continue; bash -n "$f" 2>/dev/null || bad "$f does not parse"; done

# H7 github-flow: the pull-request workflow template, pinned as release.yml pins, named in the init section
hyg_ci=skills/github-flow/assets/ci.yml
if [ -f "$hyg_ci" ]; then
  grep -q '^  pull_request:' "$hyg_ci" || bad "$hyg_ci does not run on pull_request"
  [ "$(awk '/^permissions:/ {getline; gsub(/^ +| +$/, ""); print; exit}' "$hyg_ci")" = "contents: read" ] || bad "$hyg_ci: permissions is not contents: read"
  for p in '<role>' '<path>' '<install>' '<verify>'; do grep -qF "$p" "$hyg_ci" || bad "$hyg_ci has no $p placeholder"; done
  for u in $(sed -n 's/^ *- uses: *//p' "$hyg_ci" | sort -u); do
    grep -qF "uses: $u" skills/github-flow/assets/release.yml || bad "$hyg_ci uses $u, which release.yml does not pin the same way"
  done
  grep -qF 'assets/ci.yml' skills/github-flow/SKILL.md || bad "skills/github-flow/SKILL.md does not name assets/ci.yml"
else
  bad "$hyg_ci is missing"
fi
grep -qF 'eval "$@"' skills/github-flow/scripts/init-repo.sh && bad 'skills/github-flow/scripts/init-repo.sh: eval "$@" (shellcheck SC2294), write eval "$*"'
# init-repo.sh in a repo with no remote, from a folder with a space in its name: the files are copied and the first tag is set
if command -v git >/dev/null 2>&1; then
  hyg_tmp="$(mktemp -d)"; hyg_repo="$hyg_tmp/a repo"; hyg_root="$PWD"
  mkdir -p "$hyg_repo"
  (
    cd "$hyg_repo" || exit 1
    git init -q . >/dev/null 2>&1 || exit 1
    git config user.name check && git config user.email check@example.invalid && git config commit.gpgsign false && git config tag.gpgsign false || exit 1
    git commit -q --allow-empty -m "chore: init" >/dev/null 2>&1 || exit 1
    bash "$hyg_root/skills/github-flow/scripts/init-repo.sh" --dry-run --github --no-ci >/dev/null 2>&1 || exit 2
    [ ! -e scripts ] || exit 3
    bash "$hyg_root/skills/github-flow/scripts/init-repo.sh" --yes --github --no-ci >/dev/null 2>&1 || exit 4
    [ -x scripts/next-version.sh ] && [ -f .github/pull_request_template.md ] || exit 5
    [ "$(git tag)" = "v0.1.0" ] || exit 6
  )
  case $? in
    0) ;;
    1) bad "hygiene check: could not make a git repo in a temp folder" ;;
    2) bad "init-repo.sh --dry-run fails in a repo with no remote" ;;
    3) bad "init-repo.sh --dry-run wrote files" ;;
    4) bad "init-repo.sh --yes --no-ci fails in a repo with no remote" ;;
    5) bad "init-repo.sh did not copy next-version.sh and the PR template" ;;
    *) bad "init-repo.sh did not set the first tag v0.1.0" ;;
  esac
  rm -rf "$hyg_tmp"
fi
