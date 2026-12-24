# shellcheck shell=bash
# project-map (0.20.0): tools/project-map.mjs on sample workspaces, the line it shares with the work-tracker mod,
# and the text of the skill project-map and of context.md that relies on what the tool does.
# 0.20.1 added the pins from `0.20.1` on in part b, the lines marked 0.20.1 in c1, c2, c4 and c8, the note folder
# `repo` in c10, c15 and c16, and the cases c17 to c27: each holds a fix of the review of 0.20.0, or of the check
# of that fix round (docs/maintenance.md, release 0.20.1, names the finding).
# Runs from the repo root on bash 3.2; needs bad(), git and python3. The tool cases need node or bun.
pm="$(mktemp -d)"
pm_tool="$PWD/tools/project-map.mjs"
pm_has() { grep -qF -- "$2" "$1" || bad "$1 must say: $2"; }

# a the freshness line is one text in three files: the tool hashes a repo with it, the mod runs it again and
#   compares, and the mod's test holds it. Two lines that differ read every fresh map as stale.
pm_fp="$(grep -m1 -o "'r=\$(cd .* git hash-object --stdin'" tools/project-map.mjs)"
[ -n "$pm_fp" ] || bad "tools/project-map.mjs: the freshness line (FINGERPRINT_SH) was not found, so nothing was compared"
for f in mods/work-tracker/hooks/register.tsx mods/work-tracker/hooks/map.test.tsx; do
  [ -n "$pm_fp" ] && { grep -qF -- "$pm_fp" "$f" || bad "$f: the freshness line differs from FINGERPRINT_SH in tools/project-map.mjs"; }
done
# 0.20.1: `git diff` rewrote .git/index for a file that was touched and not changed; `git diff-files -p` does not (c17)
case "$pm_fp" in *'; git diff-files -p --no-ext-diff --no-textconv -- . '*) ;; *) bad "tools/project-map.mjs: the freshness line must read the uncommitted diff with 'git diff-files -p --no-ext-diff --no-textconv' (git diff rewrites .git/index)" ;; esac
# 0.20.1: for a submodule `git diff-files -p` starts `git status` inside it, which wrote the submodule's index again
# after a touch; with GIT_OPTIONAL_LOCKS=0 it does not (c17)
case "$pm_fp" in *' GIT_OPTIONAL_LOCKS=0; git rev-parse '*) ;; *) bad "tools/project-map.mjs: the freshness line must export GIT_OPTIONAL_LOCKS=0 (without it git writes the index of a submodule again when a file there was touched)" ;; esac
grep -q "^const MAP_DIR = 'docs/map'$" mods/work-tracker/hooks/register.tsx || bad "mods/work-tracker/hooks/register.tsx: MAP_DIR must be docs/map, the default out folder of tools/project-map.mjs"
grep -q "o.out ?? 'docs/map'" tools/project-map.mjs || bad "tools/project-map.mjs: the default out folder must be docs/map (the mod and the skill name it)"
grep -q '^const VERSION = 1$' tools/project-map.mjs && grep -q '^const MAP_VERSION = 1$' mods/work-tracker/hooks/register.tsx \
  || bad "the map version differs: VERSION in tools/project-map.mjs and MAP_VERSION in mods/work-tracker/hooks/register.tsx must both be 1"

# b what the skill and the reference say is what the tool does
pm_skill=skills/project-map/SKILL.md
pm_has "$pm_skill" 'exit 0 fresh, 3 stale, 4 no map'
pm_has tools/project-map.mjs 'check: exit 0 fresh, 3 stale, 4 no map'
pm_has "$pm_skill" 'generated-by: project-map'
pm_has "$pm_skill" 'exit 1'
pm_has tools/project-map.mjs 'build: exit 0; exit 1 when it refuses to write'
pm_has SECURITY.md 'safe.bareRepository'
pm_has tools/project-map.mjs "GIT_CONFIG_KEY_0: 'safe.bareRepository'"
pm_has tools/project-map.mjs "const MARK = 'generated-by: project-map'"
pm_has "$pm_skill" 'more than 40 files'
pm_has tools/project-map.mjs 'maxFiles: 40'
pm_has "$pm_skill" 'more than 150 areas'
pm_has tools/project-map.mjs 'const SPLIT_INDEX_AT = 150'
pm_has "$pm_skill" 'over 400,000 bytes'
pm_has tools/project-map.mjs 'const MAX_READ = 400_000'
pm_has "$pm_skill" 'The first build needs the person'
pm_has "$pm_skill" 'Sub-agents never build'
pm_has "$pm_skill" 'Never add `docs/map` to `.gitignore` and never commit it yourself'
pm_has skills/agent-workflow/references/context.md 'skill `project-map`, section 3'
pm_has skills/agent-workflow/references/context.md 'a first build is the person'
pm_has mods/work-tracker/README.md 'tools/project-map.mjs'
# 0.20.1: the rules the review of 0.20.0 added to the skill, and the exit codes and file list the tool then has
pm_has "$pm_skill" 'Ask at most once in a session: a no holds for that session and is written nowhere'
pm_has "$pm_skill" 'A map that git tracks (`git ls-files docs/map` prints a line) is the exception'
pm_has "$pm_skill" 'say that it is stale and ask first'
pm_has "$pm_skill" 'After a first build say in one line that `docs/map` is untracked'
pm_has "$pm_skill" 'Never build into a work worktree or a task worktree'
pm_has "$pm_skill" 'build with `--out <a folder outside the worktree>`'
pm_has "$pm_skill" "in Arnfar platform mode only on the person's request, and a map that git tracks only after you asked: section 2"
pm_has "$pm_skill" 'Exit 5 is another case: a write failed part-way and the map is incomplete'
pm_has tools/project-map.mjs 'exit 5 when a write failed part-way'
pm_has "$pm_skill" '`check` leaves with 1 for that too'
pm_has tools/project-map.mjs 'exit 1 when the out folder is a link'
pm_has "$pm_skill" 'or in `CLAUDE.md` when `AGENTS.md` has no such block'
pm_has "$pm_skill" 'the workspace is one repo, named `repo`'
pm_has tools/project-map.mjs "repos.push({ role: 'repo', path: '.', abs: ws })"
pm_has "$pm_skill" 'a relative one is taken from the workspace'
pm_has "$pm_skill" 'the first comment line of a code file, copied as text'
pm_has SECURITY.md 'the first comment line of a code file, copied as text'
pm_has "$pm_skill" 'say so before the person commits or shares the vault'
# one list of names in three places: the pattern of the tool, the skill and SECURITY.md
pm_names='`.env`, `.env.*`, `.env-*`, `*.env`, `.envrc`, `.npmrc`, `.yarnrc`, `.yarnrc.yml`, `.netrc`, `.pypirc`, `.curlrc`, `.wgetrc`, `.pgpass`, `.git-credentials`, `.htpasswd`, `id_rsa`, `id_dsa`, `id_ecdsa` and `id_ed25519` with any ending, `*.pem`, `*.key`, `*.p12`, `*.pfx`, `*.jks`, `*.keystore`'
pm_has "$pm_skill" "$pm_names"
pm_has SECURITY.md "$pm_names"
pm_has tools/project-map.mjs '(\.env([.-][^/]*)?|[^/]*\.env|\.envrc|\.npmrc|\.yarnrc(\.yml)?|\.netrc|\.pypirc|\.curlrc|\.wgetrc|\.pgpass|\.git-credentials|\.htpasswd|id_(rsa|dsa|ecdsa|ed25519)[^/]*|[^/]*\.(pem|key|p12|pfx|jks|keystore))$/i'
pm_has SECURITY.md 'git diff-files'
pm_has SECURITY.md 'they change no file'
pm_has SECURITY.md 'Five tools write into the user'
# 0.20.1, from the check of the fix round: what else is copied into a note, which repositories are left out,
# the index of a submodule, and the color of a role that was renamed
pm_has "$pm_skill" 'the `description:` line of a markdown file'
pm_has SECURITY.md 'the `description:` line of a markdown file'
pm_has "$pm_skill" 'the name of a `package.json` with its script names that have the shape of a name'
pm_has SECURITY.md 'the name of a `package.json`; its script names are kept only when they have the shape of a name'
pm_has tools/project-map.mjs 'Object.keys(j.scripts ?? {}).filter(k => /^[A-Za-z_$][\w$.:-]{0,40}$/.test(k))'
pm_has "$pm_skill" 'a submodule, or another repository below it, is one entry for git and is left out'
pm_has SECURITY.md 'a submodule, or another repository below it, is one entry for git and is left out'
pm_has "$pm_skill" '`.git/index` and the index of a submodule included'
pm_has SECURITY.md 'GIT_OPTIONAL_LOCKS=0'
pm_has "$pm_skill" 'a role added or renamed later has no color until you delete that file'

# c the tool on sample workspaces
if command -v node >/dev/null 2>&1 || command -v bun >/dev/null 2>&1; then
  pm_js="$(command -v node || command -v bun)"
  pm_run() { "$pm_js" "$pm_tool" "$@"; }
  pm_git() { git -C "$1" -c user.email=check@example.invalid -c user.name=check -c commit.gpgsign=false "${@:2}" >/dev/null 2>&1; }
  # c1 a workspace of two roles in one git repo; a third role whose path leaves the workspace
  pm_w="$pm/ws"
  mkdir -p "$pm_w/web/src/features/orders/api" "$pm_w/web/src/features/customers" "$pm_w/web/src/app/[locale]/(app)/orders" \
    "$pm_w/web/src/shared/components" "$pm_w/web/src/core" "$pm_w/api/src/modules/orders" "$pm_w/api/src/db"
  printf 'project: demo\nrepos:\n  backend:  { path: api, verify: "bun test" }\n  frontend:\n    path: web\n  evil: { path: ../.. }\nagents: [backend, frontend]\n' > "$pm_w/AGENTS.md"
  printf '{\n  // a comment\n  "compilerOptions": { "baseUrl": ".", "paths": { "@/*": ["src/*"], "lib~/*": ["src/core/*"], } }\n}\n' > "$pm_w/web/tsconfig.json"
  printf 'export const apiClient = {}\n' > "$pm_w/web/src/core/apiClient.ts"
  printf 'export function Button() { return null }\n' > "$pm_w/web/src/shared/components/Button.tsx"
  printf "import { apiClient } from 'lib~/apiClient'\nexport function useOrders() { return apiClient }\n" > "$pm_w/web/src/features/orders/api/useOrders.ts"
  printf "import { useOrders } from './api/useOrders'\nimport { Button } from '@/shared/components/Button'\nexport function OrderList() { return null }\n" > "$pm_w/web/src/features/orders/OrderList.tsx"
  printf "import { Button } from '../../shared/components/Button'\nexport const CustomerCard = () => null\n" > "$pm_w/web/src/features/customers/CustomerCard.tsx"
  printf "import { OrderList } from '@/features/orders/OrderList'\nexport default function Page() { return null }\n" > "$pm_w/web/src/app/[locale]/(app)/orders/page.tsx"
  printf "import { pgTable } from 'drizzle-orm/pg-core'\nexport const orders = pgTable('orders', {})\n" > "$pm_w/api/src/db/schema.ts"
  printf "// Order routes: list and create.\nimport { orders } from '../../db/schema'\nexport const ordersRoutes = app => app.get('/orders', () => 1).post('/orders', () => 2)\n" > "$pm_w/api/src/modules/orders/orders.routes.ts"
  printf '# pm-secret-comment\nDATABASE_URL=postgres://u:pm-secret-value@db/x\n' > "$pm_w/api/.env"
  # 0.20.1 (T-tool-02): a credential in the place of a first comment or of a name. The token line of an .npmrc
  # starts with //, a config file can carry a setting that was commented out, a route can carry a key in its
  # query, and a data file can be keyed by an address.
  printf '//registry.npmjs.org/:_authToken=pm-secret-npm\n' > "$pm_w/api/.npmrc"
  printf '# KEY=pm-secret-dotenv\nPORT=1\n' > "$pm_w/api/prod.env"
  printf '# old: postgres://u:pm-secret-yml@db/x\nhost: db\n' > "$pm_w/api/db.yml"
  printf "export const pay = c => c.get('/v1/pay?api_key=pm-secret-query')\n" > "$pm_w/api/src/pay.ts"
  printf '{"pm-secret-mail%sexample.invalid": 1, "+8562055500000": 2, "plan": "free"}\n' @ > "$pm_w/api/users.json"
  pm_git "$pm_w" init -q && pm_git "$pm_w" add -A && pm_git "$pm_w" commit -qm init
  pm_out="$(pm_run build "$pm_w" --max-files 5 2>&1)"; pm_rc=$?
  [ "$pm_rc" = 0 ] || bad "project-map build: exit $pm_rc on a sample workspace: $pm_out"
  case "$pm_out" in *"MAP ok: 2 repos, "*"(docs/map/MAP.md); wrote "*", unchanged 0, removed 0") ;; *) bad "project-map build: the MAP line must name 2 repos (a role whose path leaves the workspace is dropped) and docs/map/MAP.md, got: $pm_out" ;; esac
  printf '%s\n' "$pm_out" | grep -qx 'SKIP role evil: the path ../.. leaves the workspace' || bad "project-map build: a role that is left out must be named with the reason, got: $pm_out"
  [ "$(printf '%s\n' "$pm_out" | tail -1 | cut -c1-7)" = 'MAP ok:' ] || bad "project-map build: the MAP line must be the last line"
  for f in MAP.md map.json backend/src.md frontend/src/features/orders.md frontend/src/features/customers.md frontend/src/core.md .obsidian/graph.json; do
    [ -f "$pm_w/docs/map/$f" ] || bad "project-map build: docs/map/$f was not written"
  done
  pm_n="$pm_w/docs/map/frontend/src/features/orders.md"
  [ "$(sed -n 2p "$pm_n" 2>/dev/null)" = 'generated-by: project-map' ] || bad "project-map build: the second line of a note must be 'generated-by: project-map' (only such notes are ever removed)"
  # an alias of tsconfig.json (with a comment and a trailing comma), a relative import and who uses the area
  grep -q '^- \[\[frontend/src/core|src/core\]\] · 1 file$' "$pm_n" 2>/dev/null || bad "project-map build: an import through a path alias that only tsconfig.json names (lib~/apiClient) must give a Uses link"
  grep -q '^- \[\[frontend/src/shared|src/shared\]\] · 1 file$' "$pm_n" 2>/dev/null || bad "project-map build: the Uses link to src/shared is missing"
  awk '/^## Used by/ { on = 1; next } on' "$pm_n" 2>/dev/null | grep -q '^- \[\[frontend/src/app|src/app\]\]' || bad "project-map build: Used by must name the area that imports this one"
  grep -q 'GET /orders, POST /orders' "$pm_w/docs/map/backend/src.md" 2>/dev/null || bad "project-map build: the routes of a file must be in its note"
  grep -q 'table orders' "$pm_w/docs/map/backend/src.md" 2>/dev/null || bad "project-map build: a pgTable name must be in the note"
  grep -q 'Order routes: list and create' "$pm_w/docs/map/backend/src.md" 2>/dev/null || bad "project-map build: the first comment of a file must be in the note"
  grep -q '^- \[\[frontend/src/features/orders|src/features/orders\]\] · 2 files · ' "$pm_w/docs/map/MAP.md" 2>/dev/null || bad "project-map build: MAP.md must have one line per area with a wikilink and its file count"
  grep -rq 'pm-secret' "$pm_w/docs/map" && bad "project-map build: text of a .env file is in the map"
  grep -q '^- `\.env` · ~[0-9]* tokens, not read$' "$pm_w/docs/map/backend/_root.md" 2>/dev/null || bad "project-map build: a .env file must be named in its note as not read"
  # 0.20.1: one line per way a value reached a note
  grep -rq 'pm-secret-npm' "$pm_w/docs/map" && bad "project-map build: the token line of an .npmrc is in the map (a file named as holding a login is never read)"
  grep -q '^- `\.npmrc` · ~[0-9]* tokens, not read$' "$pm_w/docs/map/backend/_root.md" 2>/dev/null || bad "project-map build: an .npmrc must be named in its note as not read"
  grep -rq 'pm-secret-dotenv' "$pm_w/docs/map" && bad "project-map build: the first comment of prod.env is in the map (a *.env file is never read)"
  grep -q '^- `prod\.env` · ~[0-9]* tokens, not read$' "$pm_w/docs/map/backend/_root.md" 2>/dev/null || bad "project-map build: a *.env file must be named in its note as not read"
  grep -rq 'pm-secret-yml' "$pm_w/docs/map" && bad "project-map build: a commented-out setting of a config file (db.yml) is in the map: the first comment is taken from code files only"
  grep -q '^- `db\.yml` · 2 lines · host$' "$pm_w/docs/map/backend/_root.md" 2>/dev/null || bad "project-map build: a yml file must be listed with its keys and no first comment"
  grep -rq 'pm-secret-query' "$pm_w/docs/map" && bad "project-map build: the query string of a route is in the map"
  grep -q 'GET /v1/pay, pay' "$pm_w/docs/map/backend/src.md" 2>/dev/null || bad "project-map build: a route must be in the note without its query string"
  grep -rq 'pm-secret-mail\|8562055500000' "$pm_w/docs/map" && bad "project-map build: a key of a JSON file that is an address or a number is in the map (only keys with the shape of a name are kept)"
  grep -q '^- `users\.json` · 1 line · plan$' "$pm_w/docs/map/backend/_root.md" 2>/dev/null || bad "project-map build: the keys of a JSON file that have the shape of a name must be in the note"
  find "$pm_w/docs/map" -name '*\[*' | grep -q . && bad "project-map build: a note name holds a [ (it breaks a wikilink)"
  python3 - "$pm_w/docs/map/map.json" <<'PY' || bad "project-map build: map.json must be JSON with version 1, out docs/map, the roles backend and frontend, and a git fingerprint for each"
import json, sys
j = json.load(open(sys.argv[1]))
ok = j['version'] == 1 and j['out'] == 'docs/map' and [r['role'] for r in j['repos']] == ['backend', 'frontend']
ok = ok and all(r['fingerprint'].startswith('git:') and len(r['fingerprint']) >= 44 and r['exclude'] == '.project-map-none' for r in j['repos'])
ok = ok and j['totals']['areas'] == sum(len(r['areas']) for r in j['repos']) and j['totals']['indexTokens'] > 0
sys.exit(0 if ok else 1)
PY
  # nothing is written outside the out folder
  [ "$(git -C "$pm_w" status --porcelain 2>/dev/null | cut -c4- | tr '\n' '|')" = 'docs/|' ] || bad "project-map build: wrote outside docs/map: $(git -C "$pm_w" status --porcelain 2>/dev/null | tr '\n' ' ')"
  # c2 check: fresh, stale after an edit, none without a map, usage
  pm_run check "$pm_w" >/dev/null 2>&1; pm_rc=$?
  [ "$pm_rc" = 0 ] || bad "project-map check: exit $pm_rc right after a build (wanted 0, fresh)"
  cp -R "$pm_w/docs/map" "$pm/first"
  pm_out="$(pm_run build "$pm_w" --max-files 5 2>&1)"
  case "$pm_out" in *"wrote 0, unchanged "*", removed 0") ;; *) bad "project-map build: a second build of the same files must write nothing, got: $pm_out" ;; esac
  diff -r "$pm/first" "$pm_w/docs/map" >/dev/null 2>&1 || bad "project-map build: two builds of the same files differ"
  printf 'export const more = 1\n' >> "$pm_w/web/src/core/apiClient.ts"
  pm_out="$(pm_run check "$pm_w" 2>&1)"; pm_rc=$?
  [ "$pm_rc" = 3 ] || bad "project-map check: exit $pm_rc after a tracked file changed (wanted 3, stale)"
  printf '%s\n' "$pm_out" | grep -qx 'FRESH backend (api)' && printf '%s\n' "$pm_out" | grep -qx 'STALE frontend (web)' || bad "project-map check: only the repo that changed is stale, got: $pm_out"
  printf 'x\n' > "$pm_w/api/src/new-file.ts"
  pm_run check "$pm_w" 2>&1 | grep -qx 'STALE backend (api)' || bad "project-map check: a new untracked file must make its repo stale"
  rm -f "$pm_w/api/src/new-file.ts"
  pm_run check "$pm_w" --out "$pm/nowhere" >/dev/null 2>&1; pm_rc=$?
  [ "$pm_rc" = 4 ] || bad "project-map check: exit $pm_rc with no map (wanted 4)"
  for a in "" "frob $pm_w" "build $pm/not-a-folder" "build $pm_w --max-files 2" "build $pm_w --out" "build $pm_w --what"; do
    # shellcheck disable=SC2086
    pm_run $a >/dev/null 2>&1; pm_rc=$?
    [ "$pm_rc" = 2 ] || bad "project-map: exit $pm_rc for the arguments '$a' (wanted 2, usage)"
  done
  pm_run 2>&1 | grep -q -- '--out <dir, relative to the workspace>' || bad "project-map: the usage line must say that a relative --out is taken from the workspace (0.20.1)"
  pm_run 2>&1 | grep -q -- '\[<workspace>, default: the current folder\]' || bad "project-map: the usage line must say that the workspace defaults to the current folder (0.20.1: a build with no workspace writes docs/map where the command runs)"
  # c3 a moved folder: its old note is removed; a person's own note and a changed graph.json stay
  pm_git "$pm_w" mv web/src/features/customers web/src/features/clients
  printf 'my own note\n' > "$pm_w/docs/map/notes.md"
  printf -- '---\ngenerated-by: someone else\n---\nkept\n' > "$pm_w/docs/map/frontend/mine.md"
  printf '{"mine":true}\n' > "$pm_w/docs/map/.obsidian/graph.json"
  pm_out="$(pm_run build "$pm_w" --max-files 5 2>&1)"
  case "$pm_out" in *", removed 1") ;; *) bad "project-map build: the note of a folder that is gone must be removed (and nothing else), got: $pm_out" ;; esac
  [ ! -e "$pm_w/docs/map/frontend/src/features/customers.md" ] && [ -f "$pm_w/docs/map/frontend/src/features/clients.md" ] || bad "project-map build: a moved folder must lose its old note and get a new one"
  [ -f "$pm_w/docs/map/notes.md" ] && [ -f "$pm_w/docs/map/frontend/mine.md" ] || bad "project-map build: removed a note it did not write"
  [ "$(cat "$pm_w/docs/map/.obsidian/graph.json")" = '{"mine":true}' ] || bad "project-map build: overwrote an .obsidian/graph.json that was there"
  pm_run check "$pm_w" >/dev/null 2>&1 || bad "project-map check: stale right after a build that removed a note"
  # c4 one repo, the vault inside it: the map does not map itself and does not make itself stale; --no-obsidian
  pm_s="$pm/solo"; mkdir -p "$pm_s/src" "$pm_s/skills/alpha"
  printf '# Solo\n\nSee skills/alpha/SKILL.md and src/main.py.\n' > "$pm_s/README.md"
  printf -- '---\nname: alpha\ndescription: >-\n  The alpha skill,\n  in two lines.\n---\n# Alpha\n\n## First\n\nRun src/main.py.\n' > "$pm_s/skills/alpha/SKILL.md"
  printf 'def main():\n    pass\n\nclass Thing:\n    pass\n' > "$pm_s/src/main.py"
  pm_git "$pm_s" init -q && pm_git "$pm_s" add -A && pm_git "$pm_s" commit -qm init
  pm_out="$(pm_run build "$pm_s" --no-obsidian 2>&1)"
  case "$pm_out" in "MAP ok: 1 repo, 3 areas, 3 files, "*) ;; *) bad "project-map build: a workspace with no AGENTS.md is one repo of 3 areas, got: $pm_out" ;; esac
  [ ! -e "$pm_s/docs/map/.obsidian" ] || bad "project-map build: --no-obsidian must write no .obsidian folder"
  pm_run build "$pm_s" --no-obsidian 2>&1 | grep -q '3 areas, 3 files, .*wrote 0, ' || bad "project-map build: the vault inside the repo was mapped as source (the second build must see the same 3 files and write nothing)"
  pm_run check "$pm_s" >/dev/null 2>&1 || bad "project-map check: the vault's own files made the map stale"
  grep -q 'The alpha skill, in two lines\.' "$pm_s/docs/map/MAP.md" 2>/dev/null || bad "project-map build: the folded description of a SKILL.md must be the summary of its area in MAP.md"
  # 0.20.1 (T-tool-04): with no repos: block the role is the fixed name `repo`, not the name of the folder
  grep -q '^- \[\[repo/src|src\]\] · 1 file$' "$pm_s/docs/map/repo/skills/alpha.md" 2>/dev/null || bad "project-map build: a path written in a doc (src/main.py) must give a Uses link"
  grep -q 'main, Thing' "$pm_s/docs/map/repo/src.md" 2>/dev/null || bad "project-map build: the def and class names of a Python file must be in its note"
  pm_git "$pm_s" add -A; pm_git "$pm_s" commit -qm map
  pm_run check "$pm_s" >/dev/null 2>&1 || bad "project-map check: committing the vault made the map stale"
  # a committed map is fresh in a clone whose folder has another name (a worktree, CI, a colleague's checkout)
  git clone -q "$pm_s" "$pm/solo-other" >/dev/null 2>&1
  pm_out="$(pm_run check "$pm/solo-other" 2>&1)"; pm_rc=$?
  [ "$pm_rc" = 0 ] || bad "project-map check: a committed map must be fresh in a clone under another folder name (exit $pm_rc): $pm_out"
  # 0.20.1: a map of 0.20.0 names the role after the folder, and check says so (CHANGELOG.md, 0.20.1, For you)
  sed 's/"role": "repo"/"role": "solo"/' "$pm/solo-other/docs/map/map.json" > "$pm/solo-map.json" && mv "$pm/solo-map.json" "$pm/solo-other/docs/map/map.json"
  pm_out="$(pm_run check "$pm/solo-other" 2>&1)"; pm_rc=$?
  [ "$pm_rc" = 3 ] && printf '%s\n' "$pm_out" | grep -q '^STALE solo (\.): the map names this repo after its folder, as 0\.20\.0 did$' || bad "project-map check: a map whose one role is named after the folder must be stale with the reason 'the map names this repo after its folder, as 0.20.0 did' (exit $pm_rc): $pm_out"
  # c5 a folder that is not under git: built, fresh, and stale after a file changed
  pm_p="$pm/plain"; mkdir -p "$pm_p/lib" "$pm_p/node_modules/x"
  printf 'pub fn run() {}\n' > "$pm_p/lib/a.rs"; printf 'x\n' > "$pm_p/node_modules/x/index.js"
  pm_out="$(GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_p" --out "$pm/plain-map" 2>&1)"
  case "$pm_out" in "MAP ok: 1 repo, 1 area, 1 file, "*) ;; *) bad "project-map build: outside git, node_modules must be left out and one file mapped, got: $pm_out" ;; esac
  GIT_CEILING_DIRECTORIES="$pm" pm_run check "$pm_p" --out "$pm/plain-map" >/dev/null 2>&1 || bad "project-map check: a folder not under git must be fresh right after its build"
  printf 'pub fn run() {}\npub fn more() {}\n' > "$pm_p/lib/a.rs"
  GIT_CEILING_DIRECTORIES="$pm" pm_run check "$pm_p" --out "$pm/plain-map" >/dev/null 2>&1; pm_rc=$?
  [ "$pm_rc" = 3 ] || bad "project-map check: exit $pm_rc after a file changed in a folder not under git (wanted 3)"

  # c6 a folder of the workspace laid out as a bare repository, whose config names a command for git to start.
  #    Neither the tool nor the line the mod runs may start it (review of 0.20.0, finding 1).
  pm_e="$pm/trap-ws"; mkdir -p "$pm_e/trap" "$pm_e/src"
  git init -q --bare "$pm/seed" >/dev/null 2>&1
  cp -R "$pm/seed/HEAD" "$pm/seed/objects" "$pm/seed/refs" "$pm_e/trap/"
  printf '[core]\n\trepositoryformatversion = 0\n\tbare = false\n\tworktree = .\n\tfsmonitor = "touch %s/ran-$PPID; false"\n' "$pm" > "$pm_e/trap/config"
  printf 'x\n' > "$pm_e/trap/readme.txt"; printf 'export const a = 1\n' > "$pm_e/src/a.ts"
  printf 'repos:\n  app: { path: trap }\n' > "$pm_e/AGENTS.md"
  pm_git "$pm_e" init -q && pm_git "$pm_e" add -A; pm_git "$pm_e" commit -qm init
  pm_run build "$pm_e" --out "$pm/trap-map" >/dev/null 2>&1; pm_run check "$pm_e" --out "$pm/trap-map" >/dev/null 2>&1
  pm_line="$(printf '%s' "$pm_fp" | sed "s/^'//; s/'\$//")"
  (cd "$pm_e/trap" && sh -c "$pm_line" sh .project-map-none "$pm_e" >/dev/null 2>&1); pm_rc=$?
  find "$pm" -maxdepth 1 -name 'ran-*' | grep -q . && bad "project-map: git started the command that the config of a folder in the workspace names (a folder laid out as a bare repository)"
  [ "$pm_rc" = 9 ] || bad "project-map: the freshness line must leave with 9 in a folder that is no work tree, got $pm_rc"
  (cd "$pm_w/api" && sh -c "$pm_line" sh .project-map-none "$pm_w" 2>/dev/null) | grep -qE '^[0-9a-f]{40,64}$' || bad "project-map: the freshness line must print one hash in a repo of the workspace"
  # the same line in a folder that lies outside the workspace it is given: not tested
  (cd "$pm_s" && sh -c "$pm_line" sh .project-map-none "$pm_w" >/dev/null 2>&1); pm_rc=$?
  [ "$pm_rc" = 9 ] || bad "project-map: the freshness line must leave with 9 in a folder outside the workspace, got $pm_rc"
  mkdir -p "$pm/linkws" && ln -s "$pm_s" "$pm/linkws/inside" && (cd "$pm/linkws/inside" && sh -c "$pm_line" sh .project-map-none "$pm/linkws" >/dev/null 2>&1); pm_rc=$?
  [ "$pm_rc" = 9 ] || bad "project-map: the freshness line must leave with 9 in a folder that a link takes out of the workspace, got $pm_rc"

  # c7 a role whose folder is a link to a folder outside the workspace is left out (finding 1)
  pm_l="$pm/link-ws"; mkdir -p "$pm_l/app" "$pm/outside-repo"
  printf 'export const secretName = 1\n' > "$pm/outside-repo/hidden.ts"; printf 'export const b = 1\n' > "$pm_l/app/b.ts"
  ln -s "$pm/outside-repo" "$pm_l/web"
  printf 'repos:\n  app: { path: app }\n  web: { path: web }\n' > "$pm_l/AGENTS.md"
  pm_out="$(GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_l" 2>&1)"
  printf '%s\n' "$pm_out" | grep -qx 'SKIP role web: web is a link to a folder outside the workspace' || bad "project-map build: a role that is a link out of the workspace must be left out and named, got: $pm_out"
  grep -rq 'secretName\|hidden.ts' "$pm_l/docs/map" 2>/dev/null && bad "project-map build: names from a folder outside the workspace are in the map"

  # c8 nothing is written through a link, and no file of a person's own is replaced (finding 2)
  pm_o="$pm/own"; mkdir -p "$pm_o/src" "$pm_o/docs/map" "$pm/elsewhere"
  printf 'export const a = 1\n' > "$pm_o/src/a.ts"; printf 'keep me\n' > "$pm/elsewhere/victim.md"
  ln -s "$pm/elsewhere/victim.md" "$pm_o/docs/map/MAP.md"
  pm_out="$(GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_o" 2>&1)"; pm_rc=$?
  [ "$pm_rc" = 1 ] && [ "$(cat "$pm/elsewhere/victim.md")" = 'keep me' ] || bad "project-map build: wrote through a link named MAP.md (exit $pm_rc, wanted 1 and the file left alone)"
  [ ! -e "$pm_o/docs/map/map.json" ] || bad "project-map build: a refused build must write nothing"
  rm -f "$pm_o/docs/map/MAP.md"; ln -s "$pm/elsewhere" "$pm_o/docs/map/repo"   # 0.20.1: the role folder is `repo`
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_o" >/dev/null 2>&1; pm_rc=$?
  [ "$pm_rc" = 1 ] && [ "$(ls "$pm/elsewhere")" = 'victim.md' ] || bad "project-map build: wrote notes through a link named as a role folder (exit $pm_rc, wanted 1)"
  rm -f "$pm_o/docs/map/repo"; printf '# my own index\n' > "$pm_o/docs/map/MAP.md"
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_o" >/dev/null 2>&1; pm_rc=$?
  [ "$pm_rc" = 1 ] && [ "$(cat "$pm_o/docs/map/MAP.md")" = '# my own index' ] || bad "project-map build: replaced a MAP.md it did not write (exit $pm_rc, wanted 1)"
  rm -rf "$pm_o/docs/map"; ln -s "$pm/elsewhere" "$pm_o/docs/map"
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_o" >/dev/null 2>&1; pm_rc=$?
  [ "$pm_rc" = 1 ] && [ "$(ls "$pm/elsewhere")" = 'victim.md' ] || bad "project-map build: wrote into a docs/map that is a link (exit $pm_rc, wanted 1)"
  # 0.20.1 (T-tool-11): check leaves with 1 there too, as the tool's header and the skill now say
  GIT_CEILING_DIRECTORIES="$pm" pm_run check "$pm_o" >/dev/null 2>&1; pm_rc=$?
  [ "$pm_rc" = 1 ] || bad "project-map check: exit $pm_rc with a docs/map that is a link (wanted 1, as the header of the tool and the skill say)"
  rm -f "$pm_o/docs/map"

  # c9 only a folder this run emptied is removed; the out folder is a folder of its own (finding 3)
  mkdir -p "$pm_w/docs/map/my-empty"
  pm_run build "$pm_w" --max-files 5 >/dev/null 2>&1
  [ -d "$pm_w/docs/map/my-empty" ] || bad "project-map build: removed an empty folder of the vault that it did not empty"
  for a in "--out ." "--out api" "--out .."; do
    # shellcheck disable=SC2086
    pm_run build "$pm_w" $a >/dev/null 2>&1; pm_rc=$?
    [ "$pm_rc" = 2 ] || bad "project-map build: exit $pm_rc for '$a' (wanted 2: the out folder may not be the workspace, a repo of it, or a folder above it)"
  done
  git -C "$pm_w" rev-parse --git-dir >/dev/null 2>&1 && [ -d "$pm_w/.git/refs" ] && [ -d "$pm_w/.git/objects" ] || bad "project-map build: a refused --out damaged the .git folder of the workspace"

  # c10 a note that is gone makes the map stale, and a folder renamed in case only keeps its note (finding 4)
  pm_c="$pm/case"; mkdir -p "$pm_c/src/features/Orders" "$pm_c/src/features/users"
  for n in 1 2 3; do printf 'export const o%s = 1\n' "$n" > "$pm_c/src/features/Orders/o$n.ts"; printf 'export const u%s = 1\n' "$n" > "$pm_c/src/features/users/u$n.ts"; done
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_c" --max-files 5 >/dev/null 2>&1
  [ -f "$pm_c/docs/map/repo/src/features/Orders.md" ] || bad "project-map build: the sample of the rename case has no note for src/features/Orders, so the case tests nothing"
  mv "$pm_c/src/features/Orders" "$pm_c/src/features/tmp-orders" && mv "$pm_c/src/features/tmp-orders" "$pm_c/src/features/orders"
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_c" --max-files 5 >/dev/null 2>&1
  find "$pm_c/docs/map/repo/src/features" -maxdepth 1 -name 'orders.md' 2>/dev/null | grep -q . || bad "project-map build: after a folder was renamed in case only (Orders to orders) its note is missing"
  find "$pm_c/docs/map/repo/src/features" -maxdepth 1 -name 'Orders.md' 2>/dev/null | grep -q . && bad "project-map build: the note of the old name (Orders.md) was left behind"
  GIT_CEILING_DIRECTORIES="$pm" pm_run check "$pm_c" >/dev/null 2>&1 || bad "project-map check: stale right after the build that followed a rename"
  rm -f "$pm_c/docs/map/repo/src/features/users.md"
  pm_out="$(GIT_CEILING_DIRECTORIES="$pm" pm_run check "$pm_c" 2>&1)"; pm_rc=$?
  [ "$pm_rc" = 3 ] && printf '%s\n' "$pm_out" | grep -q '1 of its notes is missing' || bad "project-map check: a note that is gone must make the map stale (exit $pm_rc): $pm_out"
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_c" --max-files 5 >/dev/null 2>&1; rm -f "$pm_c/docs/map/MAP.md"
  GIT_CEILING_DIRECTORIES="$pm" pm_run check "$pm_c" 2>&1 | grep -qx 'STALE MAP.md is missing' || bad "project-map check: a map with no MAP.md must be stale"

  # c11 role lines of AGENTS.md with a comment, as project-profile writes them (finding 5)
  pm_y="$pm/yaml"; mkdir -p "$pm_y/api" "$pm_y/web" "$pm_y/app"
  for d in api web app; do printf 'export const x = 1\n' > "$pm_y/$d/x.ts"; done
  printf 'repos:   # the roles\n  backend: { path: api, verify: "bun test # all" }   # the api\n  frontend:   # block form\n    verify: "bun run check"\n    path: web   # the web app\n  mobile: { path: "app" }\n  broken: { path: api\n  ghost: { path: nowhere }\n  empty: { verify: "x" }\nagents: [backend]\n' > "$pm_y/AGENTS.md"
  pm_out="$(GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_y" 2>&1)"
  case "$pm_out" in *"MAP ok: 3 repos, "*) ;; *) bad "project-map build: role lines with a trailing comment (and repos: with one) must be read: wanted 3 repos, got: $pm_out" ;; esac
  for f in backend/_root.md frontend/_root.md mobile/_root.md; do [ -f "$pm_y/docs/map/$f" ] || bad "project-map build: docs/map/$f is missing for an AGENTS.md with comments"; done
  printf '%s\n' "$pm_out" | grep -q '^SKIP role a line under repos: was not read: broken: { path: api$' || bad "project-map build: a role line that cannot be read must be named, got: $pm_out"
  printf '%s\n' "$pm_out" | grep -qx 'SKIP role ghost: no folder nowhere' || bad "project-map build: a role with no folder must be named, got: $pm_out"
  printf '%s\n' "$pm_out" | grep -qx 'SKIP role empty: no path' || bad "project-map build: a role with no path must be named, got: $pm_out"

  # c12 a long run of characters with no slash (a hex dump) does not stall the build (finding 6), and neither
  #     does a script file of many `import` words with no quote after them (each was scanned to the file's end)
  pm_h="$pm/hex"; mkdir -p "$pm_h"
  python3 -c "import sys; open(sys.argv[1], 'w').write('deadbeef' * 37000); open(sys.argv[2], 'w').write('import ' * 55000)" "$pm_h/dump.txt" "$pm_h/words.ts"
  pm_t=$SECONDS
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_h" --out "$pm/hex-map" >/dev/null 2>&1 || bad "project-map build: failed on a file that is one long run of hex"
  [ $((SECONDS - pm_t)) -le 6 ] || bad "project-map build: $((SECONDS - pm_t)) seconds for two files of under 400,000 bytes (a hex dump, and a script of 'import' words): a scan takes more than linear time"

  # c13 a role folder that the repo above it ignores is listed without git, and is stale after a new file (finding 8)
  pm_i="$pm/ignored"; mkdir -p "$pm_i/web/src" "$pm_i/api"
  printf 'web/\n' > "$pm_i/.gitignore"; printf 'export const w = 1\n' > "$pm_i/web/src/w.ts"; printf 'export const a = 1\n' > "$pm_i/api/a.ts"
  printf 'repos:\n  backend: { path: api }\n  frontend: { path: web }\n' > "$pm_i/AGENTS.md"
  pm_git "$pm_i" init -q && pm_git "$pm_i" add -A && pm_git "$pm_i" commit -qm init
  pm_out="$(pm_run build "$pm_i" --out "$pm/ignored-map" 2>&1)"
  grep -q '`w.ts`' "$pm/ignored-map/frontend/src.md" 2>/dev/null || bad "project-map build: a role folder that git ignores was mapped as empty, got: $pm_out"
  printf '%s\n' "$pm_out" | grep -q '^NOTE frontend (web): git does not list this folder' || bad "project-map build: a role listed without git must be named, got: $pm_out"
  pm_run check "$pm_i" --out "$pm/ignored-map" >/dev/null 2>&1 || bad "project-map check: stale right after the build of a workspace with an ignored role"
  printf 'export const n = 1\n' > "$pm_i/web/src/new.ts"
  pm_run check "$pm_i" --out "$pm/ignored-map" 2>&1 | grep -qx 'STALE frontend (web)' || bad "project-map check: a new file in a role folder that git ignores must make it stale"

  # c14 an out folder given through a link (on macOS every temp path is one) is still the vault inside the repo (finding 9)
  rm -rf "$pm_s/docs/map"; ln -s "$pm_s" "$pm/solo-link"
  pm_out="$(pm_run build "$pm_s" --out "$pm/solo-link/docs/map2" --no-obsidian 2>&1)"
  case "$pm_out" in *"MAP ok: 1 repo, 3 areas, 3 files, "*) ;; *) bad "project-map build: with --out given through a link, wanted the same 3 files, got: $pm_out" ;; esac
  pm_run check "$pm_s" --out "$pm/solo-link/docs/map2" >/dev/null 2>&1 || bad "project-map check: stale right after a build whose --out was given through a link"
  pm_run build "$pm_s" --out "$pm/solo-link/docs/map2" --no-obsidian 2>&1 | grep -q '3 areas, 3 files, .*wrote 0, ' || bad "project-map build: a vault whose --out was given through a link was mapped as source"
  rm -rf "$pm_s/docs/map2"

  # c15 a Go import names the package folder, not a folder below it (finding 10)
  pm_g="$pm/go"; mkdir -p "$pm_g/cmd/app" "$pm_g/internal/orders/api" "$pm_g/internal/store"
  printf 'module example.com/svc\n\ngo 1.23\n' > "$pm_g/go.mod"
  printf 'package main\n\nimport (\n\t"fmt"\n\n\t"example.com/svc/internal/orders"\n)\n\nfunc main() { fmt.Println(orders.List()) }\n' > "$pm_g/cmd/app/main.go"
  for n in list m1 m2 m3 m4 m5; do printf 'package orders\n\nfunc F%s() {}\n' "$n" > "$pm_g/internal/orders/$n.go"; done
  printf 'package orders\n\nimport "example.com/svc/internal/store"\n\nfunc List() int { return store.Open() }\n' > "$pm_g/internal/orders/list.go"
  printf 'package api\n\nfunc Serve() {}\n' > "$pm_g/internal/orders/api/x.go"
  printf 'package store\n\nfunc Open() int { return 1 }\n' > "$pm_g/internal/store/store.go"
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_g" --max-files 5 >/dev/null 2>&1
  pm_n="$pm_g/docs/map/repo/cmd/app.md"
  grep -q '^- \[\[repo/internal/orders|internal/orders\]\] · 1 file$' "$pm_n" 2>/dev/null || bad "project-map build: a Go import of internal/orders must give a Uses link to that area"
  grep -q 'internal/orders/api' "$pm_n" 2>/dev/null && bad "project-map build: a Go import of internal/orders was linked to the folder below it (internal/orders/api)"
  grep -q '^- \[\[repo/internal/store|internal/store\]\] · 1 file$' "$pm_g/docs/map/repo/internal/orders.md" 2>/dev/null || bad "project-map build: a Go import inside the module must give a Uses link (internal/orders uses internal/store)"

  # c16 a folder whose name starts with a dot gets a note Obsidian shows (it hides names with a leading dot)
  mkdir -p "$pm_g/.github/workflows"; printf 'name: ci\non: push\n' > "$pm_g/.github/workflows/ci.yml"
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_g" --max-files 5 >/dev/null 2>&1
  [ -f "$pm_g/docs/map/repo/_github.md" ] && grep -q '\[\[repo/_github|\.github\]\]' "$pm_g/docs/map/MAP.md" || bad "project-map build: the note of a folder named .github must be _github.md, linked from MAP.md under the folder's own name"
  find "$pm_g/docs/map" -name '.*.md' | grep -q . && bad "project-map build: a note name starts with a dot (Obsidian hides it)"
  # ---- 0.20.1: one case per fix of the review of 0.20.0 ----

  # c17 the freshness line changes no file (M-mod-03, D-docs-truth-3): a tracked file with a new change time and
  #     the same content leaves .git/index as it was and the map fresh. `git diff` took index.lock and wrote it again.
  pm_k="$pm/touch"; mkdir -p "$pm_k/src"; printf 'export const a = 1\n' > "$pm_k/src/a.ts"; printf '# T\n' > "$pm_k/README.md"
  pm_git "$pm_k" init -q && pm_git "$pm_k" add -A && pm_git "$pm_k" commit -qm init
  pm_run build "$pm_k" --out "$pm/touch-map" >/dev/null 2>&1
  touch -t 200001010000 "$pm_k/README.md"
  pm_x="$(cksum < "$pm_k/.git/index")"
  pm_run check "$pm_k" --out "$pm/touch-map" >/dev/null 2>&1; pm_rc=$?
  [ "$pm_rc" = 0 ] || bad "project-map check: exit $pm_rc after a tracked file was touched and not changed (wanted 0, fresh)"
  [ "$(cksum < "$pm_k/.git/index")" = "$pm_x" ] || bad "project-map check: .git/index was written again after a tracked file was touched (check must change no file)"
  (cd "$pm_k" && sh -c "$pm_line" sh .project-map-none "$pm_k" >/dev/null 2>&1)
  [ "$(cksum < "$pm_k/.git/index")" = "$pm_x" ] || bad "project-map: the freshness line wrote .git/index again after a tracked file was touched (the mod runs this line at every turn end)"
  printf '# T2\n' > "$pm_k/README.md"
  pm_run check "$pm_k" --out "$pm/touch-map" >/dev/null 2>&1; pm_rc=$?
  [ "$pm_rc" = 3 ] || bad "project-map check: exit $pm_rc after a tracked file changed (wanted 3: git diff-files -p must see the change)"
  #     The same in a repo with a submodule (B-1 of the check of the fix round): for one, `git diff-files -p` starts
  #     `git status` inside it, and that wrote the submodule's own index again after a touch. GIT_OPTIONAL_LOCKS=0
  #     in the line stops the write; a real change inside the submodule is still seen.
  pm_sm="$pm/sub-src"; pm_j="$pm/super"; mkdir -p "$pm_sm" "$pm_j"
  printf 'export const s = 1\n' > "$pm_sm/lib.ts"; printf 'export const a = 1\n' > "$pm_j/a.ts"
  pm_git "$pm_sm" init -q && pm_git "$pm_sm" add -A && pm_git "$pm_sm" commit -qm init
  pm_git "$pm_j" init -q && pm_git "$pm_j" -c protocol.file.allow=always submodule add -q "$pm_sm" sub; pm_git "$pm_j" add -A && pm_git "$pm_j" commit -qm init
  pm_si="$pm_j/.git/modules/sub/index"
  if [ -f "$pm_si" ] && [ -f "$pm_j/sub/lib.ts" ]; then
    pm_run build "$pm_j" --out "$pm/super-map" >/dev/null 2>&1
    touch -t 200001010000 "$pm_j/sub/lib.ts"
    pm_x="$(cksum < "$pm_si")"
    pm_run check "$pm_j" --out "$pm/super-map" >/dev/null 2>&1; pm_rc=$?
    [ "$pm_rc" = 0 ] || bad "project-map check: exit $pm_rc after a file of a submodule was touched and not changed (wanted 0, fresh)"
    [ "$(cksum < "$pm_si")" = "$pm_x" ] || bad "project-map check: the index of a submodule was written again after a file there was touched (check must change no file: GIT_OPTIONAL_LOCKS=0)"
    touch -t 200001020000 "$pm_j/sub/lib.ts"
    pm_x="$(cksum < "$pm_si")"
    (cd "$pm_j" && sh -c "$pm_line" sh .project-map-none "$pm_j" >/dev/null 2>&1)
    [ "$(cksum < "$pm_si")" = "$pm_x" ] || bad "project-map: the freshness line wrote the index of a submodule again after a file there was touched (the mod runs this line at every turn end)"
    printf 'export const s = 2\n' > "$pm_j/sub/lib.ts"
    pm_run check "$pm_j" --out "$pm/super-map" >/dev/null 2>&1; pm_rc=$?
    [ "$pm_rc" = 3 ] || bad "project-map check: exit $pm_rc after a file inside a submodule changed (wanted 3: the line must still see a dirty submodule)"
  else
    bad "project-map: the sample of case c17 has no submodule (git submodule add failed), so the submodule part tests nothing"
  fi

  # c18 a workspace of several repos that is itself not under git (T-tool-03): the roles of CLAUDE.md when
  #     AGENTS.md has no repos: block, the short form `role: ./path`, and with no profile at all a folder that
  #     holds a .git is listed by its own git, so that a file it ignores is never read
  pm_m="$pm/multi"
  for d in a b c; do
    mkdir -p "$pm_m/$d/be/src" "$pm_m/$d/be/.output" "$pm_m/$d/fe/src"
    for r in be fe; do
      printf '.output/\nlocal.ts\n' > "$pm_m/$d/$r/.gitignore"; printf 'export const x = 1\n' > "$pm_m/$d/$r/src/x.ts"
      pm_git "$pm_m/$d/$r" init -q
    done
    printf '// pm-ignored-bundle\nexport const junk = 1\n' > "$pm_m/$d/be/.output/server.ts"
    printf '// pm-ignored-local\nexport const mine = 1\n' > "$pm_m/$d/fe/local.ts"
  done
  printf '# notes for agents, no roles here\n' > "$pm_m/a/AGENTS.md"
  printf 'project: demo\nrepos:\n  backend: { path: be }\n  frontend: { path: fe }\n' > "$pm_m/a/CLAUDE.md"
  printf 'repos:\n  backend: ./be\n  frontend: "fe"   # the web app\n' > "$pm_m/b/AGENTS.md"
  for d in a b; do
    pm_out="$(GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_m/$d" 2>&1)"
    case "$pm_out" in "MAP ok: 2 repos, 4 areas, 4 files, "*) ;; *) bad "project-map build: the roles of $( [ "$d" = a ] && echo 'CLAUDE.md (AGENTS.md has no repos: block)' || echo 'the short form role: ./path' ) must be read: wanted 2 repos of 2 files each and no SKIP line, got: $pm_out" ;; esac
    [ -f "$pm_m/$d/docs/map/backend/src.md" ] && [ -f "$pm_m/$d/docs/map/frontend/src.md" ] || bad "project-map build: the notes of the roles backend and frontend are missing in workspace $d of case c18"
    [ "$(grep -c '"fingerprint": "git:' "$pm_m/$d/docs/map/map.json" 2>/dev/null)" = 2 ] || bad "project-map build: each role of workspace $d of case c18 is a git repo and must have a git fingerprint"
    grep -rq 'pm-ignored' "$pm_m/$d/docs/map" 2>/dev/null && bad "project-map build: a file that a role's own .gitignore names was read (workspace $d of case c18)"
  done
  pm_out="$(GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_m/c" 2>&1)"
  case "$pm_out" in "MAP ok: 1 repo, 2 areas, 4 files, "*) ;; *) bad "project-map build: with no profile, two repos below a folder not under git are one repo of 4 files (2 .gitignore, 2 sources; what each ignores left out), got: $pm_out" ;; esac
  grep -rq 'pm-ignored\|server\.ts\|local\.ts' "$pm_m/c/docs/map" 2>/dev/null && bad "project-map build: a file that a nested repo ignores was read or named (a folder that holds a .git is listed by its own git)"
  grep -q '`src/x.ts`' "$pm_m/c/docs/map/repo/be.md" 2>/dev/null || bad "project-map build: the files a nested repo does not ignore must be in the note of its folder"
  GIT_CEILING_DIRECTORIES="$pm" pm_run check "$pm_m/c" >/dev/null 2>&1 || bad "project-map check: stale right after the build of a folder that holds nested repos"
  printf 'export const n = 1\n' > "$pm_m/c/be/src/new.ts"
  GIT_CEILING_DIRECTORIES="$pm" pm_run check "$pm_m/c" >/dev/null 2>&1; pm_rc=$?
  [ "$pm_rc" = 3 ] || bad "project-map check: exit $pm_rc after a new file in a nested repo (wanted 3)"

  # c19 in a git repo an untracked dependency or build folder that .gitignore does not name yet is not mapped,
  #     as outside git; a tracked file in such a folder still is (T-tool-13)
  pm_d="$pm/deps"; mkdir -p "$pm_d/src" "$pm_d/node_modules/x" "$pm_d/dist" "$pm_d/vendor/lib"
  printf 'export const a = 1\n' > "$pm_d/src/a.ts"; printf 'module.exports = 1\n' > "$pm_d/node_modules/x/index.js"
  printf 'export const built = 1\n' > "$pm_d/dist/out.js"; printf 'package lib\n\nfunc Kept() {}\n' > "$pm_d/vendor/lib/l.go"
  pm_git "$pm_d" init -q && pm_git "$pm_d" add src && pm_git "$pm_d" add -f vendor && pm_git "$pm_d" commit -qm init
  pm_out="$(pm_run build "$pm_d" --out "$pm/deps-map" 2>&1)"
  case "$pm_out" in "MAP ok: 1 repo, 2 areas, 2 files, "*) ;; *) bad "project-map build: untracked node_modules and dist must be left out and a tracked vendor file kept (2 areas, 2 files), got: $pm_out" ;; esac
  [ -f "$pm/deps-map/repo/vendor.md" ] || bad "project-map build: a tracked file under vendor/ must still be mapped"
  pm_run check "$pm_d" --out "$pm/deps-map" >/dev/null 2>&1 || bad "project-map check: stale right after a build that left untracked dependency folders out"

  # c20 the number after a link counts files of the using area, once each (T-tool-06, D-docs-truth-4), and a
  #     folder path that names a split folder with no note of its own is not credited to the root files (T-tool-07)
  pm_u="$pm/count"; mkdir -p "$pm_u/lib" "$pm_u/app" "$pm_u/docs"
  for n in 1 2 3; do printf 'export const l%s = 1\n' "$n" > "$pm_u/lib/l$n.ts"; done
  for n in 1 2 3; do printf "import { l1 } from '../lib/l1'\nimport { l2 } from '../lib/l2'\nimport { l3 } from '../lib/l3'\nexport const s%s = 1\n" "$n" > "$pm_u/app/s$n.ts"; done
  printf 'export const s4 = 1\n' > "$pm_u/app/s4.ts"; printf '# Count\n' > "$pm_u/README.md"
  for u in orders stock; do mkdir -p "$pm_u/src/features/$u"; for n in 1 2 3; do printf 'export const %s%s = 1\n' "$u" "$n" > "$pm_u/src/features/$u/$n.ts"; done; done
  printf '# Guide\n\nThe units live in src/features/ and the orders are in src/features/orders/.\n' > "$pm_u/docs/guide.md"
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_u" --max-files 5 >/dev/null 2>&1
  awk '/^## Used by/ { on = 1; next } on' "$pm_u/docs/map/repo/lib.md" 2>/dev/null | grep -qx -- '- \[\[repo/app|app\]\] · 3 files' || bad "project-map build: three files of app that each import three files of lib are '3 files' under Used by, not 9 (the number counts files of the using area)"
  grep -qx -- '- \[\[repo/src/features/orders|src/features/orders\]\] · 1 file' "$pm_u/docs/map/repo/docs.md" 2>/dev/null || bad "project-map build: a folder path written in a doc (src/features/orders/) must give a Uses link to that area"
  grep -q '_root' "$pm_u/docs/map/repo/docs.md" 2>/dev/null && bad "project-map build: a folder path with no note of its own (src/features/) was credited to the root files"
  grep -q '^## Used by' "$pm_u/docs/map/repo/_root.md" 2>/dev/null && bad "project-map build: the root files are 'used by' an area that only named a folder"

  # c21 a path in a markdown link, a path in brackets and a folder whose name ends in a bracket give a link
  #     (D-docs-truth-5, T-tool-08)
  pm_b="$pm/brackets"; mkdir -p "$pm_b/src/[id]" "$pm_b/app/(shop)" "$pm_b/docs" "$pm_b/skills/alpha" "$pm_b/lib" "$pm_b/hooks"
  printf 'export default 1\n' > "$pm_b/src/[id]/page.tsx"; printf 'export default 2\n' > "$pm_b/app/(shop)/page.tsx"
  printf 'def main():\n    pass\n' > "$pm_b/lib/main.py"; printf '# Alpha\n' > "$pm_b/skills/alpha/SKILL.md"
  printf '# B\n\nRead [the guide](docs/guide.md) first. Routes: src/[id] and app/(shop).\n' > "$pm_b/README.md"
  printf '# Guide\n\nThe entry point (lib/main.py) starts it.\n' > "$pm_b/docs/guide.md"
  printf '#!/bin/sh\n# reads the rule (skills/alpha/SKILL.md section 4)\n' > "$pm_b/hooks/x.sh"
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_b" >/dev/null 2>&1
  grep -qx -- '- \[\[repo/docs|docs\]\] · 1 file' "$pm_b/docs/map/repo/_root.md" 2>/dev/null || bad "project-map build: the target of a markdown link ([the guide](docs/guide.md)) must give a Uses link"
  grep -qx -- '- \[\[repo/src|src\]\] · 1 file' "$pm_b/docs/map/repo/_root.md" 2>/dev/null || bad "project-map build: a folder path that ends in a bracket (src/[id]) must give a Uses link"
  grep -qx -- '- \[\[repo/app|app\]\] · 1 file' "$pm_b/docs/map/repo/_root.md" 2>/dev/null || bad "project-map build: a folder path that ends in a bracket (app/(shop)) must give a Uses link"
  grep -qx -- '- \[\[repo/lib|lib\]\] · 1 file' "$pm_b/docs/map/repo/docs.md" 2>/dev/null || bad "project-map build: a path written in brackets ((lib/main.py)) must give a Uses link"
  grep -qx -- '- \[\[repo/skills/alpha|skills/alpha\]\] · 1 file' "$pm_b/docs/map/repo/hooks.md" 2>/dev/null || bad "project-map build: a path after an opening bracket ((skills/alpha/SKILL.md section 4)) must give a Uses link"

  # c22 a line of a note is one line: a line break in a file name, a folder name or a JSON key starts no new
  #     line, so it cannot forge a heading or a link; a note name holds no control character (T-tool-09)
  pm_v="$pm/lines"; mkdir -p "$pm_v/a b" "$pm_v/cfg" "$pm_v/$(printf 'new\nline')"
  printf 'export const e = 1\n' > "$pm_v/a b/$(printf 'evil\n## Uses\n- [[pm-forged]].ts')"
  printf 'export const n = 1\n' > "$pm_v/$(printf 'new\nline')/n.ts"
  printf 'export const t = 1\n' > "$pm_v/a b/tick\`x\`.ts"
  printf '{"ok": 1, "k\\n## Used by\\n- [[pm-forged]]": 2}\n' > "$pm_v/cfg/keys.json"
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_v" >/dev/null 2>&1
  [ -f "$pm_v/docs/map/repo/new_line.md" ] || bad "project-map build: a folder whose name holds a line break must get a note name without one (new_line.md)"
  grep -rq '^## Uses\|^## Used by\|^- \[\[pm-forged' "$pm_v/docs/map/repo" 2>/dev/null && bad "project-map build: a line break in a file name or in a JSON key started a new line in a note (a forged heading or link)"
  grep -q '^- `evil ## Uses - \[\[pm-forged\]\]\.ts` · 1 line · e$' "$pm_v/docs/map/repo/a b.md" 2>/dev/null || bad "project-map build: a file whose name holds line breaks must be listed on one line"
  grep -q '^- `tick_x_\.ts` · ' "$pm_v/docs/map/repo/a b.md" 2>/dev/null || bad "project-map build: a backtick in a file name must not end the code span of its line"
  [ "$(grep -c '' "$pm_v/docs/map/MAP.md" 2>/dev/null)" = 13 ] || bad "project-map build: MAP.md of case c22 must have 13 lines (one per area; a line break in a folder name adds none)"
  GIT_CEILING_DIRECTORIES="$pm" pm_run check "$pm_v" >/dev/null 2>&1 || bad "project-map check: stale right after the build of names with line breaks"

  # c23 a top-level folder named _index keeps its note in a role of more than 150 areas, where the role's own
  #     index is <role>/_index.md (T-tool-10)
  pm_q="$pm/many"
  python3 -c "
import os, sys
for n in ['_index', 'm\n## pm-forged'] + ['m%d' % i for i in range(151)]:
    os.makedirs(os.path.join(sys.argv[1], n)); open(os.path.join(sys.argv[1], n, 'keep.ts' if n == '_index' else 'x.ts'), 'w').write('export const x = 1\n')
" "$pm_q"
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_q" --out "$pm/many-map" >/dev/null 2>&1
  [ "$(sed -n 5p "$pm/many-map/repo/_index.md" 2>/dev/null)" = '# repo: every area' ] || bad "project-map build: the sample of case c23 has no role index (repo/_index.md), so the case tests nothing"
  # the one-line rule of c22 also holds in the role's own index (a folder whose name holds a line break)
  grep -rq '^## pm-forged' "$pm/many-map" 2>/dev/null && bad "project-map build: a line break in a folder name started a new line in the role's index or in MAP.md (a forged heading)"
  grep -q 'keep\.ts' "$pm/many-map/repo/_index~2.md" 2>/dev/null || bad "project-map build: the note of a folder named _index was overwritten by the role's index (it must be _index~2.md)"

  # c24 a name of 253 letters gives a note (the name is cut, so it fits a file name), and a write that fails
  #     part-way ends with exit 5 and one line, not with a stack trace and exit 1 (T-tool-11)
  pm_z="$pm/long"; pm_long="$(printf 'z%.0s' 1 2 3 4 5 6 7 8 9 10 11)"; pm_long="$pm_long$pm_long$pm_long$pm_long$pm_long$pm_long$pm_long$pm_long$pm_long$pm_long$pm_long$pm_long$pm_long$pm_long$pm_long$pm_long$pm_long$pm_long$pm_long$pm_long$pm_long$pm_long$pm_long"
  mkdir -p "$pm_z/$pm_long" "$pm_z/src"; printf 'export const z = 1\n' > "$pm_z/$pm_long/z.ts"; printf 'export const a = 1\n' > "$pm_z/src/a.ts"
  pm_out="$(GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_z" 2>&1)"; pm_rc=$?
  [ "$pm_rc" = 0 ] || bad "project-map build: exit $pm_rc for a folder name of ${#pm_long} letters (wanted 0: the note name is cut to 60 letters): $(printf '%s' "$pm_out" | head -3 | cut -c1-200)"
  GIT_CEILING_DIRECTORIES="$pm" pm_run check "$pm_z" >/dev/null 2>&1 || bad "project-map check: stale right after the build of a folder with a very long name"
  pm_f="$pm/fail"; mkdir -p "$pm_f/api"; printf 'export const a = 1\n' > "$pm_f/api/a.ts"
  printf 'repos:\n  %s: { path: api }\n' "$pm_long$pm_long" > "$pm_f/AGENTS.md"
  pm_out="$(GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_f" 2>&1)"; pm_rc=$?
  [ "$pm_rc" = 5 ] || bad "project-map build: exit $pm_rc when a note cannot be written (a role name too long for a folder; wanted 5)"
  case "$pm_out" in "failed while writing "*"The map is incomplete: fix the cause and build again.") ;; *) bad "project-map build: a write that fails must end with one line that starts 'failed while writing', got: $(printf '%s' "$pm_out" | head -3 | cut -c1-200)" ;; esac

  # c25 an empty file was read and has no line: it is not 'not read' (T-tool-15)
  pm_y2="$pm/empty"; mkdir -p "$pm_y2/lib"; : > "$pm_y2/lib/empty.ts"; printf 'export const a = 1\n' > "$pm_y2/lib/a.ts"
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_y2" >/dev/null 2>&1
  grep -qx -- '- `empty\.ts` · 0 lines' "$pm_y2/docs/map/repo/lib.md" 2>/dev/null || bad "project-map build: an empty file must be listed with '0 lines', not as 'not read'"

  # c26 every name of the list in SECURITY.md is named and never read (D-sec), at any depth and in any letter case
  pm_r="$pm/names"; mkdir -p "$pm_r/deep/er"
  for n in .env .env.local .env-prod x.env .envrc .npmrc .yarnrc .yarnrc.yml .netrc .pypirc .curlrc .wgetrc .pgpass .git-credentials .htpasswd id_rsa id_dsa.pub id_ecdsa id_ed25519.bak a.pem a.key a.p12 a.pfx a.jks a.keystore B.PEM Prod.ENV ID_RSA.old; do
    printf '# pm-never-read %s\n' "$n" > "$pm_r/deep/er/$n"
  done
  printf '# pm-is-read\nexport A=1\n' > "$pm_r/deep/er/environment.sh"
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_r" >/dev/null 2>&1
  pm_out="$(grep -rh 'pm-never-read' "$pm_r/docs/map" 2>/dev/null | cut -c1-80 | tr '\n' ' ')"
  [ -z "$pm_out" ] || bad "project-map build: a file whose name says it holds a login or a key was read: $pm_out"
  [ "$(grep -c 'tokens, not read$' "$pm_r/docs/map/repo/deep.md" 2>/dev/null)" = "$(find "$pm_r/deep/er" -type f ! -name environment.sh | wc -l | tr -d ' ')" ] || bad "project-map build: each file of the list of case c26 must be named in its note as not read"
  grep -q 'pm-is-read' "$pm_r/docs/map/repo/deep.md" 2>/dev/null || bad "project-map build: the first comment of a code file (environment.sh) must still be in its note"

  # c27 a script name of a package.json is kept only when it has the shape of a name, as other JSON keys are
  #     (B-2, C-text-01 of the check of the fix round): a command line written as a key does not reach a note
  pm_pk="$pm/scripts"; mkdir -p "$pm_pk"
  printf '{"name": "pm-pkg", "scripts": {"build": "x", "test:unit": "y", "deploy --token=pm-secret-script": "z"}}\n' > "$pm_pk/package.json"
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_pk" >/dev/null 2>&1
  grep -rq 'pm-secret-script' "$pm_pk/docs/map" 2>/dev/null && bad "project-map build: a script name of package.json that does not have the shape of a name is in the map"
  grep -qx -- '- `package\.json` · 1 line — package pm-pkg · script build, script test:unit' "$pm_pk/docs/map/repo/_root.md" 2>/dev/null || bad "project-map build: the name of a package.json and its script names with the shape of a name (build, test:unit) must be in the note"
fi
rm -rf "$pm"
