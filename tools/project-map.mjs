#!/usr/bin/env node
// project-map.mjs: writes a map of a workspace as an Obsidian vault (markdown notes with wikilinks)
// plus map.json for tools. An agent reads MAP.md, then one area note, then only the files it names.
//
//   node project-map.mjs build [<workspace>, default: the current folder] [--out <dir>] [--max-files <n>] [--no-obsidian]
//   node project-map.mjs check [<workspace>, default: the current folder] [--out <dir>]
//
// build: exit 0; exit 1 when it refuses to write (a link in the out folder, a file there that it did not
// write), and then nothing was written; exit 5 when a write failed part-way (the map is incomplete).
// check: exit 0 fresh, 3 stale, 4 no map; exit 1 when the out folder is a link. Usage error: exit 2.
// A relative --out is taken from the workspace, not from the folder the command runs in.
// Reads files, runs git, writes only inside the out folder (default <workspace>/docs/map). No network.
// Node 18+ or Bun. No dependency.
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import fs from 'node:fs'
import path from 'node:path'

const VERSION = 1
const MARK = 'generated-by: project-map'
const NO_EXCLUDE = '.project-map-none'
const MAX_READ = 400_000
const MAX_LISTED = 60
const SPLIT_INDEX_AT = 150

// Git runs in folders that a file of the workspace names (a role of AGENTS.md, a repo of map.json). A cloned
// repo can hold a plain folder laid out as a bare repository, whose config names a command for git to start:
// with these two settings git does not take such a folder for a repository and starts no file-system monitor.
const GIT_ENV = {
  GIT_CONFIG_COUNT: '2',
  GIT_CONFIG_KEY_0: 'safe.bareRepository',
  GIT_CONFIG_VALUE_0: 'explicit',
  GIT_CONFIG_KEY_1: 'core.fsmonitor',
  GIT_CONFIG_VALUE_1: 'false',
}

// The freshness test of a git repo, run in the repo's folder. The work-tracker mod runs the same line: keep
// the two equal. `$1` is the folder left out (the vault), `$2` the workspace: a folder that, with links
// followed, lies outside the workspace is not tested (exit 9), and neither is one that is no work tree.
// The diff is `git diff-files -p`, not `git diff`: `git diff` rewrites `.git/index` (it takes index.lock to
// refresh the stat data) when a tracked file was touched and not changed, and this line must change no file.
// GIT_OPTIONAL_LOCKS=0 holds the same for a submodule: for one, `git diff-files -p` starts `git status` inside
// it, and that would write the submodule's index again after a touch.
const FINGERPRINT_SH =
  'r=$(cd "$2" && pwd -P) || exit 9; case "$(pwd -P)/" in "$r"/*) ;; *) exit 9 ;; esac; export GIT_CONFIG_COUNT=2 GIT_CONFIG_KEY_0=safe.bareRepository GIT_CONFIG_VALUE_0=explicit GIT_CONFIG_KEY_1=core.fsmonitor GIT_CONFIG_VALUE_1=false GIT_OPTIONAL_LOCKS=0; git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 9; { git ls-files -s -- . ":(exclude)$1"; echo ---; git diff-files -p --no-ext-diff --no-textconv -- . ":(exclude)$1"; echo ---; git ls-files -o --exclude-standard -- . ":(exclude)$1"; } | git hash-object --stdin'

const ASSET_EXT = new Set(
  'png jpg jpeg gif webp avif ico icns bmp tiff svg pdf zip gz tgz bz2 xz 7z rar jar war woff woff2 ttf otf eot mp3 mp4 mov avi mkv wav ogg webm flac exe dll so dylib a o class pyc wasm bin dat db sqlite sqlite3 lockb psd ai sketch fig heic'.split(' '),
)
const SKIP_NAMES = new Set([
  '.DS_Store', 'package-lock.json', 'bun.lock', 'bun.lockb', 'yarn.lock', 'pnpm-lock.yaml', 'Cargo.lock', 'go.sum', 'poetry.lock', 'composer.lock', 'Gemfile.lock', 'uv.lock',
])
const SKIP_DIRS = new Set([
  'node_modules', '.git', 'dist', 'build', '.next', 'out', 'target', 'vendor', '.turbo', '.cache', 'coverage', '.venv', 'venv', '__pycache__', '.expo', '.idea', '.vscode', '.obsidian',
])
// A folder with one of these names holds one unit per child folder: each child is an area of its own.
const UNIT_DIRS = new Set(['features', 'modules', 'skills', 'packages', 'apps', 'services', 'domains', 'mods', 'plugins', 'crates', 'cmd', 'internal', 'pkg'])
const JS_EXT = new Set(['ts', 'tsx', 'js', 'jsx', 'mjs', 'cjs', 'mts', 'cts', 'vue', 'svelte', 'astro'])
const CODE_EXT = new Set([...JS_EXT, 'go', 'rs', 'py', 'sql', 'sh', 'bash', 'zsh'])
const JS_TRY = ['', '.ts', '.tsx', '.js', '.jsx', '.mjs', '.cjs', '.mts', '.cts', '.d.ts', '.vue', '.svelte', '/index.ts', '/index.tsx', '/index.js', '/index.jsx', '/index.mjs']
const ROLE_COLORS = [0x4f8ef7, 0x2fb67c, 0xe5a50a, 0xd9534f, 0x9b59b6, 0x1abc9c, 0xe67e22, 0x7f8c8d]

const die = (code, msg) => {
  process.stderr.write(`${msg}\n`)
  process.exit(code)
}
const posix = p => p.split(path.sep).join('/')
const clip = (s, n) => (s.length <= n ? s : `${s.slice(0, n - 1).trimEnd()}…`)
const fmtTok = n => (n >= 1_000_000 ? `${(n / 1_000_000).toFixed(1)}M` : n >= 1000 ? `${(n / 1000).toFixed(n >= 10_000 ? 0 : 1)}k` : String(n))
// A note name: no character a wikilink or a file name cannot hold, and no leading dot (Obsidian hides those).
// At most 60 letters: a name plus `.md` must fit the 255 bytes a file name can have, also in Lao or Thai.
const safeSeg = s => [...s.replace(/[\[\]#^|:\\*?"<>\x00-\x1f\x7f]/g, '_').replace(/^\./, '_')].slice(0, 60).join('')
// A line of a note is one line: a name read from a file or a folder cannot start a new one (a heading, a link).
const oneLine = s => s.replace(/[\x00-\x1f\x7f\u2028\u2029]/g, ' ')
const plain = s => s.replace(/[^\x20-\x7e]/g, '?')
const lstat = p => {
  try {
    return fs.lstatSync(p)
  } catch {
    return null
  }
}
const isWithin = (dir, p) => p === dir || p.startsWith(dir + path.sep)
const safeRole = s => s.replace(/[^\w-]/g, '-').replace(/^-+|-+$/g, '') || 'repo'
const uniq = list => [...new Set(list)]
const count = (n, word) => `${n} ${word}${n === 1 ? '' : 's'}`

function parseArgs(argv) {
  const [cmd, ...rest] = argv
  if (cmd !== 'build' && cmd !== 'check') die(2, 'usage: project-map.mjs build|check [<workspace>, default: the current folder] [--out <dir, relative to the workspace>] [--max-files <n>] [--no-obsidian]')
  const o = { cmd, ws: null, out: null, maxFiles: 40, obsidian: true }
  for (let i = 0; i < rest.length; i++) {
    const a = rest[i]
    if (a === '--out' || a === '--max-files') {
      const v = rest[++i]
      if (v === undefined || v.startsWith('--')) die(2, `${a} needs a value`)
      if (a === '--out') o.out = v
      else {
        o.maxFiles = Number(v)
        if (!Number.isInteger(o.maxFiles) || o.maxFiles < 5) die(2, '--max-files needs a whole number of 5 or more')
      }
    } else if (a === '--no-obsidian') o.obsidian = false
    else if (a.startsWith('--')) die(2, `unknown option ${a}`)
    else if (o.ws === null) o.ws = a
    else die(2, `unexpected argument ${a}`)
  }
  if (o.ws === null) o.ws = '.'
  if (!fs.existsSync(o.ws) || !fs.statSync(o.ws).isDirectory()) die(2, `not a folder: ${o.ws}`)
  o.ws = fs.realpathSync(o.ws)
  o.out = resolveOut(o.ws, o.out ?? 'docs/map')
  if (isWithin(o.out, o.ws)) die(2, '--out must be a folder of its own: not the workspace, and not a folder above it')
  return o
}

/**
 * The out folder as a real path. Inside the workspace no part of it may be a link (a repo can carry a
 * `docs/map` that points anywhere); a folder elsewhere is the caller's choice, and links above it are followed.
 */
function resolveOut(ws, given) {
  let lex = path.resolve(ws, given)
  if (!isWithin(ws, lex)) {
    const tail = []
    let head = lex
    while (!fs.existsSync(head) && path.dirname(head) !== head) {
      tail.unshift(path.basename(head))
      head = path.dirname(head)
    }
    lex = path.join(fs.realpathSync(head), ...tail)
    if (!isWithin(ws, lex)) return lex
  }
  let cur = ws
  for (const part of path.relative(ws, lex).split(path.sep).filter(Boolean)) {
    cur = path.join(cur, part)
    const st = lstat(cur)
    if (st === null) break
    if (st.isSymbolicLink()) die(1, `refused: ${cur} is a link, and the map is written into a real folder only. Nothing was written.`)
    if (!st.isDirectory()) die(1, `refused: ${cur} is not a folder. Nothing was written.`)
  }
  return lex
}

const unquote = s => s.replace(/^(["'])(.*)\1$/, '$2').trim()

/** A line of AGENTS.md without its `# comment` (a `#` inside quotes stays). */
function stripComment(l) {
  let quote = null
  for (let i = 0; i < l.length; i++) {
    const c = l[i]
    if (quote !== null) {
      if (c === quote) quote = null
    } else if (c === '"' || c === "'") quote = c
    else if (c === '#' && (i === 0 || /\s/.test(l[i - 1]))) return l.slice(0, i)
  }
  return l
}

/**
 * The roles of the profile (`repos:` in AGENTS.md, or in CLAUDE.md when AGENTS.md has no such block: the
 * hooks pick the file the same way), else the workspace as one repo. A role is left out, with a note that
 * says why, when its line cannot be read, when it has no path, and when its folder is missing or lies
 * outside the workspace (links followed).
 */
function readRepos(ws) {
  const found = []
  const notes = []
  const file = ['AGENTS.md', 'CLAUDE.md'].map(n => path.join(ws, n)).find(p => {
    try {
      return /^repos:/m.test(fs.readFileSync(p, 'utf8'))
    } catch {
      return false
    }
  })
  if (file !== undefined) {
    const lines = fs.readFileSync(file, 'utf8').split(/\r?\n/).map(l => stripComment(l).trimEnd())
    let i = lines.findIndex(l => l === 'repos:')
    if (i >= 0) {
      let role = null
      let indent = -1
      const close = () => {
        if (role !== null) notes.push(`${role}: no path`)
        role = null
      }
      for (i++; i < lines.length; i++) {
        const l = lines[i]
        if (l === '') continue
        if (/^\S/.test(l)) break
        const depth = l.length - l.trimStart().length
        if (indent < 0) indent = depth
        if (depth > indent) {
          const m = l.match(/^\s+path:\s*(.+)$/)
          if (m && role !== null) {
            found.push({ role, path: unquote(m[1].trim()) })
            role = null
          }
          continue
        }
        close()
        let m = l.match(/^\s+([A-Za-z][\w-]*):\s*\{(.*)\}$/)
        if (m) {
          const p = m[2].match(/(?:^|,)\s*path:\s*("[^"]*"|'[^']*'|[^,}]+)/)
          if (p) found.push({ role: m[1], path: unquote(p[1].trim()) })
          else notes.push(`${m[1]}: no path`)
          continue
        }
        // the short form `backend: ./api` (hooks/work-board-start.sh reads it too)
        m = l.match(/^\s+([A-Za-z][\w-]*):\s+([^\s{}[\]|>&*!][^{}]*)$/)
        if (m) {
          found.push({ role: m[1], path: unquote(m[2].trim()) })
          continue
        }
        m = l.match(/^\s+([A-Za-z][\w-]*):$/)
        if (m) role = m[1]
        else notes.push(`a line under repos: was not read: ${clip(l.trim(), 60)}`)
      }
      close()
    }
  }
  const repos = []
  const seen = new Set()
  for (const r of found) {
    const lex = path.resolve(ws, r.path)
    if (!isWithin(ws, lex)) {
      notes.push(`${r.role}: the path ${r.path} leaves the workspace`)
      continue
    }
    let abs = null
    try {
      abs = fs.realpathSync(lex)
    } catch {
      abs = null
    }
    if (abs === null || !fs.statSync(abs).isDirectory()) {
      notes.push(`${r.role}: no folder ${r.path}`)
      continue
    }
    if (!isWithin(ws, abs)) {
      notes.push(`${r.role}: ${r.path} is a link to a folder outside the workspace`)
      continue
    }
    const role = safeRole(r.role)
    if (seen.has(role)) {
      notes.push(`${r.role}: named twice, the first one is used`)
      continue
    }
    seen.add(role)
    repos.push({ role, path: posix(path.relative(ws, lex)) || '.', abs })
  }
  // No role: one repo under a fixed name. The folder's own name differs between a clone, a worktree and CI,
  // and a map that is committed would be stale, and rewritten whole, in each of them.
  if (repos.length === 0) repos.push({ role: 'repo', path: '.', abs: ws })
  return { repos, notes: notes.map(plain) }
}

function git(cwd, args) {
  try {
    return execFileSync('git', ['-C', cwd, ...args], {
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'ignore'],
      maxBuffer: 256 * 1024 * 1024,
      env: { ...process.env, ...GIT_ENV },
    })
  } catch {
    return null
  }
}

/**
 * The files git lists in a work tree: every tracked file, and each untracked file that git does not ignore
 * and that lies in no dependency, build or cache folder (a `node_modules` that .gitignore does not name yet
 * is left out, as it is in a folder not under git). Null when git gives no list.
 */
function gitFiles(dir) {
  const tracked = git(dir, ['ls-files', '-z'])
  const other = git(dir, ['ls-files', '-o', '--exclude-standard', '-z'])
  if (tracked === null || other === null) return null
  return [...tracked.split('\0'), ...other.split('\0').filter(f => !f.split('/').slice(0, -1).some(d => SKIP_DIRS.has(d)))].filter(Boolean)
}

function walk(root) {
  const out = []
  const stack = ['']
  while (stack.length > 0) {
    const rel = stack.pop()
    // A repository below a walked folder is listed by its own git: what it ignores is never read.
    if (rel !== '' && lstat(path.join(root, rel, '.git')) !== null) {
      const list = gitFiles(path.join(root, rel))
      if (list !== null) {
        for (const f of list) out.push(`${rel}/${f}`)
        continue
      }
    }
    let entries
    try {
      entries = fs.readdirSync(path.join(root, rel), { withFileTypes: true })
    } catch {
      continue
    }
    for (const e of entries) {
      const child = rel === '' ? e.name : `${rel}/${e.name}`
      if (e.isDirectory()) {
        if (!SKIP_DIRS.has(e.name)) stack.push(child)
      } else if (e.isFile()) out.push(child)
    }
  }
  return out
}

/** Folder to exclude from a repo's listing and fingerprint: the out folder when it lies inside the repo. */
function excludeOf(repoAbs, outAbs) {
  if (outAbs === repoAbs) return NO_EXCLUDE
  return outAbs.startsWith(repoAbs + path.sep) ? posix(path.relative(repoAbs, outAbs)) : NO_EXCLUDE
}

const gitUse = new Map()

/**
 * Whether git lists the files of a folder: it is in a work tree, and git does not ignore all of it. A role
 * folder that the repo above it ignores (and that has no .git of its own) is listed and tested without git.
 */
function usesGit(repoAbs) {
  if (!gitUse.has(repoAbs)) {
    let yes = (git(repoAbs, ['rev-parse', '--is-inside-work-tree']) ?? '').trim() === 'true'
    if (yes && git(repoAbs, ['ls-files', '-co', '--exclude-standard', '-z', '--', '.']) === '' && walk(repoAbs).length > 0) yes = false
    gitUse.set(repoAbs, yes)
  }
  return gitUse.get(repoAbs)
}

function fingerprint(ws, repoAbs, exclude, files) {
  if (usesGit(repoAbs)) {
    try {
      const h = execFileSync('sh', ['-c', FINGERPRINT_SH, 'sh', exclude, ws], { cwd: repoAbs, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'], maxBuffer: 16 * 1024 * 1024 }).trim()
      if (/^[0-9a-f]{40,64}$/.test(h)) return `git:${h}`
    } catch {
      // fall through to the stat fingerprint
    }
  }
  // Not a git repo: names, sizes and change times. Only this tool can test it.
  const h = createHash('sha1')
  for (const f of files ?? listFiles(repoAbs, exclude)) {
    try {
      const st = fs.lstatSync(path.join(repoAbs, f))
      h.update(`${f}\0${st.size}\0${Math.floor(st.mtimeMs)}\n`)
    } catch {
      h.update(`${f}\0gone\n`)
    }
  }
  return `stat:${h.digest('hex')}`
}

function listFiles(repoAbs, exclude) {
  const list = (usesGit(repoAbs) ? gitFiles(repoAbs) : null) ?? walk(repoAbs)
  const pre = exclude === NO_EXCLUDE ? null : `${exclude}/`
  return uniq(list)
    .filter(f => (pre === null || !f.startsWith(pre)) && !SKIP_NAMES.has(path.posix.basename(f)) && !f.split('/').includes('.obsidian'))
    .sort()
}

const extOf = f => {
  const b = path.posix.basename(f)
  const i = b.lastIndexOf('.')
  return i <= 0 ? '' : b.slice(i + 1).toLowerCase()
}

// Files that hold a login, a token or a key by convention, by base name at any depth: named in a note, never
// read. SECURITY.md and the skill give this list: change the three together.
const SECRET_NAME =
  /(^|\/)(\.env([.-][^/]*)?|[^/]*\.env|\.envrc|\.npmrc|\.yarnrc(\.yml)?|\.netrc|\.pypirc|\.curlrc|\.wgetrc|\.pgpass|\.git-credentials|\.htpasswd|id_(rsa|dsa|ecdsa|ed25519)[^/]*|[^/]*\.(pem|key|p12|pfx|jks|keystore))$/i

const NOISE_COMMENT = /^(shellcheck|eslint|@ts-|prettier|biome|istanbul|vim:|-\*-|!|\/ <reference|type:|pragma|go:build|\+build|copyright|spdx|license)/i

function leadComment(content) {
  const lines = content.split(/\r?\n/, 12)
  for (const raw of lines) {
    const l = raw.trim()
    if (l === '' || l.startsWith('#!') || l === '/**' || l === '/*' || l === '"""' || l === "'''") continue
    const m = l.match(/^(?:\/\/+|#+|\*|\/\*+|--|;;)\s*(.*?)\s*(?:\*\/)?$/)
    if (!m) return null
    const text = m[1].trim()
    if (text === '' || NOISE_COMMENT.test(text)) continue
    return text
  }
  return null
}

function mdInfo(content) {
  let desc = null
  let body = content
  const fm = content.match(/^---\r?\n([\s\S]*?)\r?\n---\r?\n?/)
  if (fm) {
    body = content.slice(fm[0].length)
    const lines = fm[1].split(/\r?\n/)
    const i = lines.findIndex(l => /^description:/.test(l))
    if (i >= 0) {
      let v = lines[i].replace(/^description:\s*/, '')
      if (/^[>|][+-]?\s*$/.test(v) || v === '') {
        const more = []
        for (let j = i + 1; j < lines.length && /^\s+\S/.test(lines[j]); j++) more.push(lines[j].trim())
        v = more.join(' ')
      }
      desc = unquote(v.trim()) || null
    }
  }
  const heads = []
  let title = null
  let inFence = false
  for (const l of body.split(/\r?\n/)) {
    if (/^\s*(```|~~~)/.test(l)) inFence = !inFence
    if (inFence) continue
    const m = l.match(/^(#{1,2})\s+(.+?)\s*#*$/)
    if (!m) continue
    if (m[1] === '#' && title === null) title = m[2]
    else if (m[1] === '##') heads.push(m[2])
  }
  return { desc: desc ?? title, symbols: heads }
}

const all = (content, re, pick) => {
  const out = []
  for (const m of content.matchAll(re)) {
    const v = pick(m)
    if (v) out.push(v)
  }
  return out
}

/**
 * What a file holds, read with patterns: the names it declares and, for a code file, its first comment line
 * (copied as text). Not a value on purpose: a route loses its query string and a JSON key that has not the
 * shape of a name is left out.
 */
function outline(rel, ext, content) {
  const base = path.posix.basename(rel)
  if (ext === 'md' || ext === 'mdx') return mdInfo(content)
  let symbols = []
  // A first comment is taken from code files only: in a config file the same shape can be a setting (the token
  // line of an .npmrc starts with //) or a setting that was commented out.
  let desc = CODE_EXT.has(ext) ? leadComment(content) : null
  if (JS_EXT.has(ext)) {
    symbols = [
      ...all(content, /\.(get|post|put|patch|delete)\(\s*['"`](\/[^'"`\s]*)['"`]/g, m => `${m[1].toUpperCase()} ${m[2].split('?')[0]}`),
      ...all(content, /\b(?:pg|mysql|sqlite)Table\(\s*['"]([^'"]+)['"]/g, m => `table ${m[1]}`),
      ...all(
        content,
        /^export\s+(default\s+)?(?:declare\s+)?(?:abstract\s+)?(?:async\s+)?(?:function\*?|class|const|let|var|type|interface|enum)\s+([A-Za-z_$][\w$]*)/gm,
        m => m[2],
      ),
    ]
    if (symbols.length === 0 && /^export\s+default\b/m.test(content)) symbols.push('default')
  } else if (ext === 'go') {
    symbols = [...all(content, /^func\s+(?:\([^)]*\)\s*)?([A-Z]\w*)/gm, m => m[1]), ...all(content, /^type\s+([A-Z]\w*)/gm, m => m[1])]
  } else if (ext === 'rs') {
    symbols = all(content, /^\s*pub(?:\([^)]*\))?\s+(?:async\s+)?(?:unsafe\s+)?(?:fn|struct|enum|trait|type|const|static|mod)\s+([A-Za-z_]\w*)/gm, m => m[1])
  } else if (ext === 'py') {
    symbols = all(content, /^(?:async\s+)?(?:def|class)\s+([A-Za-z]\w*)/gm, m => m[1])
  } else if (ext === 'sql') {
    symbols = all(content, /create\s+table\s+(?:if\s+not\s+exists\s+)?["`]?([\w.]+)/gi, m => `table ${m[1]}`)
  } else if (ext === 'sh' || ext === 'bash' || ext === 'zsh') {
    symbols = all(content, /^([A-Za-z_][\w-]*)\s*\(\)\s*\{/gm, m => `${m[1]}()`)
  } else if (ext === 'json') {
    desc = null
    if (content.length <= 60_000) {
      try {
        const j = JSON.parse(content)
        if (j && typeof j === 'object' && !Array.isArray(j)) {
          if (base === 'package.json') {
            desc = typeof j.name === 'string' ? `package ${j.name}` : null
            // A script name is a key like any other: one that does not have the shape of a name is left out.
            symbols = Object.keys(j.scripts ?? {}).filter(k => /^[A-Za-z_$][\w$.:-]{0,40}$/.test(k)).map(k => `script ${k}`)
          } else symbols = Object.keys(j).filter(k => /^[A-Za-z_$][\w$.-]{0,40}$/.test(k)) // an e-mail or a phone number as a key is data
        }
      } catch {
        // not JSON: listed by name only
      }
    }
  } else if (ext === 'yml' || ext === 'yaml' || ext === 'toml') {
    symbols = all(content, /^\[?([A-Za-z_][\w.-]*)\]?\s*[:=\]]/gm, m => m[1])
  }
  return { desc, symbols: uniq(symbols) }
}

/** Import specifiers of a source file, as written. */
function importsOf(ext, content) {
  if (JS_EXT.has(ext)) {
    return all(
      content,
      // The gap before `from` is bounded: unbounded, each `export` of a file with no quote after it is scanned to the file's end.
      /(?:import|export)\s[^'"`;]{0,3000}?from\s*['"]([^'"]+)['"]|import\s*['"]([^'"]+)['"]|(?:require|import)\(\s*['"]([^'"]+)['"]\s*\)/g,
      m => m[1] ?? m[2] ?? m[3],
    )
  }
  if (ext === 'go') {
    const out = []
    for (const m of content.matchAll(/^import\s*(?:\(([\s\S]*?)\)|(?:\w+\s+)?"([^"]+)")/gm)) {
      if (m[2]) out.push(m[2])
      else for (const s of (m[1] ?? '').matchAll(/"([^"]+)"/g)) out.push(s[1])
    }
    return out
  }
  if (ext === 'rs') return [...all(content, /^\s*(?:pub\s+)?use\s+crate::([\w:]+)/gm, m => `crate::${m[1]}`), ...all(content, /^\s*(?:pub\s+)?mod\s+(\w+)\s*;/gm, m => `mod:${m[1]}`)]
  if (ext === 'py') return [...all(content, /^\s*from\s+(\.*[\w.]*)\s+import\b/gm, m => m[1]), ...all(content, /^\s*import\s+([\w.]+)/gm, m => m[1])]
  return []
}

function stripJsonc(text) {
  return text
    .replace(/("(?:[^"\\]|\\.)*")|\/\*[\s\S]*?\*\/|\/\/[^\n]*/g, (m, str) => str ?? '')
    .replace(/,(\s*[}\]])/g, '$1')
}

/** `paths` of every tsconfig.json / jsconfig.json of a repo, nearest folder first. */
function readAliases(repoAbs, fileSet) {
  const out = []
  for (const f of fileSet) {
    const b = path.posix.basename(f)
    if (b !== 'tsconfig.json' && b !== 'jsconfig.json') continue
    try {
      const j = JSON.parse(stripJsonc(fs.readFileSync(path.join(repoAbs, f), 'utf8')))
      const co = j.compilerOptions ?? {}
      const dir = path.posix.dirname(f) === '.' ? '' : path.posix.dirname(f)
      const baseUrl = path.posix.normalize(path.posix.join(dir, typeof co.baseUrl === 'string' ? co.baseUrl : '.'))
      const rules = []
      for (const [key, targets] of Object.entries(co.paths ?? {})) {
        if (!Array.isArray(targets)) continue
        for (const t of targets) {
          if (typeof t !== 'string') continue
          rules.push({ prefix: key.replace(/\*$/, ''), isWild: key.endsWith('*'), target: path.posix.normalize(path.posix.join(baseUrl, t.replace(/\*$/, ''))) })
        }
      }
      out.push({ dir, baseUrl: typeof co.baseUrl === 'string' ? baseUrl : null, rules })
    } catch {
      // unreadable config: no aliases from it
    }
  }
  return out.sort((a, b) => b.dir.length - a.dir.length)
}

const norm = p => {
  const n = path.posix.normalize(p)
  return n === '.' ? '' : n.replace(/^\.\//, '').replace(/\/$/, '')
}

function makeResolver(repoAbs, files) {
  const fileSet = new Set(files)
  const dirFirst = new Map()
  for (const f of files) {
    let d = path.posix.dirname(f)
    while (true) {
      const key = d === '.' ? '' : d
      if (!dirFirst.has(key)) dirFirst.set(key, f)
      if (key === '') break
      d = path.posix.dirname(d)
    }
  }
  // A Go import names a package, which is the .go files directly in one folder (a test file only when it has no other).
  const goFirst = new Map()
  for (const f of files) {
    if (!f.endsWith('.go')) continue
    const d = norm(path.posix.dirname(f))
    const cur = goFirst.get(d)
    if (cur === undefined || (cur.endsWith('_test.go') && !f.endsWith('_test.go'))) goFirst.set(d, f)
  }
  const aliases = readAliases(repoAbs, fileSet)
  let goModule = null
  if (fileSet.has('go.mod')) {
    const m = fs.readFileSync(path.join(repoAbs, 'go.mod'), 'utf8').match(/^module\s+(\S+)/m)
    goModule = m ? m[1] : null
  }
  const tryJs = base => {
    if (base.startsWith('..')) return null
    for (const suffix of JS_TRY) if (fileSet.has(base + suffix)) return base + suffix
    // `./x.js` written for a `x.ts` source
    const bare = base.replace(/\.(js|jsx|mjs|cjs)$/, '')
    if (bare !== base) for (const suffix of ['.ts', '.tsx', '.mts', '.cts']) if (fileSet.has(bare + suffix)) return bare + suffix
    return null
  }
  return {
    fileSet,
    hasDir: d => dirFirst.has(norm(d)),
    resolve(from, ext, spec) {
      const dir = path.posix.dirname(from)
      if (JS_EXT.has(ext)) {
        if (spec.startsWith('.')) return tryJs(norm(path.posix.join(dir, spec)))
        for (const cfg of aliases) {
          if (cfg.dir !== '' && !from.startsWith(`${cfg.dir}/`)) continue
          for (const r of cfg.rules) {
            if (r.isWild ? spec.startsWith(r.prefix) : spec === r.prefix) {
              const hit = tryJs(norm(path.posix.join(r.target, r.isWild ? spec.slice(r.prefix.length) : '')))
              if (hit) return hit
            }
          }
          if (cfg.baseUrl !== null) {
            const hit = tryJs(norm(path.posix.join(cfg.baseUrl, spec)))
            if (hit) return hit
          }
        }
        const m = spec.match(/^(?:@|~)\/(.+)$/)
        if (m) return tryJs(`src/${m[1]}`) ?? tryJs(m[1])
        return null
      }
      if (ext === 'go') {
        if (goModule === null || (spec !== goModule && !spec.startsWith(`${goModule}/`))) return null
        return goFirst.get(norm(spec.slice(goModule.length).replace(/^\//, ''))) ?? null
      }
      if (ext === 'rs') {
        if (spec.startsWith('mod:')) {
          const name = spec.slice(4)
          for (const c of [`${dir}/${name}.rs`, `${dir}/${name}/mod.rs`]) if (fileSet.has(norm(c))) return norm(c)
          return null
        }
        let root = dir
        while (root !== '.' && !fileSet.has(`${root}/Cargo.toml`)) root = path.posix.dirname(root)
        const src = root === '.' ? 'src' : `${root}/src`
        const parts = spec.slice('crate::'.length).split('::')
        for (let n = parts.length; n > 0; n--) {
          const p = `${src}/${parts.slice(0, n).join('/')}`
          for (const c of [`${p}.rs`, `${p}/mod.rs`]) if (fileSet.has(c)) return c
        }
        return null
      }
      if (ext === 'py') {
        const dots = spec.match(/^\.*/)[0].length
        const rest = spec.slice(dots).split('.').filter(Boolean).join('/')
        const bases = []
        if (dots > 0) {
          let d = dir
          for (let i = 1; i < dots; i++) d = path.posix.dirname(d)
          bases.push(norm(path.posix.join(d, rest)))
        } else bases.push(rest, norm(path.posix.join(dir, rest)), `src/${rest}`)
        for (const b of bases) for (const c of [`${b}.py`, `${b}/__init__.py`]) if (fileSet.has(c)) return c
        return null
      }
      return null
    },
  }
}

// A path written in a doc, a script or a config: `skills/plan-be/SKILL.md`, `./tools/x.sh`, `<plugin-root>/hooks/y.sh`.
// The text is cut into runs of the characters a path can hold (one pass, whatever the file holds: a pattern
// that looks for `a/b` directly takes quadratic time on a long run with no slash, such as a hex dump).
const PATH_RUN = /[\w@.()\[\]+\/-]+/g

function mentionsOf(from, content, resolver) {
  const dir = path.posix.dirname(from)
  const hits = []
  const hit = raw => {
    if (raw.length < 4 || raw.length > 200 || !/[^/]\/[^/]/.test(raw)) return false
    for (const c of [norm(raw), norm(path.posix.join(dir, raw))]) {
      if (c === '' || c.startsWith('..')) continue
      if (resolver.fileSet.has(c)) {
        hits.push({ file: c })
        return true
      }
      if (c.includes('/') && resolver.hasDir(c)) {
        hits.push({ dir: c })
        return true
      }
    }
    return false
  }
  for (const run of content.matchAll(PATH_RUN)) {
    if (!run[0].includes('/')) continue
    // `](` ends the text of a markdown link: `[the guide](docs/guide.md)`.
    for (const piece of run[0].split(/\/{2,}|\]\(/)) {
      // As written (a folder named `app/(shop)` or `src/[id]`), then without the dot that ends a sentence, then
      // without a closing bracket too, then without the bracket it was written in: `(src/main.py)`.
      const whole = piece.replace(/^\/+/, '')
      const noDot = whole.replace(/\.+$/, '')
      const cut = whole.replace(/[.)\]]+$/, '')
      hit(whole) || (noDot !== whole && hit(noDot)) || (cut !== noDot && hit(cut)) || (/^[(\[]/.test(cut) && hit(cut.replace(/^[(\[]+/, '')))
    }
  }
  return hits
}

/** Splits a repo's files into areas: a unit folder's children, and any folder that holds more than `maxFiles`. */
function makeAreas(files, maxFiles) {
  const root = { name: '', path: '', dirs: new Map(), files: [], total: 0 }
  for (const f of files) {
    const parts = f.split('/')
    let node = root
    node.total++
    for (let i = 0; i < parts.length - 1; i++) {
      let next = node.dirs.get(parts[i])
      if (!next) {
        next = { name: parts[i], path: node.path === '' ? parts[i] : `${node.path}/${parts[i]}`, dirs: new Map(), files: [], total: 0 }
        node.dirs.set(parts[i], next)
      }
      node = next
      node.total++
    }
    node.files.push(f)
  }
  const areas = []
  const collect = node => [...node.files, ...[...node.dirs.values()].flatMap(collect)]
  const visit = node => {
    const isSplit = node.dirs.size > 0 && (node === root || UNIT_DIRS.has(node.name) || node.total > maxFiles)
    if (!isSplit) {
      areas.push({ path: node.path, files: collect(node).sort(), isOwnOnly: false })
      return
    }
    if (node.files.length > 0) areas.push({ path: node.path, files: [...node.files].sort(), isOwnOnly: true })
    for (const d of [...node.dirs.values()].sort((a, b) => (a.name < b.name ? -1 : 1))) visit(d)
  }
  visit(root)
  return areas.sort((a, b) => (a.path < b.path ? -1 : a.path > b.path ? 1 : 0))
}

function scanRepo(ws, repo, outAbs, maxFiles) {
  const exclude = excludeOf(repo.abs, outAbs)
  const files = listFiles(repo.abs, exclude)
  const info = new Map()
  const kept = []
  for (const f of files) {
    let st
    try {
      st = fs.lstatSync(path.join(repo.abs, f))
    } catch {
      continue
    }
    if (!st.isFile()) continue
    const ext = extOf(f)
    const rec = { ext, bytes: st.size, lines: 0, tokens: 0, desc: null, symbols: [], isAsset: false, isRead: false, content: null }
    if (ASSET_EXT.has(ext) || /\.min\.(js|css)$/.test(f)) rec.isAsset = true
    else if (SECRET_NAME.test(f)) rec.tokens = Math.ceil(st.size / 4) // named, never read
    else if (st.size <= MAX_READ) {
      let text = null
      try {
        text = fs.readFileSync(path.join(repo.abs, f), 'utf8')
      } catch {
        text = null
      }
      if (text === null || text.slice(0, 8000).includes('\0')) rec.isAsset = true
      else {
        rec.content = text
        rec.isRead = true
        rec.lines = text === '' ? 0 : text.split('\n').length - (text.endsWith('\n') ? 1 : 0)
        rec.tokens = Math.ceil(st.size / 4)
        const o = outline(f, ext, text)
        rec.desc = o.desc
        rec.symbols = o.symbols
      }
    } else rec.tokens = Math.ceil(st.size / 4)
    info.set(f, rec)
    kept.push(f)
  }
  const areas = makeAreas(kept, maxFiles)
  const fileArea = new Map()
  areas.forEach((a, i) => a.files.forEach(f => fileArea.set(f, i)))
  const dirArea = new Map()
  const areaOfDir = d => {
    // The area whose path is the longest prefix of the folder; never the root files, which are in no folder.
    // Kept per folder: without that a build takes (folder paths written in files) x (areas) steps.
    if (dirArea.has(d)) return dirArea.get(d)
    let best = -1
    areas.forEach((a, i) => {
      if (a.path !== '' && (d === a.path || d.startsWith(`${a.path}/`)) && (best < 0 || a.path.length > areas[best].path.length)) best = i
    })
    dirArea.set(d, best)
    return best
  }
  const resolver = makeResolver(repo.abs, kept)
  areas.forEach((a, i) => {
    const uses = new Map()
    const add = j => {
      if (j >= 0 && j !== i) uses.set(j, (uses.get(j) ?? 0) + 1)
    }
    for (const f of a.files) {
      const rec = info.get(f)
      if (rec.content === null) continue
      // The number after a link is files of this area: a file counts once for each area it names, however
      // many files of that area it names.
      const hitAreas = new Set()
      for (const spec of importsOf(rec.ext, rec.content)) {
        const hit = resolver.resolve(f, rec.ext, spec)
        if (hit !== null) hitAreas.add(fileArea.get(hit) ?? -1)
      }
      for (const m of mentionsOf(f, rec.content, resolver)) hitAreas.add(m.file !== undefined ? (fileArea.get(m.file) ?? -1) : areaOfDir(m.dir))
      for (const j of hitAreas) add(j)
    }
    a.uses = uses
  })
  for (const rec of info.values()) rec.content = null
  return { ...repo, exclude, files: kept, info, areas, fingerprint: fingerprint(ws, repo.abs, exclude, files) }
}

function areaSummary(a, info) {
  const pick = ['SKILL.md', 'README.md', 'index.md', 'AGENTS.md']
  for (const name of pick) {
    const f = a.files.find(x => path.posix.basename(x) === name && path.posix.dirname(x) === (a.path === '' ? '.' : a.path))
    const d = f ? info.get(f).desc : null
    if (d) return clip(d, 110)
  }
  // Names from code only: the keys of a config file and the headings of a doc say little about a folder.
  const names = uniq(a.files.filter(f => CODE_EXT.has(info.get(f).ext)).flatMap(f => info.get(f).symbols))
  if (names.length > 0) return clip(names.slice(0, 6).join(', '), 110)
  return clip(a.files.slice(0, 4).map(f => path.posix.basename(f)).join(', '), 110)
}

function build(o) {
  const refuse = msg => die(1, `refused: ${msg}. Nothing was written.`)
  const roles = readRepos(o.ws)
  // The sweep below removes notes under the out folder: it must hold no repo, and be no repository itself.
  for (const r of roles.repos) if (isWithin(o.out, r.abs)) die(2, `--out must be a folder of its own: it holds the repo ${r.role} (${r.path})`)
  if (lstat(path.join(o.out, '.git')) !== null) die(2, '--out must be a folder of its own: this one holds a .git')
  for (const n of roles.notes) process.stdout.write(`SKIP role ${n}\n`)
  const repos = roles.repos.map(r => scanRepo(o.ws, r, o.out, o.maxFiles))
  for (const r of repos) if (!usesGit(r.abs) && usesGit(o.ws)) process.stdout.write(`NOTE ${r.role} (${plain(r.path)}): git does not list this folder (ignored, or not a work tree); its files were listed without git\n`)
  const outRel = isWithin(o.ws, o.out) ? posix(path.relative(o.ws, o.out)) : null

  // Note names: one per area, safe for a wikilink, unique.
  const taken = new Set()
  for (const repo of repos) {
    taken.add(`${repo.role}/_index`.toLowerCase()) // the role's own index, written when it has more than SPLIT_INDEX_AT areas
    for (const a of repo.areas) {
      let note = a.path === '' ? `${repo.role}/_root` : `${repo.role}/${a.path.split('/').map(safeSeg).join('/')}`
      for (let n = 2; taken.has(note.toLowerCase()); n++) note = `${note.replace(/~\d+$/, '')}~${n}`
      taken.add(note.toLowerCase())
      a.note = note
      a.label = a.path === '' ? '(root files)' : a.path
      a.stats = a.files.reduce((s, f) => ({ lines: s.lines + repo.info.get(f).lines, tokens: s.tokens + repo.info.get(f).tokens }), { lines: 0, tokens: 0 })
      a.summary = areaSummary(a, repo.info)
      a.usedBy = new Map()
    }
    repo.areas.forEach((a, i) => a.uses.forEach((n, j) => repo.areas[j].usedBy.set(i, n)))
  }

  const outputs = new Map()
  const link = a => `[[${a.note}|${a.label.replace(/[\[\]|]/g, '_')}]]`
  const areaLine = a => `- ${link(a)} · ${a.files.length} file${a.files.length === 1 ? "" : "s"} · ~${fmtTok(a.stats.tokens)}${a.summary ? ` · ${a.summary}` : ''}`
  const wsPath = (repo, f) => (repo.path === '.' ? f : `${repo.path}/${f}`)

  for (const repo of repos) {
    for (const a of repo.areas) {
      const lines = [
        '---',
        MARK,
        `tags: [map/area, role/${repo.role}]`,
        `role: ${repo.role}`,
        `path: ${JSON.stringify(wsPath(repo, a.path) || '.')}`,
        `files: ${a.files.length}`,
        `lines: ${a.stats.lines}`,
        `tokens: ${a.stats.tokens}`,
        '---',
        `# ${a.label}`,
        '',
        `\`${wsPath(repo, a.path) || '.'}\` · role ${repo.role} · ${count(a.files.length, 'file')} · ${count(a.stats.lines, 'line')} · ~${fmtTok(a.stats.tokens)} tokens${a.isOwnOnly ? ' · files directly in this folder; sub-folders have notes of their own' : ''}`,
        '',
        '## Files',
      ]
      const listed = a.files.filter(f => !repo.info.get(f).isAsset)
      const assets = a.files.length - listed.length
      for (const f of listed.slice(0, MAX_LISTED)) {
        const rec = repo.info.get(f)
        const name = a.path === '' ? f : f.slice(a.path.length + 1)
        const bits = [`\`${name.replace(/`/g, '_')}\``, rec.isRead ? count(rec.lines, 'line') : `~${fmtTok(rec.tokens)} tokens, not read`]
        let line = `- ${bits.join(' · ')}`
        if (rec.desc) line += ` — ${clip(rec.desc.replace(/\s+/g, ' '), 120)}`
        if (rec.symbols.length > 0) line += ` · ${clip(rec.symbols.slice(0, 12).join(', '), 160)}${rec.symbols.length > 12 ? ` +${rec.symbols.length - 12}` : ''}`
        lines.push(line)
      }
      if (listed.length > MAX_LISTED) lines.push(`- … ${listed.length - MAX_LISTED} more files (list the folder)`)
      if (assets > 0) lines.push(`- ${assets} asset or binary file${assets === 1 ? '' : 's'}, not read`)
      const edge = (title, m) => {
        if (m.size === 0) return
        lines.push('', `## ${title}`)
        for (const [j, n] of [...m.entries()].sort((x, y) => y[1] - x[1] || (repo.areas[x[0]].path < repo.areas[y[0]].path ? -1 : 1))) {
          lines.push(`- ${link(repo.areas[j])} · ${n} file${n === 1 ? '' : 's'}`)
        }
      }
      edge('Uses', a.uses)
      edge('Used by', a.usedBy)
      outputs.set(`${a.note}.md`, `${lines.map(oneLine).join('\n')}\n`)
    }
  }

  const totals = { areas: 0, files: 0, lines: 0, tokens: 0 }
  const index = [
    '---',
    MARK,
    'tags: [map]',
    '---',
    '# Project map',
    '',
    'Read this file first, then the note of the area you need, then only the files that note names. A path in backticks is relative to the workspace root. Token counts are estimates (bytes / 4). A link under Uses or Used by comes from an import or a path written in a file: open the lines before you state it as a fact.',
    '',
  ]
  for (const repo of repos) {
    const sum = repo.areas.reduce((s, a) => ({ files: s.files + a.files.length, lines: s.lines + a.stats.lines, tokens: s.tokens + a.stats.tokens }), { files: 0, lines: 0, tokens: 0 })
    repo.sum = sum
    totals.areas += repo.areas.length
    totals.files += sum.files
    totals.lines += sum.lines
    totals.tokens += sum.tokens
    const head = `## ${repo.role} (\`${repo.path}\`) · ${repo.areas.length} area${repo.areas.length === 1 ? '' : 's'} · ${sum.files} file${sum.files === 1 ? '' : 's'} · ~${fmtTok(sum.tokens)} tokens`
    const hubs = repo.areas.filter(a => a.usedBy.size >= 3).sort((x, y) => y.usedBy.size - x.usedBy.size).slice(0, 8)
    const hubLines = hubs.length > 0 ? ['', `Most used: ${hubs.map(a => `${link(a)} (${a.usedBy.size})`).join(', ')}`] : []
    if (repo.areas.length > SPLIT_INDEX_AT) {
      const roleIndex = ['---', MARK, `tags: [map, role/${repo.role}]`, '---', `# ${repo.role}: every area`, '', ...repo.areas.map(areaLine)]
      outputs.set(`${repo.role}/_index.md`, `${roleIndex.map(oneLine).join('\n')}\n`)
      const groups = new Map()
      for (const a of repo.areas) {
        const top = a.path === '' ? '(root files)' : a.path.split('/').slice(0, 2).join('/')
        const g = groups.get(top) ?? { areas: 0, files: 0, tokens: 0 }
        groups.set(top, { areas: g.areas + 1, files: g.files + a.files.length, tokens: g.tokens + a.stats.tokens })
      }
      index.push(head, '', `Every area: [[${repo.role}/_index|${repo.role} index]]. By folder:`, '')
      for (const [top, g] of groups) index.push(`- \`${top}\` · ${g.areas} areas · ${g.files} files · ~${fmtTok(g.tokens)}`)
      index.push(...hubLines, '')
    } else index.push(head, '', ...repo.areas.map(areaLine), ...hubLines, '')
  }
  outputs.set('MAP.md', `${index.map(oneLine).join('\n').trimEnd()}\n`)

  const json = {
    version: VERSION,
    tool: 'project-map',
    out: outRel,
    totals: { ...totals, indexTokens: Math.ceil(Buffer.byteLength(outputs.get('MAP.md')) / 4) },
    repos: repos.map(repo => ({
      role: repo.role,
      path: repo.path,
      exclude: repo.exclude,
      fingerprint: repo.fingerprint,
      files: repo.sum.files,
      lines: repo.sum.lines,
      tokens: repo.sum.tokens,
      areas: repo.areas.map(a => ({ path: a.path, note: a.note, files: a.files.length, lines: a.stats.lines, tokens: a.stats.tokens, uses: a.uses.size, usedBy: a.usedBy.size })),
    })),
  }
  outputs.set('map.json', `${JSON.stringify(json, null, 1)}\n`)

  // Before anything changes: nothing is written through a link, and no file is replaced that this tool did not write.
  for (const rel of outputs.keys()) {
    const parts = rel.split('/')
    let cur = o.out
    for (let i = 0; i < parts.length; i++) {
      cur = path.join(cur, parts[i])
      const st = lstat(cur)
      if (st === null) break
      if (st.isSymbolicLink()) refuse(`${cur} is a link`)
      if (i < parts.length - 1) {
        if (!st.isDirectory()) refuse(`${cur} is not a folder`)
        continue
      }
      if (!st.isFile()) refuse(`${cur} is not a file`)
      const head = fs.readFileSync(cur, 'utf8').slice(0, 200)
      const isOwn = rel === 'map.json' ? head.includes('"tool": "project-map"') : head.startsWith(`---\n${MARK}\n`)
      if (!isOwn) refuse(`${cur} was not written by this tool (move it away, or pass --out)`)
    }
  }
  const graph = path.join(o.out, '.obsidian', 'graph.json')
  const dotDir = lstat(path.dirname(graph))
  const canWriteGraph = o.obsidian && (dotDir === null || (dotDir.isDirectory() && lstat(graph) === null))

  // Notes of areas that are gone are removed first: on a disk that ignores case, a folder renamed from
  // `Orders` to `orders` would else have its new note written into the old file and then removed with it.
  // Only a note this tool wrote is removed, and a folder only when this run emptied it.
  let wrote = 0
  let same = 0
  let removed = 0
  const sweep = dir => {
    let entries
    try {
      entries = fs.readdirSync(dir, { withFileTypes: true })
    } catch {
      return false
    }
    let gone = 0
    for (const e of entries) {
      const abs = path.join(dir, e.name)
      if (e.isDirectory()) {
        if (e.name !== '.obsidian' && e.name !== '.git' && e.name !== 'node_modules' && sweep(abs)) gone++
      } else if (e.isFile() && e.name.endsWith('.md') && !outputs.has(posix(path.relative(o.out, abs)))) {
        const head = fs.readFileSync(abs, 'utf8').slice(0, 80)
        if (head.startsWith(`---\n${MARK}\n`)) {
          fs.unlinkSync(abs)
          removed++
          gone++
        }
      }
    }
    if (gone === 0 || dir === o.out) return false
    try {
      fs.rmdirSync(dir)
      return true
    } catch {
      return false // not empty: kept
    }
  }
  // From here on files change. A failure (a full disk, a folder that cannot be written) leaves a map that is
  // incomplete: exit 5 and one line, not exit 1, which says that nothing was written.
  try {
    sweep(o.out)

    for (const [rel, text] of outputs) {
      const file = path.join(o.out, rel)
      let old = null
      try {
        old = fs.readFileSync(file, 'utf8')
      } catch {
        old = null
      }
      if (old === text) {
        same++
        continue
      }
      fs.mkdirSync(path.dirname(file), { recursive: true })
      fs.writeFileSync(file, text)
      wrote++
    }

    if (canWriteGraph) {
      fs.mkdirSync(path.dirname(graph), { recursive: true })
      const colorGroups = repos.map((r, i) => ({ query: `tag:#role/${r.role}`, color: { a: 1, rgb: ROLE_COLORS[i % ROLE_COLORS.length] } }))
      fs.writeFileSync(graph, `${JSON.stringify({ colorGroups, showTags: false, showAttachments: false, showOrphans: true }, null, 2)}\n`)
    }
  } catch (e) {
    die(5, `failed while writing${e?.path ? ` ${e.path}` : ''}: ${e?.code ?? e?.message ?? e}. The map is incomplete: fix the cause and build again.`)
  }

  const where = outRel ?? o.out
  process.stdout.write(
    `MAP ok: ${repos.length} repo${repos.length === 1 ? '' : 's'}, ${totals.areas} area${totals.areas === 1 ? '' : 's'}, ${totals.files} file${totals.files === 1 ? '' : 's'}, ~${fmtTok(totals.tokens)} tokens of source; index ~${fmtTok(json.totals.indexTokens)} tokens (${where}/MAP.md); wrote ${wrote}, unchanged ${same}, removed ${removed}\n`,
  )
}

function check(o) {
  const file = path.join(o.out, 'map.json')
  let json
  try {
    json = JSON.parse(fs.readFileSync(file, 'utf8'))
  } catch {
    process.stdout.write(`MAP none: no map at ${file}\n`)
    process.exit(4)
  }
  if (json.version !== VERSION || !Array.isArray(json.repos)) {
    process.stdout.write(`MAP stale: ${file} was written by another version of this tool\n`)
    process.exit(3)
  }
  const roles = readRepos(o.ws)
  for (const n of roles.notes) process.stdout.write(`SKIP role ${n}\n`)
  const now = roles.repos
  let stale = now.length !== json.repos.length
  // A map whose index or notes are gone is stale whatever the files say.
  const hasNote = rel => typeof rel === 'string' && !path.isAbsolute(rel) && !rel.split('/').includes('..') && lstat(path.join(o.out, rel))?.isFile() === true
  if (!hasNote('MAP.md')) {
    stale = true
    process.stdout.write('STALE MAP.md is missing\n')
  }
  for (const r of json.repos) {
    const live = now.find(x => x.role === r.role && x.path === r.path)
    const fp = live ? fingerprint(o.ws, live.abs, excludeOf(live.abs, o.out), null) : null
    const lost = (Array.isArray(r.areas) ? r.areas : []).filter(a => !hasNote(`${a?.note}.md`)).length
    const ok = fp !== null && fp === r.fingerprint && lost === 0
    if (!ok) stale = true
    // Before 0.20.1 a workspace with no roles was named after its folder; now it is `repo`.
    const isOldName = !live && r.path === '.' && now.length === 1 && now[0].role === 'repo' && now[0].path === '.'
    const why = isOldName ? ': the map names this repo after its folder, as 0.20.0 did' : !live ? ': the role is gone from AGENTS.md (or CLAUDE.md)' : lost > 0 ? `: ${lost} of its notes ${lost === 1 ? 'is' : 'are'} missing` : ''
    process.stdout.write(`${ok ? 'FRESH' : 'STALE'} ${plain(String(r.role))} (${plain(String(r.path))})${why}\n`)
  }
  for (const r of now) if (!json.repos.some(x => x.role === r.role && x.path === r.path)) process.stdout.write(`STALE ${r.role} (${r.path}): not in the map\n`)
  process.stdout.write(stale ? 'MAP stale: run build\n' : 'MAP fresh\n')
  process.exit(stale ? 3 : 0)
}

const opts = parseArgs(process.argv.slice(2))
if (opts.cmd === 'build') build(opts)
else check(opts)
