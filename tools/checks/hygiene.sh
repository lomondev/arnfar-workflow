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
