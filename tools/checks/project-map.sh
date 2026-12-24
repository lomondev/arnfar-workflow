# shellcheck shell=bash
# project-map (0.20.0): tools/project-map.mjs on sample workspaces, the line it shares with the work-tracker mod,
# and the text of the skill project-map and of context.md that relies on what the tool does.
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
  grep -q '^- \[\[solo/src|src\]\] · 1 file$' "$pm_s/docs/map/solo/skills/alpha.md" 2>/dev/null || bad "project-map build: a path written in a doc (src/main.py) must give a Uses link"
  grep -q 'main, Thing' "$pm_s/docs/map/solo/src.md" 2>/dev/null || bad "project-map build: the def and class names of a Python file must be in its note"
  pm_git "$pm_s" add -A; pm_git "$pm_s" commit -qm map
  pm_run check "$pm_s" >/dev/null 2>&1 || bad "project-map check: committing the vault made the map stale"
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
  rm -f "$pm_o/docs/map/MAP.md"; ln -s "$pm/elsewhere" "$pm_o/docs/map/own"
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_o" >/dev/null 2>&1; pm_rc=$?
  [ "$pm_rc" = 1 ] && [ "$(ls "$pm/elsewhere")" = 'victim.md' ] || bad "project-map build: wrote notes through a link named as a role folder (exit $pm_rc, wanted 1)"
  rm -f "$pm_o/docs/map/own"; printf '# my own index\n' > "$pm_o/docs/map/MAP.md"
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_o" >/dev/null 2>&1; pm_rc=$?
  [ "$pm_rc" = 1 ] && [ "$(cat "$pm_o/docs/map/MAP.md")" = '# my own index' ] || bad "project-map build: replaced a MAP.md it did not write (exit $pm_rc, wanted 1)"
  rm -rf "$pm_o/docs/map"; ln -s "$pm/elsewhere" "$pm_o/docs/map"
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_o" >/dev/null 2>&1; pm_rc=$?
  [ "$pm_rc" = 1 ] && [ "$(ls "$pm/elsewhere")" = 'victim.md' ] || bad "project-map build: wrote into a docs/map that is a link (exit $pm_rc, wanted 1)"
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
  [ -f "$pm_c/docs/map/case/src/features/Orders.md" ] || bad "project-map build: the sample of the rename case has no note for src/features/Orders, so the case tests nothing"
  mv "$pm_c/src/features/Orders" "$pm_c/src/features/tmp-orders" && mv "$pm_c/src/features/tmp-orders" "$pm_c/src/features/orders"
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_c" --max-files 5 >/dev/null 2>&1
  find "$pm_c/docs/map/case/src/features" -maxdepth 1 -name 'orders.md' 2>/dev/null | grep -q . || bad "project-map build: after a folder was renamed in case only (Orders to orders) its note is missing"
  find "$pm_c/docs/map/case/src/features" -maxdepth 1 -name 'Orders.md' 2>/dev/null | grep -q . && bad "project-map build: the note of the old name (Orders.md) was left behind"
  GIT_CEILING_DIRECTORIES="$pm" pm_run check "$pm_c" >/dev/null 2>&1 || bad "project-map check: stale right after the build that followed a rename"
  rm -f "$pm_c/docs/map/case/src/features/users.md"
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
  pm_n="$pm_g/docs/map/go/cmd/app.md"
  grep -q '^- \[\[go/internal/orders|internal/orders\]\] · 1 file$' "$pm_n" 2>/dev/null || bad "project-map build: a Go import of internal/orders must give a Uses link to that area"
  grep -q 'internal/orders/api' "$pm_n" 2>/dev/null && bad "project-map build: a Go import of internal/orders was linked to the folder below it (internal/orders/api)"
  grep -q '^- \[\[go/internal/store|internal/store\]\] · 1 file$' "$pm_g/docs/map/go/internal/orders.md" 2>/dev/null || bad "project-map build: a Go import inside the module must give a Uses link (internal/orders uses internal/store)"

  # c16 a folder whose name starts with a dot gets a note Obsidian shows (it hides names with a leading dot)
  mkdir -p "$pm_g/.github/workflows"; printf 'name: ci\non: push\n' > "$pm_g/.github/workflows/ci.yml"
  GIT_CEILING_DIRECTORIES="$pm" pm_run build "$pm_g" --max-files 5 >/dev/null 2>&1
  [ -f "$pm_g/docs/map/go/_github.md" ] && grep -q '\[\[go/_github|\.github\]\]' "$pm_g/docs/map/MAP.md" || bad "project-map build: the note of a folder named .github must be _github.md, linked from MAP.md under the folder's own name"
  find "$pm_g/docs/map" -name '.*.md' | grep -q . && bad "project-map build: a note name starts with a dot (Obsidian hides it)"
fi
rm -rf "$pm"
