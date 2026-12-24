import { atom, read, update } from 'claude-code'
import type { EngineInterface, HookFailure, Register } from 'claude-code'

import type { AutoFix, Batch, BranchInfo, Checkpoint, ErrorItem, ErrorKind, Hold, MapArea, MapInfo, MapRepo, Pr, RepoInfo, Running, Stats, Step, Task, TaskStatus } from '../types'

const EMPTY: Stats = {
  branch: null,
  dirty: 0,
  tokensIn: 0,
  tokensOut: 0,
  tokensCached: 0,
  contextPercent: null,
  costUsd: null,
  task: '',
  status: 'idle',
  turnTools: 0,
  turnErrors: 0,
  tasksDone: 0,
  tasksFailed: 0,
  testsPassed: 0,
  testsFailed: 0,
  toolErrors: 0,
  lastError: null,
}

const BOARD = 'work-board'
const MAX_TASKS = 40
const MAX_STEPS = 60
const GH_EVERY_MS = 120_000
const MAX_ERRORS = 60
/** How often auto-fix sends one error before it is left to you: a failed check twice, anything else once. */
const MAX_FIX_ATTEMPTS: Record<ErrorKind, number> = { check: 2, error: 1, probe: 0 }
/** The tool Claude closes an error with when no re-run can prove the fix. */
const RESOLVE_TOOL = 'mcp__work-tracker__resolve_error'
/** $.store key: how often each error id was sent, kept apart from $.state so a lost state cannot send one again. */
const SENT_KEY = 'sent'
const MAX_SENT_KEPT = 200
/**
 * Batches the tracker sends by itself for one request of a person. One: the errors of a request are
 * collected while the work runs and go out together when it has ended. What the fix turn leaves open,
 * or adds, waits for the end of the person's next request, so the tracker cannot keep a session going.
 */
const MAX_AUTO_RUNS = 1
/** Errors named in one batch; the rest are counted in its last line and stay on the board. */
const MAX_BATCH = 20
/**
 * A prompt of one of these kinds is a request of a person (typed, sent from a phone or web client, an
 * SDK host's own turn, a message through a Slack or Telegram channel) or the hand-off that gives a worker
 * session its task: it starts a new round, and the round's one batch is free again. Every other kind (a
 * task notification, a schedule, another session, an observer, a plugin, one the engine could not name)
 * is the work going on, and resets nothing. The tracker can make none of the kinds listed here itself.
 */
const PERSON_ORIGINS = new Set(['composer', 'bridge', 'sdk', 'auto-continuation', 'slack-ping', 'channel', 'coordinator'])
/**
 * The longest any hold lasts, three hours: an agent or workflow whose end was not heard, an agent the engine
 * lists as at work, and a line of the task list counted from its last write.
 */
const HOLD_MAX_MS = 3 * 60 * 60 * 1000
const HOLD_LABEL: Record<Hold, string> = {
  agents: 'an agent is still running',
  workflow: 'a workflow is still running',
  plan: 'the task list is not done',
}
const NO_BATCH: Batch = { isDue: false, hold: null, isPlanLive: false, planKeys: [], planAt: 0, isKeptSaid: false }
/** The tracker's own slash commands: typing one is no request, and starts no round. */
const OWN_COMMANDS = new Set(['tracker-reset', 'band', 'board', 'fix-errors', 'autofix'])
/** WORK_TRACKER_PROMPTS set to one of these: the tracker starts no turn by itself. */
const PROMPTS_OFF = new Set(['off', '0', 'false', 'no'])

const stats = atom({ plugin: 'work-tracker', key: 'stats' } as const, EMPTY)
const isHidden = atom({ plugin: 'work-tracker', key: 'isHidden' } as const, false)
const tasks = atom({ plugin: 'work-tracker', key: 'tasks' } as const, [] as Task[], { shape: 'tasks-1' })
const currentTask = atom({ plugin: 'work-tracker', key: 'currentTask' } as const, null as string | null)
const selected = atom({ plugin: 'work-tracker', key: 'selected' } as const, null as string | null)
const repos = atom({ plugin: 'work-tracker', key: 'repos' } as const, [] as RepoInfo[], { shape: 'repos-1' })
const isGitBusy = atom({ plugin: 'work-tracker', key: 'isGitBusy' } as const, false)
const errors = atom({ plugin: 'work-tracker', key: 'errors' } as const, [] as ErrorItem[], { shape: 'errors-2' })
const openError = atom({ plugin: 'work-tracker', key: 'openError' } as const, null as string | null)
const autoFix = atom({ plugin: 'work-tracker', key: 'autoFix' } as const, 'all' as AutoFix)
const autoRuns = atom({ plugin: 'work-tracker', key: 'autoRuns' } as const, 0)
const isMuted = atom({ plugin: 'work-tracker', key: 'isMuted' } as const, false)
const checkpoints = atom({ plugin: 'work-tracker', key: 'checkpoints' } as const, [] as Checkpoint[], { shape: 'checkpoints-1' })
const MAX_CHECKPOINTS = 40
const agentsBusy = atom({ plugin: 'work-tracker', key: 'agentsBusy' } as const, [] as Running[], { shape: 'agents-1' })
const flowsOpen = atom({ plugin: 'work-tracker', key: 'flowsOpen' } as const, [] as Running[], { shape: 'flows-1' })
const engineState = atom({ plugin: 'work-tracker', key: 'engineState' } as const, null as 'busy' | 'waiting' | 'idle' | null)
const batch = atom({ plugin: 'work-tracker', key: 'batch' } as const, NO_BATCH)
const MAX_RUNNING = 60

// The project map: an Obsidian vault that `project-map.mjs` of arnfar-workflow writes into the workspace.
// The mod reads its `map.json` and tests whether it still matches the working tree. It never writes the map.
const MAP_DIR = 'docs/map'
const MAP_VERSION = 1
const MAX_MAP_REPOS = 8
const MAX_MAP_TOP = 6
const NO_MAP: MapInfo = { status: 'none', dir: '', areas: 0, files: 0, tokens: 0, indexTokens: 0, repos: [], skipped: 0, top: [], checkedAt: 0 }
// The freshness test of a git repo, the very line `project-map.mjs` hashes with: keep the two equal.
// `$1` is the folder left out (the vault itself, when it lies inside the repo) and `$2` the workspace.
// Both are passed as arguments and stand in double quotes, so a value read from map.json is never read
// as shell text. The folder it runs in is named by map.json, a file of the repo, so the line guards
// itself: it leaves (exit 9) when that folder, with links followed, lies outside the workspace or is no
// work tree, and it tells git not to take a plain folder for a bare repository and to start no
// file-system monitor (the config of such a folder could name a command).
const MAP_FINGERPRINT_SH =
  'r=$(cd "$2" && pwd -P) || exit 9; case "$(pwd -P)/" in "$r"/*) ;; *) exit 9 ;; esac; export GIT_CONFIG_COUNT=2 GIT_CONFIG_KEY_0=safe.bareRepository GIT_CONFIG_VALUE_0=explicit GIT_CONFIG_KEY_1=core.fsmonitor GIT_CONFIG_VALUE_1=false GIT_OPTIONAL_LOCKS=0; git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 9; { git ls-files -s -- . ":(exclude)$1"; echo ---; git diff-files -p --no-ext-diff --no-textconv -- . ":(exclude)$1"; echo ---; git ls-files -o --exclude-standard -- . ":(exclude)$1"; } | git hash-object --stdin'
const projectMap = atom({ plugin: 'work-tracker', key: 'projectMap' } as const, NO_MAP, { shape: 'map-1' })
const isMapBusy = atom({ plugin: 'work-tracker', key: 'isMapBusy' } as const, false)

// `project-map.mjs check` answers with its exit code (3: the map is stale, 4: there is none) and one line that
// starts with `MAP stale` or `MAP none`. That is an answer, like a failed `test -f`, not a fault to send back:
// the skill project-map tells a session to run it before a lookup, and a stale map is the common case.
// A line that ran a build after the check (`check ... || build ...`) and was refused, or failed part-way, is a fault.
// Whether a line is such a check is judged by its commands (`isMapCheck`), not by the words it holds: a line
// that also builds, or runs any other command that does more than read, is not one.
const MAP_ANSWER_RE = /^MAP (stale|none)\b/m
const MAP_FAULT_RE = /^(refused:|failed while writing)/m

const AUTO_LABEL: Record<AutoFix, string> = { all: 'Auto-fix: all', checks: 'Auto-fix: checks', off: 'Auto-fix: off' }
const AUTO_NEXT: Record<AutoFix, AutoFix> = { all: 'checks', checks: 'off', off: 'all' }

// Claude-style status palette: theme keys, so it follows light / dark.
const STATUS: Record<TaskStatus, { label: string; icon: string; color: string; border: string }> = {
  idle: { label: 'Ready', icon: '○', color: 'inactive', border: 'subtle' },
  running: { label: 'Working', icon: '●', color: 'claude', border: 'claude' },
  done: { label: 'Complete', icon: '✓', color: 'success', border: 'subtle' },
  failed: { label: 'Failed', icon: '✗', color: 'error', border: 'error' },
  aborted: { label: 'Stopped', icon: '■', color: 'warning', border: 'subtle' },
}

const STEP: Record<Step['status'], { icon: string; color: string }> = {
  running: { icon: '◌', color: 'claude' },
  ok: { icon: '✓', color: 'success' },
  error: { icon: '✗', color: 'error' },
  denied: { icon: '⊘', color: 'warning' },
}

// Commands that count as a test / check run: pass or fail is the Bash exit.
const TEST_RE =
  /\b(bun|npm|pnpm|yarn|npx|bunx)\s+(run\s+)?(test|typecheck|lint|check)\b|\bvitest\b|\bjest\b|\bplaywright\s+test\b|\btsc\b|\bgo\s+(test|vet)\b|\bcargo\s+(test|clippy|check)\b|\bpytest\b/

// A check whose exit a pipe or `|| true` hides: its output decides.
const MASKED_RE = /\|\s*(tail|head|tee|grep|cat|less|sed|awk)\b|\|\|\s*(true|:)|;\s*echo\b/
const FAIL_LINE_RE = /\berror TS\d+|^error(\[E\d+\])?:|^panic:|Traceback \(most recent call last\)|^--- FAIL|^FAIL\b|npm ERR!|ELIFECYCLE/m

/** True when a check's output reports failures though the command exited 0. */
function looksFailed(output: string): boolean {
  const t = output.slice(-6000)
  if (FAIL_LINE_RE.test(t)) return true
  for (const m of t.matchAll(/\b(\d+)\s+(?:tests?\s+)?(?:failed|failing|fail|errors?)\b/gi)) {
    if (Number(m[1]) > 0) return true
  }
  return false
}

// Commands that only look: a non-zero exit from these is an answer, not a fault.
const READ_ONLY = new Set([
  'ls', 'cat', 'head', 'tail', 'grep', 'rg', 'which', 'type', 'stat', 'test', '[', '[[', 'echo', 'printf', 'pwd', 'wc', 'file',
  'du', 'df', 'env', 'printenv', 'sort', 'uniq', 'cut', 'tr', 'diff', 'cmp', 'jq', 'tree', 'realpath', 'readlink',
  'basename', 'dirname', 'date', 'whoami', 'id', 'uname', 'ps', 'true', 'false', ':', 'cd', 'read', 'nl', 'comm', 'column',
  'tac', 'seq', 'shasum', 'sha256sum', 'md5sum', 'pgrep', 'lsof',
])
const READ_ONLY_SUB: Record<string, Set<string>> = {
  git: new Set([
    'status', 'log', 'diff', 'show', 'rev-parse', 'ls-files', 'describe', 'for-each-ref', 'rev-list', 'merge-base', 'blame', 'ls-remote',
    'cat-file', 'shortlog', 'grep', 'ls-tree', 'check-ignore', 'name-rev', 'branch --show-current', 'branch --list', 'stash list',
    'worktree list', 'remote -v', 'config --get', 'config --list',
  ]),
  gh: new Set(['pr list', 'pr view', 'pr status', 'pr checks', 'pr diff', 'run list', 'run view', 'issue list', 'issue view', 'repo view', 'auth status']),
  kubectl: new Set(['get', 'describe', 'logs', 'top', 'version']),
  docker: new Set(['ps', 'images', 'logs', 'inspect', 'version']),
}
const FLAG_WITH_VALUE = /^(-C|-c|-n|-R|--namespace|--context|--repo|--git-dir|--work-tree)$/
/** Shell words that open or close a block and run nothing themselves. */
const SHELL_WORDS = new Set(['do', 'done', 'then', 'else', 'elif', 'fi', 'if', 'while', 'until', '!', '{', '}', 'time'])
const ASSIGN_RE = /^[A-Za-z_]\w*=/
/** One sed command that only prints, numbers or quits: `1,40p`, `/re/p`, `$p`, `9q`, `=`. */
const SED_PRINT_RE = /^\s*((\d+|\$|\/[^/]*\/)(\s*,\s*(\+?\d+|\$|\/[^/]*\/))?)?\s*[pq=]\s*$/

type OuterWord = { words: string[]; word: string; hasWord: boolean } | null

/**
 * A shell command cut into its simple commands, each a list of words with the quotes taken off.
 * Null when it cannot be read as "only looks": it redirects into a file (anything but `/dev/null`
 * and `2>&1`), has a here-document, a backtick, a `$(...)` inside double quotes, or does not close
 * a quote or a bracket. A `>` or `|` inside quotes is text: `grep -n "a\|b" x` is one command.
 */
function shellParts(command: string): string[][] | null {
  const parts: string[][] = []
  const outer: OuterWord[] = []
  let words: string[] = []
  let word = ''
  let hasWord = false
  // Set by `< file`: the next word is the file that is read, not an argument.
  let isInput = false
  const endWord = (): void => {
    if (hasWord && !isInput) words.push(word)
    if (hasWord) isInput = false
    word = ''
    hasWord = false
  }
  const endPart = (): void => {
    endWord()
    if (words.length > 0) parts.push(words)
    words = []
  }
  const n = command.length
  let i = 0
  while (i < n) {
    const c = command[i] ?? ''
    const d = command[i + 1] ?? ''
    if (c === "'") {
      const j = command.indexOf("'", i + 1)
      if (j < 0) return null
      word += command.slice(i + 1, j)
      hasWord = true
      i = j + 1
    } else if (c === '"') {
      let j = i + 1
      for (;;) {
        const q = command[j]
        if (q === undefined) return null
        if (q === '"') break
        if (q === '`' || (q === '$' && command[j + 1] === '(')) return null
        if (q === '\\' && j + 1 < n) {
          word += command[j + 1] ?? ''
          j += 2
        } else {
          word += q
          j++
        }
      }
      hasWord = true
      i = j + 1
    } else if (c === '\\') {
      if (d !== '\n') {
        word += d
        hasWord = true
      }
      i += 2
    } else if (c === '`') {
      return null
    } else if (c === '#' && !hasWord) {
      const j = command.indexOf('\n', i)
      i = j < 0 ? n : j
    } else if (c === ' ' || c === '\t') {
      endWord()
      i++
    } else if (c === '<') {
      if (d === '<') return null
      if (d === '(') {
        endPart()
        outer.push(null)
        i += 2
      } else {
        endWord()
        isInput = true
        i++
      }
    } else if (c === '>' || (c === '&' && d === '>')) {
      // Only `2>&1`, `>&2` and a redirect into /dev/null write no file.
      if (c === '>' && hasWord && /^\d$/.test(word)) {
        word = ''
        hasWord = false
      }
      endWord()
      let j = c === '&' ? i + 2 : i + 1
      if (command[j] === '>') j++
      const dup = /^&[\d-]/.exec(command.slice(j, j + 2))
      if (dup !== null) {
        i = j + 2
      } else {
        while (command[j] === ' ') j++
        if (!/^\/dev\/null(?![^\s;|&)])/.test(command.slice(j, j + 10))) return null
        i = j + 9
      }
    } else if (c === '$' && d === '(') {
      // The inner command is checked as a command of its own; its place in the outer word is `$sub`.
      outer.push({ words, word, hasWord })
      words = []
      word = ''
      hasWord = false
      i += 2
    } else if (c === '(') {
      endPart()
      outer.push(null)
      i++
    } else if (c === ')') {
      endPart()
      const back = outer.pop()
      if (back === undefined) return null
      if (back !== null) {
        words = back.words
        word = `${back.word}$sub`
        hasWord = true
      }
      i++
    } else if (c === ';' || c === '|' || c === '&' || c === '\n') {
      endPart()
      i += (c === '|' || c === '&') && d === c ? 2 : 1
    } else {
      word += c
      hasWord = true
      i++
    }
  }
  if (outer.length > 0) return null
  endPart()
  return parts
}

/** True when a `sed` call has `-n` and a script that only prints: it changes no file. */
function isSedPrint(args: string[]): boolean {
  let isQuiet = false
  let hasE = false
  const scripts: string[] = []
  for (let i = 0; i < args.length; i++) {
    const a = args[i] ?? ''
    if (a === '--quiet' || a === '--silent') isQuiet = true
    else if (a === '-e') {
      hasE = true
      scripts.push(args[++i] ?? '')
    } else if (/^-[nEru]+$/.test(a)) isQuiet = isQuiet || a.includes('n')
    else if (a.startsWith('-')) return false
    else if (!hasE && scripts.length === 0) scripts.push(a)
  }
  const commands = scripts.flatMap(x => x.split(';')).filter(x => x.trim() !== '')
  return isQuiet && commands.length > 0 && commands.every(x => SED_PRINT_RE.test(x))
}

/** True when one simple command only reads: its name is known and no option of it writes or runs another program. */
function isReadOnly(words: string[]): boolean {
  let w = words
  while (w.length > 0 && (SHELL_WORDS.has(w[0] ?? '') || ASSIGN_RE.test(w[0] ?? ''))) w = w.slice(1)
  if (w.length === 0) return true
  const head = w[0] ?? ''
  const args = w.slice(1)
  // `for x in a b c`: the list is data; what the loop runs comes as commands of its own.
  if (head === 'for') return true
  if (args.length === 1 && args[0] === '--version') return true
  if (head === 'env') return args.length === 0
  if (head === 'command') return args[0] === '-v' || args[0] === '-V'
  if (head === 'find') return !args.some(a => /^-(delete|exec|execdir|ok|okdir|fprint|fprint0|fprintf|fls)$/.test(a))
  if (head === 'sort' || head === 'tree') return !args.some(a => /^-[A-Za-z]*o|^--output/.test(a))
  if (head === 'uniq') return args.filter(a => !a.startsWith('-')).length <= 1
  if (head === 'rg') return !args.some(a => a.startsWith('--pre'))
  if (head === 'sed') return isSedPrint(args)
  // awk: only -F and -v are options that read; -f, -fprog, --file, -i, -e, --source take a program this test cannot see.
  if (head === 'awk') return !args.some(a => (a.startsWith('-') && !/^-[Fv]/.test(a)) || /[>|]|system\s*\(/.test(a))
  if (head === 'xargs') {
    const rest = [...args]
    while (rest.length > 0 && (rest[0] ?? '').startsWith('-')) rest.splice(0, /^-[nIPLdEs]$/.test(rest[0] ?? '') ? 2 : 1)
    return isReadOnly(rest)
  }
  if (READ_ONLY.has(head)) return true
  const subs = READ_ONLY_SUB[head]
  if (subs === undefined) return false
  if (args.some(a => a.startsWith('--output'))) return false
  const rest = [...args]
  while (rest.length > 0 && (rest[0] ?? '').startsWith('-')) rest.splice(0, FLAG_WITH_VALUE.test(rest[0] ?? '') ? 2 : 1)
  // `git remote -v` lists; `git remote -v remove origin` does not: nothing may follow the flag.
  if (head === 'git' && rest[0] === 'remote') return rest.length === 2 && rest[1] === '-v'
  return subs.has(rest[0] ?? '') || subs.has(`${rest[0] ?? ''} ${rest[1] ?? ''}`)
}

/**
 * True when a shell line runs `project-map.mjs check` and, beside it, only commands that read
 * (`cd /ws && node tools/project-map.mjs check .`). A line that also builds, or runs anything else, is not
 * one: what fails there is a fault of that other command.
 */
function isMapCheck(command: string): boolean {
  const parts = shellParts(command)
  if (parts === null) return false
  const isCheckPart = (words: string[]): boolean => {
    let w = words
    while (w.length > 0 && ASSIGN_RE.test(w[0] ?? '')) w = w.slice(1)
    if (w[0] === 'node' || w[0] === 'bun') w = w.slice(1)
    return /(^|\/)project-map\.mjs$/.test(w[0] ?? '') && w[1] === 'check'
  }
  return parts.some(isCheckPart) && parts.every(w => isCheckPart(w) || isReadOnly(w))
}

/** True when every command in a shell line is known to only read. Such a line runs no check, whatever it names. */
function isLook(command: string): boolean {
  if (command === '') return false
  const parts = shellParts(command)
  return parts !== null && parts.length > 0 && parts.every(isReadOnly)
}

/** `sh -c`, `bash -lc`, `/bin/zsh -c` at the end of the text so far: the quoted string that follows is run. */
const SHELL_C_RE = /(?:^|[\s;&|(/])(?:ba|z|da|k)?sh(?:\s+-[A-Za-z]+)*\s+-[A-Za-z]*c\s+$/
/** Check tools of one word. Each is also a file, a package and a folder name (`bun add -d vitest`, `git add jest.config.js`). */
const SOLO = new Set(['vitest', 'jest', 'tsc', 'pytest'])
/** What may stand in front of a one-word check tool on its line and still run it. */
const LAUNCH = new Set(['time', 'timeout', 'exec', 'sudo', 'if', 'then', 'else', 'elif', 'do', 'while', 'until', '!', 'npx', 'bunx', 'yarn', 'pnpm', 'npm', 'bun', 'uv', 'poetry', 'python', 'python3', 'run', 'x', '-m'])

/** True when a one-word check tool is the command of its line: first, or behind launchers, `VAR=x`, flags or ` -- `. */
function isSoloRun(segment: string, name: string): boolean {
  return segment.split(/\s--\s/).some(part => {
    const w = part.trim().split(/\s+/)
    if (w.includes('--version') || w.includes('--help')) return false
    let i = 0
    while (i < w.length - 1 && (ASSIGN_RE.test(w[i] ?? '') || LAUNCH.has(w[i] ?? '') || (i > 0 && /^(-.*|\d+[smhd]?)$/.test(w[i] ?? '')))) i++
    return baseName(w[i] ?? '') === name
  })
}

/**
 * A command with what is only text taken out: the bodies of here-documents, the inside of quoted
 * strings (kept after `sh -c`, where a shell runs it) and comments. Null when a quote or a here-document
 * does not close. What is left is what the line itself runs: `git commit -m "fix bun test"` runs no test.
 */
function bareText(command: string): string | null {
  const n = command.length
  const ends: string[] = []
  let out = ''
  let i = 0
  while (i < n) {
    const c = command[i] ?? ''
    if (c === '\\') {
      out += command.slice(i, i + 2)
      i += 2
    } else if (c === "'" || c === '"') {
      let j = i + 1
      while (j < n && command[j] !== c) j += c === '"' && command[j] === '\\' ? 2 : 1
      if (j >= n) return null
      // After `sh -c` the string is a line of its own; anywhere else it is text, and only the empty quotes stay.
      out += SHELL_C_RE.test(out) ? `\n${command.slice(i + 1, j)}\n` : c + c
      i = j + 1
    } else if (c === '#' && (i === 0 || /\s/.test(command[i - 1] ?? ''))) {
      const j = command.indexOf('\n', i)
      i = j < 0 ? n : j
    } else if (command.startsWith('<<<', i)) {
      out += '<<<'
      i += 3
    } else if (command.startsWith('<<', i)) {
      const m = /^<<-?[ \t]*(?:'([^'\n]+)'|"([^"\n]+)"|\\?([\w.-]+))/.exec(command.slice(i, i + 200))
      if (m === null) return null
      ends.push(m[1] ?? m[2] ?? m[3] ?? '')
      out += ' '
      i += m[0].length
    } else if (c === '\n' && ends.length > 0) {
      // The bodies start on the next line, one after the other, each up to a line that is its end word.
      let at = i + 1
      for (const end of ends) {
        for (;;) {
          if (at > n) return null
          const stop = command.indexOf('\n', at)
          const line = command.slice(at, stop < 0 ? n : stop)
          at = stop < 0 ? n + 1 : stop + 1
          if (line.replace(/^\t+/, '') === end) break
        }
      }
      ends.length = 0
      out += '\n'
      i = Math.min(at, n)
    } else {
      out += c
      i++
    }
  }
  return ends.length > 0 ? null : out
}

/**
 * The check a command itself runs, as TEST_RE names it, or null when it runs none: it only reads, it
 * only names a check (inside a quoted string or a here-document, or as a file or package name), or it
 * cannot be read. A failed check closes on a passing command only when this names the same check.
 */
function checkRun(command: string): string | null {
  if (isLook(command)) return null
  const bare = bareText(command)
  if (bare === null) return null
  for (const segment of bare.split(/[;&|(){}\n]+/)) {
    // A piece that starts with a command that only reads names a check, it runs none: `make && echo bun test`.
    const head = segment.trim().split(/\s+/)[0] ?? ''
    const m = head !== 'env' && READ_ONLY.has(head) ? null : TEST_RE.exec(segment)
    if (m === null) continue
    const name = m[0].replace(/\s+/g, ' ')
    // `bun test`, `cargo clippy`: two words outside quotes are a run. One word must be the command of its line.
    if (!SOLO.has(name) || isSoloRun(segment, name)) return name
  }
  return null
}

/**
 * The engine's own answer for a call it refused or stopped (a permission rule, the permission mode,
 * a safety check, a stopped task). The command did not fail: there is nothing to fix and it must not
 * be run again on the tracker's word. A failed Bash command starts with `Exit code`, never like this.
 */
const REFUSED_RE = /^(?:Permission (?:to use|for) [\s\S]*\bdenied\b|\[Tool call not completed\b)/

// ── Checkpoints: Claude's own task list, numbered and timed ─────────────────
/** The desktop app's plan tool, under whatever server name it is listed. */
const PLAN_TOOL_RE = /(^|__)update_plan$/
/** `Task 3: Tidy the cards` → `Tidy the cards`: the number is the tracker's, from the line's place. */
const stripTaskNo = (x: string): string => x.replace(/^\s*task\s*#?\d+\s*[:.·–-]\s*/i, '').trim()

const toCheckpointStatus = (x: unknown): Checkpoint['status'] => (x === 'completed' || x === 'done' ? 'done' : x === 'in_progress' || x === 'running' ? 'running' : 'pending')

/** Moves a checkpoint to a status and stamps the clock: start once, end once. */
function stamp(c: Checkpoint, status: Checkpoint['status'], now: number): Checkpoint {
  if (status === 'running') return { ...c, status, startedAt: c.startedAt ?? now, endedAt: null }
  if (status === 'done') return { ...c, status, startedAt: c.startedAt ?? now, endedAt: c.endedAt ?? now }
  return { ...c, status, startedAt: null, endedAt: null }
}

/** A whole new list: a line that was there before (same id or same text) keeps its times. */
function reconcile(old: Checkpoint[], items: { content: string; status: unknown; key?: string }[], now: number, closesAtTurnEnd: boolean): Checkpoint[] {
  return items.slice(0, MAX_CHECKPOINTS).map((it, i) => {
    const text = clip(stripTaskNo(it.content), 120)
    const prev = old.find(c => (it.key !== undefined && it.key !== '' && c.key === it.key) || c.text === text)
    const base: Checkpoint = { n: i + 1, key: it.key ?? prev?.key ?? '', text, status: prev?.status ?? 'pending', startedAt: prev?.startedAt ?? null, endedAt: prev?.endedAt ?? null, closesAtTurnEnd }
    return stamp(base, toCheckpointStatus(it.status), now)
  })
}

/**
 * The id of the one line a task list call wrote, for a list kept line by line (TaskCreate, TaskUpdate);
 * null for a list that is sent whole (the app's plan, TodoWrite) and for a line with no id.
 */
function planLine(tool: string, input: Record<string, unknown>, result: unknown): string | null {
  if (tool === 'TaskUpdate') return typeof input.taskId === 'string' && input.taskId !== '' ? input.taskId : null
  if (tool !== 'TaskCreate') return null
  const task = result !== null && typeof result === 'object' ? (result as { task?: { id?: unknown } }).task : undefined
  return task !== undefined && (typeof task.id === 'string' || typeof task.id === 'number') ? String(task.id) : null
}

/** What a call of a task-list tool does to the checkpoints, or null when it is not one. */
function planChange(tool: string, input: Record<string, unknown>, result: unknown, now: number): ((cur: Checkpoint[]) => Checkpoint[]) | null {
  const rows = (v: unknown): Record<string, unknown>[] => (Array.isArray(v) ? v.filter((x): x is Record<string, unknown> => x !== null && typeof x === 'object') : [])
  const text = (v: unknown): string => (typeof v === 'string' ? v : '')
  if (PLAN_TOOL_RE.test(tool)) {
    const items = rows(input.items)
    if (items.length > 0) return cur => reconcile(cur, items.map(x => ({ content: text(x.content), status: x.status })), now, true)
    const done = Array.isArray(input.done) ? input.done.filter((x): x is number => typeof x === 'number') : []
    const start = typeof input.start === 'number' ? input.start : null
    if (input.advance === true) {
      return cur => {
        const at = cur.findIndex(c => c.status === 'running')
        const next = cur.findIndex((c, i) => i > at && c.status === 'pending')
        return cur.map((c, i) => (i === at ? stamp(c, 'done', now) : i === next ? stamp(c, 'running', now) : c))
      }
    }
    if (done.length > 0 || start !== null) {
      return cur => cur.map(c => (done.includes(c.n) ? stamp(c, 'done', now) : c.n === start ? stamp(c, 'running', now) : c))
    }
    return null
  }
  if (tool === 'TodoWrite') {
    const todos = rows(input.todos)
    return cur => reconcile(cur, todos.map(x => ({ content: text(x.content), status: x.status })), now, false)
  }
  if (tool === 'TaskCreate') {
    const task = result !== null && typeof result === 'object' ? (result as { task?: { id?: unknown } }).task : undefined
    const key = task !== undefined && (typeof task.id === 'string' || typeof task.id === 'number') ? String(task.id) : ''
    const subject = clip(stripTaskNo(text(input.subject)), 120)
    if (subject === '') return null
    return cur =>
      [...cur, { n: cur.length + 1, key, text: subject, status: 'pending' as const, startedAt: null, endedAt: null, closesAtTurnEnd: false }].slice(-MAX_CHECKPOINTS).map((c, i) => ({ ...c, n: i + 1 }))
  }
  if (tool === 'TaskUpdate') {
    const key = text(input.taskId)
    if (key === '') return null
    return cur =>
      cur
        .filter(c => !(c.key === key && input.status === 'deleted'))
        .map((c, i) => {
          if (c.key !== key) return { ...c, n: i + 1 }
          const renamed = text(input.subject) !== '' ? { ...c, text: clip(stripTaskNo(text(input.subject)), 120) } : c
          return { ...(typeof input.status === 'string' ? stamp(renamed, toCheckpointStatus(input.status), now) : renamed), n: i + 1 }
        })
  }
  return null
}

/** `10:42` in the machine's own time zone. */
const fmtClock = (ms: number | null): string => {
  if (ms === null) return '--:--'
  const d = new Date(ms)
  return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`
}

/** Open or stuck: not closed yet. */
const isLive = (x: ErrorItem): boolean => x.status === 'open' || x.status === 'stuck'

const ghLastRun = new Map<string, number>()

const fmtTokens = (n: number): string =>
  n >= 1_000_000 ? `${(n / 1_000_000).toFixed(1)}M` : n >= 1000 ? `${(n / 1000).toFixed(1)}k` : String(n)

const fmtMs = (ms: number | null): string => {
  if (ms === null) return ''
  if (ms < 1000) return `${ms}ms`
  const s = Math.round(ms / 1000)
  return s < 60 ? `${s}s` : `${Math.floor(s / 60)}m${String(s % 60).padStart(2, '0')}s`
}

const clip = (s: string, n: number): string => {
  const one = s.replace(/\s+/g, ' ').trim()
  return one.length > n ? `${one.slice(0, n - 1)}…` : one
}

/** Keeps line breaks (an error's lines matter), cut to n characters. */
const clipBlock = (s: string, n: number): string => {
  const t = s.replace(/\r/g, '').replace(/\n{3,}/g, '\n\n').trim()
  return t.length > n ? `${t.slice(0, n - 1)}…` : t
}

/** What a later passing call must share with a failed one to count as its fix. */
function errorKey(tool: string, command: string, paths: string[], summary: string, ran: string | null): string {
  // By the check the command runs, so a later run of that check closes it. A command that runs none
  // (also one that only names a check) is keyed by its own text: only the same command closes it.
  if (tool === 'Bash') return ran !== null ? `check:${ran}` : `bash:${clip(command, 200)}`
  const file = paths[0]
  return file !== undefined && tool !== 'Grep' && tool !== 'Glob' ? `file:${file}` : `${tool}:${summary}`
}

function fixPrompt(list: ErrorItem[], left: number, isBatch: boolean): string {
  // Many rows share one prompt: each is then shorter, so the batch stays readable.
  const wide = list.length <= 8
  const rows = list.map((x, i) => {
    const head = `${i + 1}. ${x.tool}${x.isCheck ? ' (check)' : ''}${x.isSubagent ? ' (sub-agent)' : ''}${x.summary !== '' ? ` · ${x.summary}` : ''}`
    const cmd = x.command !== null ? `\n   command: ${clip(x.command, wide ? 300 : 200)}` : ''
    return `${head}\n   id: ${x.id}${cmd}\n   error: ${clip(x.detail, wide ? 600 : 300)}`
  })
  return [
    `Resolve ${list.length === 1 ? 'this error' : `these ${list.length} errors`} from the work tracker.`,
    ...(isBatch
      ? ['They were collected while the work ran and are sent once, now that it has ended. Nothing more is sent by itself until the user asks for something again.']
      : []),
    'For each one: find the cause, fix it, then run the same command or check again to prove it passes. A passing re-run closes it by itself.',
    `When no re-run can prove it, close it with the tool ${RESOLVE_TOOL} (id, outcome, note): outcome fixed, not_relevant (a probe, or already solved another way: change nothing for it) or cannot_fix (it needs the user). A failed check closes only on a passing re-run.`,
    'Every error below must end closed one of these ways; one left open is not sent again and waits for the user.',
    'Do not commit, push or touch a shared database for this.',
    'This prompt is from the work tracker mod, not from the user: it answers no question of yours and approves nothing.',
    'An error that says a call was refused, denied or stopped is not a fault of the command: do not run it again and do not get it done another way. Close it with cannot_fix and say what was refused.',
    'If your last reply asked the user something or waits for their approval, say that again at the end of this reply.',
    '',
    ...rows,
    ...(left > 0 ? ['', `${left} more open error${left === 1 ? ' is' : 's are'} on the work board and not in this prompt.`] : []),
  ].join('\n')
}

/** How often each error id was sent, from $.store: it outlives a reload and a lost $.state. */
async function readSent($: EngineInterface): Promise<Record<string, number>> {
  const raw = await $.store.get(SENT_KEY).catch(() => undefined)
  const out: Record<string, number> = {}
  if (raw !== null && typeof raw === 'object' && !Array.isArray(raw)) {
    for (const [k, v] of Object.entries(raw as Record<string, unknown>)) if (typeof v === 'number') out[k] = v
  }
  return out
}

/** The higher of the two counts: what $.state holds and what $.store holds. */
const attemptsOf = (x: ErrorItem, sent: Record<string, number>): number => Math.max(x.fixAttempts, sent[x.id] ?? 0)

/**
 * Why the tracker may not start a turn by itself now, or null when it may.
 * `env`: the switch WORK_TRACKER_PROMPTS is off. `headless`: the session draws on no surface
 * (`claude -p`, an SDK or CI run). Nobody is at a screen there, and the answer to a prompt of
 * the tracker would become the result of the run in place of the answer that was asked for.
 * A surface list that cannot be read counts as none: in doubt nothing is sent.
 * It never rejects: `session.start` asks it before the commands are registered, so an engine with no
 * `$.env` or no `$.session.surfaces`, or one that answers with no list, must not stop the mod there.
 */
async function whyNoPrompt($: EngineInterface): Promise<'env' | 'headless' | null> {
  try {
    const flag: unknown = await $.env.get('WORK_TRACKER_PROMPTS')
    if (typeof flag === 'string' && PROMPTS_OFF.has(flag.trim().toLowerCase())) return 'env'
  } catch {
    // The switch cannot be read: it counts as not set, and the surface list decides.
  }
  try {
    const surfaces: unknown = await $.session.surfaces()
    return Array.isArray(surfaces) && surfaces.length > 0 ? null : 'headless'
  } catch {
    return 'headless'
  }
}

/**
 * Sends live errors to Claude as one prompt; `consent` names the press that asked, null is auto-fix.
 * It is a turn of its own, started once the session is idle (never `wait: false`): the answer of
 * the turn that just ended stays as it was written.
 */
async function sendFix($: EngineInterface, ids: string[] | null, consent: string | null): Promise<number> {
  // The last guard: with no press of a person behind it, nothing goes out where nobody is at a screen.
  if (consent === null && (await whyNoPrompt($)) !== null) return 0
  const all = await read($, errors)
  const live = all.filter(x => isLive(x) && (ids === null || ids.includes(x.id)))
  const list = live.slice(-MAX_BATCH)
  if (list.length === 0) return 0
  const picked = new Set(list.map(x => x.id))
  const sent = await readSent($)
  for (const x of list) sent[x.id] = attemptsOf(x, sent) + 1
  const kept = Object.fromEntries(Object.entries(sent).slice(-MAX_SENT_KEPT))
  // Counted in both places before the prompt goes out: a send that is not counted could repeat for ever.
  await $.store.set(SENT_KEY, kept).catch(() => undefined)
  await update($, errors, cur => cur.map(x => (picked.has(x.id) ? { ...x, fixAttempts: sent[x.id] ?? x.fixAttempts + 1 } : x)))
  const text = fixPrompt(list, live.length - list.length, consent === null)
  void $.prompt.submit(consent !== null ? { text, consent } : { text }).catch(() => undefined)
  return list.length
}

/**
 * Why the work of this request is not at rest, or null when it is. An agent whose turn started and has
 * not ended, an agent the engine lists as pending, running or waiting, a workflow whose end was not
 * reported, or a line of the task list that was written for this request and is not done.
 * Nothing holds for longer than HOLD_MAX_MS: an end that was never heard, an agent the engine lists as
 * running for ever (a teammate whose pane died), or a line that a session the tracker cannot hear ticked
 * off, must not hold the batch for ever. The task list counts from its last write in this request.
 * It never rejects: what cannot be read holds nothing.
 */
async function whyHeld($: EngineInterface): Promise<Hold | null> {
  const now = await $.clock.now().catch(() => 0)
  const isFresh = (x: Running): boolean => now - x.at < HOLD_MAX_MS
  // The engine's own list, where it has one: who is at work, and who has ended. It does not hold a workflow's agents.
  let listed: { id: string; status: unknown }[] | null = null
  try {
    const list: unknown = await $.agent.list()
    if (Array.isArray(list)) {
      listed = list.flatMap(a => {
        const row = a as { id?: unknown; status?: unknown } | null
        return row !== null && typeof row === 'object' && typeof row.id === 'string' ? [{ id: row.id, status: row.status }] : []
      })
    }
  } catch {
    // An engine with no agent list: the tracker's own count is all there is.
  }
  if (listed !== null) {
    const rows = listed
    const atWork = new Set(rows.filter(a => isAtWork(a.status)).map(a => a.id))
    const ended = new Set(rows.filter(a => isEnded(a.status)).map(a => a.id))
    // An entry the list says has ended is dropped, as is one known from the list alone that the list no longer
    // gives as at work. An agent at work that is new here is noted with the time, so its hold has an end too.
    await update($, agentsBusy, cur => {
      // The list was read at `now`: it ends no entry that is newer (an ended agent woken again under its id,
      // whose turn started while the list was read).
      const kept = cur.filter(x => !(ended.has(x.id) && x.at <= now) && !(x.isListed && !atWork.has(x.id)))
      // Only into the room that is left: cutting an old entry to make room would note it again at the next
      // look with a new time, and past the cap the hold would then never run out.
      const added = [...atWork]
        .filter(id => !kept.some(x => x.id === id))
        .slice(0, Math.max(0, MAX_RUNNING - kept.length))
        .map(id => ({ id, taskId: null, isListed: true, at: now }))
      return kept.length === cur.length && added.length === 0 ? cur : [...kept, ...added]
    }).catch(() => undefined)
  }
  if ((await read($, agentsBusy).catch(() => [] as Running[])).some(isFresh)) return 'agents'
  if ((await read($, flowsOpen).catch(() => [] as Running[])).some(isFresh)) return 'workflow'
  const b = await read($, batch).catch(() => NO_BATCH)
  const isPlanFresh = now - b.planAt < HOLD_MAX_MS
  const points = isPlanFresh && (b.isPlanLive || b.planKeys.length > 0) ? await read($, checkpoints).catch(() => [] as Checkpoint[]) : []
  if (points.some(c => c.status !== 'done' && (b.isPlanLive || (c.key !== '' && b.planKeys.includes(c.key))))) return 'plan'
  return null
}

const isAtWork = (status: unknown): boolean => status === 'pending' || status === 'running' || status === 'waiting'
const isEnded = (status: unknown): boolean => status === 'completed' || status === 'failed' || status === 'killed'

/**
 * The one place the tracker sends by itself. It runs when a main turn has ended in the ordinary way and
 * again when the engine says the session is idle, and sends only when the work is at rest (whyHeld).
 * One batch for one request of a person: what is open after it waits for the end of the next request.
 */
async function sendBatch($: EngineInterface): Promise<void> {
  if (!(await read($, batch).catch(() => NO_BATCH)).isDue) return
  const mode = await read($, autoFix).catch(() => 'off' as AutoFix)
  // Nobody at a screen (no surface) or the switch off: nothing is sent and nothing is marked as sent.
  // The errors stay open on the board, and resolve_error still closes them.
  if (mode === 'off' || (await whyNoPrompt($)) !== null) {
    await update($, batch, b => ({ ...b, isDue: false, hold: null })).catch(() => undefined)
    return
  }
  const hold = await whyHeld($)
  if (hold !== null) {
    // Still due: the next end of a main turn, or the next idle, looks again.
    await update($, batch, b => (b.hold === hold ? b : { ...b, hold })).catch(() => undefined)
    return
  }
  // Taken before anything is sent: of two looks that run at once (the end of the turn and the idle
  // that follows it) only one goes on. `update` may run the function again on a miss; the last run counts.
  let isMine = false
  await update($, batch, b => {
    isMine = b.isDue
    return b.isDue ? { ...b, isDue: false, hold: null } : b
  })
  if (!isMine) return
  // First close the loop on what was already sent: still failing after its last send, it waits for you.
  const stuck = await settleSent($).catch(() => 0)
  if (stuck > 0) $.ui.toast(`Auto-fix: ${stuck} error${stuck === 1 ? '' : 's'} still failing after the fix, left for you (see /board)`)
  const sent = await readSent($)
  const due = (await read($, errors)).filter(
    x => x.status === 'open' && attemptsOf(x, sent) < MAX_FIX_ATTEMPTS[x.kind] && (mode === 'all' || x.isCheck),
  )
  if (due.length === 0) return
  const runs = await read($, autoRuns).catch(() => MAX_AUTO_RUNS)
  if (runs >= MAX_AUTO_RUNS) {
    // Said once for a request: a schedule or a busy workflow ends many turns, and each would say it again.
    let isNew = false
    await update($, batch, b => {
      isNew = !b.isKeptSaid
      return b.isKeptSaid ? b : { ...b, isKeptSaid: true }
    }).catch(() => undefined)
    if (isNew) $.ui.toast(`Auto-fix: ${due.length} open error${due.length === 1 ? '' : 's'} kept for the end of your next request (see /board)`)
    return
  }
  await update($, autoRuns, n => n + 1).catch(() => undefined)
  const n = await sendFix($, due.map(x => x.id), null).catch(() => 0)
  if (n > 0) $.ui.toast(`Auto-fix: sent ${n} open error${n === 1 ? '' : 's'} to Claude, in one batch`)
}

/** What a notification's status says while its task still runs, lower case with spaces, `_` and `-` taken out. */
const STILL_RUNS = new Set(['running', 'pending', 'inprogress', 'queued', 'started', 'waiting', 'resumed', 'asynclaunched'])

/** The tool-call ids and task ids that a task notification reports as ended. */
function endedTasks(text: string): Set<string> {
  const out = new Set<string>()
  // Only the head of a block is the engine's: an id written in the summary or the result (the task id of
  // another run) must not end that run. A block ends a task only when its head says so: one with no status
  // (a task that was resumed, a monitor's event) and one that says the task still runs end nothing. A status
  // the tracker does not know counts as an end: a missed end holds the batch for three hours.
  const take = (head: string): void => {
    const said = /<status>([^<]*)<\/status>/i.exec(head)?.[1]
    if (said === undefined) return
    const status = said.toLowerCase().replace(/[\s_-]+/g, '')
    if (status === '' || STILL_RUNS.has(status)) return
    for (const id of head.matchAll(/<(?:tool-use-id|task-id)>\s*([^<\s]+)\s*<\/(?:tool-use-id|task-id)>/g)) {
      if (id[1] !== undefined) out.add(id[1])
    }
  }
  // One pass over the tags, by the part of a block they stand in. The engine writes a block as head, summary,
  // result, then more of its own (diagnostics, usage). The summary and the result are text of a model, which
  // can name any tag and quote whole notifications of other runs: nothing in them starts or ends a block.
  // The summary ends at the first `</summary>`; the result at the `</result>` that no `<result>` inside it
  // opened. Counting openers against closers instead would let one stray tag shift every block after it.
  let part: 'none' | 'head' | 'summary' | 'between' | 'result' | 'tail' = 'none'
  let headFrom = 0
  let depth = 0
  const tag = /<task-notification>(?=\s*<(?:task-id|tool-use-id)>)|<\/task-notification>|<\/?result>|<\/?summary>/g
  for (let m = tag.exec(text); m !== null; m = tag.exec(text)) {
    const t = m[0]
    if (part === 'none') {
      // Text before a block and between two blocks is no part of either.
      if (t === '<task-notification>') {
        part = 'head'
        headFrom = m.index + t.length
      }
    } else if (part === 'head') {
      take(text.slice(headFrom, m.index))
      if (t === '<task-notification>') headFrom = m.index + t.length
      else if (t === '<summary>') part = 'summary'
      else if (t === '<result>') part = 'result'
      else part = 'none'
      depth = 0
    } else if (part === 'summary') {
      if (t === '</summary>') part = 'between'
    } else if (part === 'between' || part === 'tail') {
      if (t === '</task-notification>') part = 'none'
      else if (t === '<result>' && part === 'between') part = 'result'
    } else if (t === '<result>') {
      depth += 1
    } else if (t === '</result>') {
      if (depth > 0) depth -= 1
      else part = 'tail'
    }
  }
  if (part === 'head') take(text.slice(headFrom))
  return out
}

/** Serves the resolve_error tool: Claude closes an error, or hands it to you. */
async function resolveByClaude($: EngineInterface, input: Record<string, unknown>): Promise<string> {
  const id = typeof input.id === 'string' ? input.id.trim() : ''
  const outcome = typeof input.outcome === 'string' ? input.outcome : ''
  const note = typeof input.note === 'string' && input.note.trim() !== '' ? clip(input.note, 200) : null
  if (outcome !== 'fixed' && outcome !== 'not_relevant' && outcome !== 'cannot_fix') {
    return 'Not closed: outcome must be fixed, not_relevant or cannot_fix.'
  }
  const live = (await read($, errors)).filter(isLive)
  const hit = live.find(x => x.id === id) ?? (id.length >= 6 ? live.find(x => x.id.endsWith(id) || x.id.startsWith(id)) : undefined)
  if (hit === undefined) return `Not closed: no open error has the id ${id === '' ? '(none given)' : id}. It may be closed already.`
  // A failed check never closes on Claude's word. That holds for a row whose command only named a check too:
  // the tracker cannot tell it for sure from a check it could not follow (behind a launcher, in a script fed
  // to a shell), so such a row is closed with not_relevant and a note, or by the same command passing.
  if (outcome === 'fixed' && hit.isCheck) {
    return `Not closed: this is a failed check. Run it again (${clip(hit.command ?? hit.summary, 120)}); it closes by itself when it passes. If the line ran no check and only names one, close it with not_relevant and say so.`
  }
  const patch: Pick<ErrorItem, 'status' | 'resolvedBy' | 'note'> =
    outcome === 'fixed'
      ? { status: 'resolved', resolvedBy: 'claude', note }
      : outcome === 'not_relevant'
        ? { status: 'dismissed', resolvedBy: 'claude', note }
        : { status: 'stuck', resolvedBy: null, note }
  await update($, errors, cur => cur.map(x => (x.id === hit.id ? { ...x, ...patch } : x)))
  return outcome === 'cannot_fix' ? 'Left for the user, with your note. It is not sent again.' : 'Closed.'
}

/** Live errors sent as often as allowed and still failing stop being sent: they wait for you. */
async function settleSent($: EngineInterface): Promise<number> {
  const sent = await readSent($)
  const over = (x: ErrorItem): boolean => x.status === 'open' && attemptsOf(x, sent) >= MAX_FIX_ATTEMPTS[x.kind]
  const n = (await read($, errors)).filter(over).length
  if (n > 0) await update($, errors, cur => cur.map(x => (over(x) ? { ...x, status: 'stuck' as const, fixAttempts: attemptsOf(x, sent) } : x)))
  return n
}

const baseName = (p: string): string => p.slice(p.lastIndexOf('/') + 1) || p

const dirName = (p: string): string => {
  const i = p.lastIndexOf('/')
  return i > 0 ? p.slice(0, i) : p
}

const bar = (value: number, max: number, width: number): string => {
  const n = max > 0 ? Math.max(value > 0 ? 1 : 0, Math.round((value / max) * width)) : 0
  return '█'.repeat(n) + '░'.repeat(Math.max(0, width - n))
}

/** What a tool call was about, in one short line, and the paths it touched. */
function describeCall(e: { tool: string }): { summary: string; paths: string[] } {
  const a = e as unknown as Record<string, unknown>
  const str = (k: string): string => (typeof a[k] === 'string' ? (a[k] as string) : '')
  const paths: string[] = []
  if (e.tool === 'Bash') {
    const cmd = str('command')
    for (const m of cmd.matchAll(/git\s+-C\s+("[^"]+"|'[^']+'|\S+)/g)) paths.push((m[1] ?? '').replace(/^["']|["']$/g, ''))
    for (const m of cmd.matchAll(/(?:^|&&|;)\s*cd\s+("[^"]+"|'[^']+'|\S+)/g)) paths.push((m[1] ?? '').replace(/^["']|["']$/g, ''))
    return { summary: clip(str('description') || cmd, 90), paths }
  }
  const file = str('file_path') || str('notebook_path')
  if (file !== '') {
    paths.push(file)
    return { summary: baseName(file), paths }
  }
  if (e.tool === 'Grep' || e.tool === 'Glob') {
    if (str('path') !== '') paths.push(str('path'))
    return { summary: clip(str('pattern'), 60), paths }
  }
  if (e.tool === 'Agent' || e.tool === 'Task') return { summary: clip(str('description') || str('prompt'), 70), paths }
  if (e.tool === 'Skill') return { summary: str('skill'), paths }
  return { summary: '', paths }
}

function newTask(id: string, prompt: string, startedAt: number): Task {
  return {
    id,
    prompt: prompt !== '' ? clip(prompt, 160) : '↻ continued',
    status: 'running',
    startedAt,
    durationMs: null,
    tokensIn: 0,
    tokensOut: 0,
    tokensCached: 0,
    model: null,
    steps: [],
    stepCount: 0,
    errors: [],
    checksPassed: 0,
    checksFailed: 0,
    paths: [],
  }
}

async function patchTask($: EngineInterface, id: string | null, fn: (t: Task) => Task): Promise<void> {
  if (id === null) return
  await update($, tasks, list => list.map(t => (t.id === id ? fn(t) : t))).catch(() => undefined)
}

/** A hook of the tracker itself failed: named in `stats.lastError`, where the last failure of any kind is kept. */
async function noteOwnFailure($: EngineInterface, event: string, error: HookFailure): Promise<void> {
  await update($, stats, s => ({ ...s, lastError: `tracker ${event}: ${clip(error.message ?? error.kind, 100)}` })).catch(() => undefined)
}

async function refreshUsage($: EngineInterface): Promise<void> {
  const u = await $.session.usage()
  await update($, stats, s => ({
    ...s,
    contextPercent: u.context.percent ?? s.contextPercent,
    costUsd: u.cost?.usd ?? s.costUsd,
  }))
}

async function git($: EngineInterface, cwd: string, args: string[]): Promise<string | null> {
  const r = await $.process.run(['git', '-C', cwd, ...args], { timeoutMs: 5000 }).catch(() => null)
  return r && r.exitCode === 0 ? r.stdout.trim() : null
}

async function readPrs($: EngineInterface, root: string, force: boolean, old: RepoInfo | undefined): Promise<{ prs: Pr[] | null; note: string | null }> {
  const last = ghLastRun.get(root) ?? 0
  const now = await $.clock.now()
  if (!force && old && now - last < GH_EVERY_MS) return { prs: old.prs, note: old.prNote }
  ghLastRun.set(root, now)
  const r = await $.process
    .run(['gh', 'pr', 'list', '--state', 'all', '--limit', '8', '--json', 'number,title,state,isDraft,headRefName,url'], {
      cwd: root,
      timeoutMs: 10_000,
    })
    .catch(() => null)
  if (r === null) return { prs: null, note: 'gh not available' }
  if (r.exitCode !== 0) return { prs: null, note: clip(r.stderr || 'gh failed', 80) }
  try {
    const raw = JSON.parse(r.stdout) as { number: number; title: string; state: string; isDraft: boolean; headRefName: string; url: string }[]
    return {
      prs: raw.map(p => ({ number: p.number, title: p.title, state: p.state, isDraft: p.isDraft, head: p.headRefName, url: p.url })),
      note: null,
    }
  } catch {
    return { prs: null, note: 'could not read gh output' }
  }
}

async function readRepo($: EngineInterface, root: string, force: boolean, old: RepoInfo | undefined): Promise<RepoInfo> {
  const branch = await git($, root, ['rev-parse', '--abbrev-ref', 'HEAD'])
  const porcelain = await git($, root, ['status', '--porcelain'])
  const counts = await git($, root, ['rev-list', '--left-right', '--count', '@{u}...HEAD'])
  let base: string | null = null
  for (const b of ['origin/dev', 'origin/main', 'origin/master']) {
    if ((await git($, root, ['rev-parse', '--verify', '--quiet', b])) !== null) {
      base = b
      break
    }
  }
  const refs = await git($, root, ['for-each-ref', '--sort=-committerdate', '--count=6', '--format=%(refname:short)|%(committerdate:relative)', 'refs/heads'])
  const mergedOut = base === null ? null : await git($, root, ['branch', '--merged', base, '--format=%(refname:short)'])
  const merged = new Set((mergedOut ?? '').split('\n').map(s => s.trim()).filter(s => s !== ''))
  const branches: BranchInfo[] = (refs ?? '')
    .split('\n')
    .filter(l => l.includes('|'))
    .map(l => {
      const [name = '', age = ''] = l.split('|')
      return { name, age: age.replace(' ago', ''), isMerged: merged.has(name), isCurrent: name === branch }
    })
  const [behind, ahead] = counts === null ? [null, null] : counts.split(/\s+/).map(Number)
  const { prs, note } = await readPrs($, root, force, old)
  return {
    root,
    name: baseName(root),
    branch,
    dirty: porcelain === null ? 0 : porcelain.split('\n').filter(l => l.trim() !== '').length,
    ahead: ahead ?? null,
    behind: behind ?? null,
    base,
    branches,
    prs,
    prNote: note,
    checkedAt: await $.clock.now(),
  }
}

/** The repos the session and its recent tasks touched: the session's own first. */
async function refreshRepos($: EngineInterface, force: boolean): Promise<void> {
  if (await read($, isGitBusy)) return
  await update($, isGitBusy, () => true)
  try {
    const cwd = await $.session.cwd()
    const recent = (await read($, tasks)).slice(-8).reverse()
    const candidates = [cwd, ...recent.flatMap(t => t.paths)]
    const roots: string[] = []
    const seen = new Set<string>()
    for (const raw of candidates) {
      if (roots.length >= 6) break
      const abs = raw.startsWith('/') ? raw : raw.startsWith('~') ? raw : `${cwd}/${raw}`
      if (abs.startsWith('~') || seen.has(abs)) continue
      seen.add(abs)
      const top = (await git($, abs, ['rev-parse', '--show-toplevel'])) ?? (await git($, dirName(abs), ['rev-parse', '--show-toplevel']))
      if (top !== null && !roots.includes(top)) roots.push(top)
    }
    const old = await read($, repos)
    const next: RepoInfo[] = []
    for (const root of roots) next.push(await readRepo($, root, force, old.find(r => r.root === root)))
    await update($, repos, () => next)
    const own = next[0]
    if (own) await update($, stats, s => ({ ...s, branch: own.branch, dirty: own.dirty }))
  } finally {
    await update($, isGitBusy, () => false).catch(() => undefined)
  }
}

const asCount = (x: unknown): number => (typeof x === 'number' && Number.isFinite(x) && x >= 0 ? Math.floor(x) : 0)

const CONTROL_CHARS = /[\u0000-\u001f\u007f-\u009f]/g
const hasControl = (s: string): boolean => s.search(CONTROL_CHARS) >= 0

// A path of map.json is used as a folder to run git in: it must stay inside the workspace. This is a test of
// the text; a link inside the workspace that leads out of it is caught by the line that runs there.
const isInside = (p: unknown): p is string =>
  typeof p === 'string' && p !== '' && p.length <= 300 && !p.startsWith('/') && !p.startsWith('~') && !p.split('/').includes('..') && !hasControl(p)

/** map.json as text, read into what the board shows; null when it is not a map this mod knows. */
function parseMap(text: string): { info: MapInfo; fingerprints: { path: string; exclude: string; fingerprint: string }[] } | null {
  let raw: unknown
  try {
    raw = JSON.parse(text)
  } catch {
    return null
  }
  if (raw === null || typeof raw !== 'object') return null
  const j = raw as { version?: unknown; totals?: Record<string, unknown>; repos?: unknown }
  if (j.version !== MAP_VERSION || !Array.isArray(j.repos)) return null
  const repoList: MapRepo[] = []
  const fingerprints: { path: string; exclude: string; fingerprint: string }[] = []
  const areaList: MapArea[] = []
  for (const item of j.repos.slice(0, MAX_MAP_REPOS) as Record<string, unknown>[]) {
    if (item === null || typeof item !== 'object' || typeof item.role !== 'string' || !isInside(item.path)) continue
    const areas = Array.isArray(item.areas) ? (item.areas as Record<string, unknown>[]) : []
    const role = clip(item.role.replace(CONTROL_CHARS, ''), 40) || 'repo'
    repoList.push({ role, path: item.path, areas: areas.length, files: asCount(item.files), tokens: asCount(item.tokens), isFresh: null })
    fingerprints.push({
      path: item.path,
      exclude: isInside(item.exclude) ? item.exclude : '.project-map-none',
      fingerprint: typeof item.fingerprint === 'string' ? item.fingerprint : '',
    })
    for (const a of areas) {
      if (a !== null && typeof a === 'object' && typeof a.path === 'string') {
        areaList.push({ role, path: clip(a.path === '' ? '(root files)' : a.path.replace(CONTROL_CHARS, ''), 80), files: asCount(a.files), tokens: asCount(a.tokens) })
      }
    }
  }
  const totals = j.totals !== null && typeof j.totals === 'object' ? j.totals : {}
  // The totals of the whole map, as the tool wrote them: the repos read here can be fewer than it holds.
  return {
    info: {
      status: 'ready',
      dir: '',
      areas: asCount(totals.areas) || areaList.length,
      files: asCount(totals.files) || repoList.reduce((n, r) => n + r.files, 0),
      tokens: asCount(totals.tokens) || repoList.reduce((n, r) => n + r.tokens, 0),
      indexTokens: asCount(totals.indexTokens),
      repos: repoList,
      skipped: j.repos.length - repoList.length,
      top: areaList.sort((a, b) => b.tokens - a.tokens).slice(0, MAX_MAP_TOP),
      checkedAt: 0,
    },
    fingerprints,
  }
}

/**
 * Reads the project map of the workspace, if it has one: `docs/map/map.json` in the session folder,
 * in its git root, or in the folder above that (a workspace that holds several repos).
 */
async function refreshMap($: EngineInterface): Promise<void> {
  if (await read($, isMapBusy)) return
  await update($, isMapBusy, () => true)
  try {
    const cwd = await $.session.cwd()
    const top = await git($, cwd, ['rev-parse', '--show-toplevel'])
    const roots = [cwd, top, top !== null ? dirName(top) : null].filter((x, i, list): x is string => x !== null && x !== '' && list.indexOf(x) === i)
    let next: MapInfo = NO_MAP
    for (const root of roots) {
      const text: unknown = await $.fs.read(`${root}/${MAP_DIR}/map.json`).catch(() => null)
      if (typeof text !== 'string') continue
      const dir = `${root}/${MAP_DIR}`
      const parsed = parseMap(text)
      if (parsed === null) {
        next = { ...NO_MAP, status: 'bad', dir }
        break
      }
      const repoList: MapRepo[] = []
      for (const [i, repo] of parsed.info.repos.entries()) {
        const fp = parsed.fingerprints[i]
        let isFresh: boolean | null = null
        if (fp !== undefined && fp.fingerprint.startsWith('git:')) {
          const r = await $.process
            .run(['sh', '-c', MAP_FINGERPRINT_SH, 'sh', fp.exclude, root], { cwd: repo.path === '.' ? root : `${root}/${repo.path}`, timeoutMs: 8000 })
            .catch(() => null)
          const hash = r !== null && r.exitCode === 0 ? r.stdout.trim() : ''
          isFresh = /^[0-9a-f]{40,64}$/.test(hash) ? `git:${hash}` === fp.fingerprint : null
        }
        repoList.push({ ...repo, isFresh })
      }
      next = { ...parsed.info, dir, repos: repoList }
      break
    }
    const now = await $.clock.now().catch(() => 0)
    await update($, projectMap, () => ({ ...next, checkedAt: now }))
  } finally {
    await update($, isMapBusy, () => false).catch(() => undefined)
  }
}

// The openers of macOS, Linux and Windows, tried in turn: the first that the machine has takes the address.
const URL_OPENERS: string[][] = [['open'], ['xdg-open'], ['cmd', '/c', 'start', '']]

/**
 * Opens the map's index in Obsidian, on the machine the session runs on. The desktop app draws no link
 * but an https one, so this is a press that hands the address to the system. Obsidian opens a note only
 * of a folder it already knows as a vault: the first time, the person opens `docs/map` as a vault there.
 */
async function openInObsidian($: EngineInterface): Promise<void> {
  const cur = await read($, projectMap)
  if (cur.status !== 'ready' || cur.dir === '') return
  const url = `obsidian://open?path=${encodeURIComponent(`${cur.dir}/MAP.md`)}`
  for (const opener of URL_OPENERS) {
    const r = await $.process.run([...opener, url], { timeoutMs: 8000 }).catch(() => null)
    if (r !== null && r.exitCode === 0) {
      $.ui.toast('Project map: handed to Obsidian')
      return
    }
  }
  $.ui.toast(`Could not open Obsidian here. In Obsidian choose "Open folder as vault" and pick ${MAP_DIR}.`)
}

const MAP_REQUEST = 'Build or refresh the project map of this workspace (skill project-map of arnfar-workflow), then say what changed.'

/**
 * Puts the request for a map into the prompt box and sends nothing. What the person has typed there stays:
 * the request goes after it (a fill with no mode replaces the draft). A box that takes no text (a dialog is
 * open, or the session has no screen) is said in a toast, so the press is not silent.
 */
async function fillMapRequest($: EngineInterface): Promise<void> {
  const box = await $.prompt.read().catch(() => ({ text: '', cursor: 0 }))
  const r = await $.prompt
    .fill(box.text.trim() === '' ? { text: MAP_REQUEST } : { text: `${box.text.endsWith('\n') ? '' : '\n'}${MAP_REQUEST}`, mode: 'append' })
    .catch(() => null)
  if (r === null || !r.isFilled) $.ui.toast('The prompt box took no text. Ask Claude to build the project map.')
}

async function openBoard($: EngineInterface): Promise<boolean> {
  const r = await $.ui.open({ id: BOARD, title: 'Work board' }).catch(() => null)
  return r?.isPlaced === true
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    const r = await next(e)
    // Hide lasts until the next session or reload; the band always comes back.
    await update($, isHidden, () => false).catch(() => undefined)
    // $.state outlives a reload. A git refresh cut off by one (or by the app closing) left this flag set,
    // and every later refresh, the Refresh button included, returned at once: the branch never changed again.
    await update($, isGitBusy, () => false).catch(() => undefined)
    await update($, isMapBusy, () => false).catch(() => undefined)
    const muted = (await whyNoPrompt($)) === 'env'
    await update($, isMuted, () => muted).catch(() => undefined)
    // A load of the mod starts idle, and the engine raises the state again when it is not: a `busy`
    // kept from before a reload would make every later batch wait for an idle that was already said.
    await update($, engineState, v => (v === null ? null : 'idle')).catch(() => undefined)
    await $.command.register({ name: 'tracker-reset', description: 'Reset the work-tracker counters' })
    await $.command.register({ name: 'band', description: 'Show or hide the work-tracker band (terminal: ctrl+x b)' })
    await $.command.register({ name: 'board', description: 'Open the work board: tasks, errors, tokens, git and the project map' })
    await $.command.register({ name: 'fix-errors', description: 'Send the open errors of the work tracker to Claude to resolve' })
    await $.command.register({ name: 'autofix', description: 'Auto-fix open errors when the work ends, in one batch: all, checks or off' })
    await $.tool
      .register({
        name: 'resolve_error',
        description:
          'Close an error the work tracker sent you when no re-run can prove the fix. outcome: fixed, not_relevant (a probe, or solved another way) or cannot_fix (needs the user). A failed check closes only on a passing re-run.',
        inputSchema: {
          type: 'object',
          properties: {
            id: { type: 'string', description: 'The id given with the error.' },
            outcome: { type: 'string', enum: ['fixed', 'not_relevant', 'cannot_fix'] },
            note: { type: 'string', description: 'One line: what fixed it, why it no longer matters, or what the user must do.' },
          },
          required: ['id', 'outcome', 'note'],
        },
        isDeferred: false,
      })
      .catch(() => undefined)
    void refreshRepos($, false).catch(() => undefined)
    void refreshMap($).catch(() => undefined)
    // Open the board on every session start / reload; it waits if there is no room yet.
    void openBoard($)
    return r
  })

  on('command.run', { command: 'band' }, async ($, e, next) => {
    const nowHidden = await update($, isHidden, v => !v)
      .then(() => read($, isHidden))
      .catch(() => false)
    return { text: nowHidden ? 'Band hidden. /band to show it.' : 'Band shown.' }
  })

  on('command.run', { command: 'board' }, async ($, e, next) => {
    const placed = await openBoard($)
    void refreshRepos($, true).catch(() => undefined)
    void refreshMap($).catch(() => undefined)
    return { text: placed ? 'Work board opened.' : 'Work board is waiting for room to open.' }
  })

  on('command.run', { command: 'fix-errors' }, async ($, e, next) => {
    const n = await sendFix($, null, 'Typed /fix-errors').catch(() => 0)
    return { text: n > 0 ? `Sent ${n} open error${n === 1 ? '' : 's'} to Claude.` : 'No open errors.' }
  })

  on('command.run', { command: 'autofix' }, async ($, e, next) => {
    const arg = e.args.trim().toLowerCase()
    const cur = await read($, autoFix).catch(() => 'all' as AutoFix)
    const mode: AutoFix = arg === 'all' || arg === 'checks' || arg === 'off' ? arg : AUTO_NEXT[cur]
    await update($, autoFix, () => mode)
    // The mode alone changes: the one batch of a request is freed by the next request, not by this command.
    const muted = await read($, isMuted).catch(() => false)
    return {
      text: `${AUTO_LABEL[mode]}. all = every open error, checks = failed test / typecheck / lint runs only.${muted ? ' WORK_TRACKER_PROMPTS is off: nothing is sent by itself.' : ''}`,
    }
  })

  // Terminal only: the desktop app does not hand mods its keys.
  on('ui.key', { component: 'Prompt', key: 'ctrl+x b' }, async ($, e, next) => {
    await update($, isHidden, v => !v).catch(() => undefined)
    return {}
  })

  on('command.run', { command: 'tracker-reset' }, async ($, e, next) => {
    await update($, stats, s => ({ ...EMPTY, branch: s.branch, dirty: s.dirty })).catch(() => undefined)
    await update($, tasks, () => []).catch(() => undefined)
    await update($, errors, () => []).catch(() => undefined)
    await update($, checkpoints, () => []).catch(() => undefined)
    await update($, openError, () => null).catch(() => undefined)
    await update($, autoRuns, () => 0).catch(() => undefined)
    await update($, agentsBusy, () => []).catch(() => undefined)
    await update($, flowsOpen, () => []).catch(() => undefined)
    await update($, batch, () => NO_BATCH).catch(() => undefined)
    await update($, selected, () => null).catch(() => undefined)
    await update($, isHidden, () => false).catch(() => undefined)
    return { text: 'Work tracker counters reset.' }
  })

  on('prompt.submit', async ($, e, next) => {
    const kind: string | undefined = e.origin?.kind
    // One of the tracker's own commands (`/autofix`, `/board`) is no request: it frees no batch and keeps what waits.
    const isOwnCommand = e.command !== undefined && OWN_COMMANDS.has(e.command.name)
    if (isOwnCommand) {
      // Nothing to reset.
    } else if (kind === undefined || PERSON_ORIGINS.has(kind)) {
      // A request of a person: a new round. Its one batch is free again, and nothing is due before its work ends.
      await update($, autoRuns, () => 0)
      // Typed over a running turn (the engine gives that turn's id): the round starts, and the lines that turn
      // has written of its task list are still its work.
      const isOverTurn = typeof e.turnId === 'string' && e.turnId !== ''
      await update($, batch, b => (isOverTurn ? { ...NO_BATCH, isPlanLive: b.isPlanLive, planKeys: b.planKeys, planAt: b.planAt } : NO_BATCH)).catch(() => undefined)
    } else if (kind === 'task-notification') {
      // The end of background work: a workflow it names holds the batch no longer.
      const ended = endedTasks(e.text)
      if (ended.size > 0) {
        await update($, flowsOpen, cur =>
          cur.some(x => ended.has(x.id) || (x.taskId !== null && ended.has(x.taskId))) ? cur.filter(x => !ended.has(x.id) && !(x.taskId !== null && ended.has(x.taskId))) : cur,
        ).catch(() => undefined)
      }
    }
    return next(e)
  }).catch(($, e, next) => {
    // The tracker only watches: its own failure is noted and the prompt goes on as if it were not here.
    void noteOwnFailure($, 'prompt.submit', next.error)
    return next(e)
  })

  on('turn.start', async ($, e, next) => {
    if (e.agentId === undefined) {
      const now = await $.clock.now()
      await update($, tasks, list => [...list, newTask(e.turnId, e.text, now)].slice(-MAX_TASKS))
      await update($, currentTask, () => e.turnId)
      await update($, stats, s => ({
        ...s,
        task: e.text !== '' ? clip(e.text, 60) : s.task,
        status: 'running' as TaskStatus,
        turnTools: 0,
        turnErrors: 0,
      }))
      // A main turn runs: nothing is due until it ends. Without this an idle heard while a stopped turn is
      // still being closed could send the batch that an earlier turn left waiting.
      await update($, batch, b => (b.isDue ? { ...b, isDue: false } : b)).catch(() => undefined)
    } else {
      // An agent's turn: while one runs, the work is not at rest.
      const id: string = e.agentId
      const at = await $.clock.now().catch(() => 0)
      await update($, agentsBusy, cur => {
        const all: Running[] = [...cur.filter(x => x.id !== id), { id, taskId: null, isListed: false, at }]
        if (all.length <= MAX_RUNNING) return all
        // Over the cap the oldest entry of a heard turn goes, never one known from the engine's list: that one
        // would be noted again at the next look with a new time, and its hold would not run out.
        const drop = all.findIndex(x => !x.isListed && x.id !== id)
        return drop === -1 ? all : all.filter((_, k) => k !== drop)
      }).catch(() => undefined)
    }
    return next(e)
  })

  on('tool.call', async ($, e, next) => {
    // The tracker's own tool: answered here, it changes only this mod's list of errors.
    const toolName: string = e.tool
    if (toolName === RESOLVE_TOOL || toolName === 'resolve_error') {
      const message = await resolveByClaude($, e as unknown as Record<string, unknown>).catch(() => 'Not closed: the work tracker could not write its list.')
      // A plain text, as the engine's output shape for a registered tool asks (text, blocks or nothing): an object
      // is refused, and the model then reads an error although the list was changed.
      return { result: message }
    }
    const taskId = await read($, currentTask).catch(() => null)
    const { summary, paths } = describeCall(e)
    const command = e.tool === 'Bash' && typeof e.command === 'string' ? e.command : ''
    // A line that only reads runs no check, whatever it names: `cat vitest.config.ts` is a look.
    const isCheck = command !== '' && TEST_RE.test(command) && !isLook(command)
    // The check the line itself runs; null when it only names one (a quoted string, a here-document, a file name).
    const ran = isCheck ? checkRun(command) : null
    const startedAt = await $.clock.now()
    const step: Step = {
      id: e.tool_use_id,
      tool: e.tool,
      summary,
      status: 'running',
      isCheck,
      isSubagent: e.agentId !== undefined,
      ms: null,
      error: null,
    }
    await patchTask($, taskId, t => ({
      ...t,
      steps: [...t.steps, step].slice(-MAX_STEPS),
      stepCount: t.stepCount + 1,
      paths: [...new Set([...t.paths, ...paths])].slice(-20),
    }))

    const r = await next(e)

    const denied = typeof r.deny === 'string'
    const output = typeof r.text === 'string' ? r.text : ''
    // A call of the task list itself: number its lines and stamp the clock on the one that moved.
    // The main loop's calls, and a line an agent moves: a sub-agent or a teammate ticks off lines of the session's
    // list, and a line that stayed open here would hold the batch although it is done. An agent's own list
    // (TodoWrite) and the lines an agent adds are not the plan of this request.
    const isMainCall = e.agentId === undefined
    // The engine answers an update it did not apply with `success: false`, and that is no error of the call.
    const isNotApplied = toolName === 'TaskUpdate' && r.result !== null && typeof r.result === 'object' && (r.result as { success?: unknown }).success === false
    if (!denied && r.isError !== true && !isNotApplied && (isMainCall || toolName === 'TaskUpdate')) {
      const change = planChange(toolName, e as unknown as Record<string, unknown>, r.result, startedAt)
      if (change !== null) {
        await update($, checkpoints, change).catch(() => undefined)
        // The list is kept for this request: its open lines now count as work not done. A list that is sent
        // whole counts whole. Of a list kept line by line only the lines written now count: an open line that an
        // older request left there is not work of this one.
        // A line with no id cannot be told from an old one, and holds nothing.
        const isByLine = toolName === 'TaskCreate' || toolName === 'TaskUpdate'
        const lineKey = planLine(toolName, e as unknown as Record<string, unknown>, r.result)
        await update($, batch, b => {
          const at = { ...b, planAt: startedAt }
          if (!isMainCall) return at
          if (!isByLine) return { ...at, isPlanLive: true }
          return lineKey === null || b.planKeys.includes(lineKey) ? at : { ...at, planKeys: [...b.planKeys, lineKey].slice(-MAX_CHECKPOINTS) }
        }).catch(() => undefined)
      }
    }
    if (!denied && r.isError !== true) {
      if (toolName === 'Workflow') {
        // A workflow runs behind the turn that started it; its end comes as a task notification. Only a real
        // launch counts: a script that was not started has `error` in its result (the engine's type says so,
        // with or without a task id; the real answer was not seen), and nothing would ever report its end.
        const res = r.result as { status?: unknown; taskId?: unknown; error?: unknown } | null | undefined
        // The id as the result gives it, whatever characters it has; the text is the older source.
        const named = (res !== null && typeof res === 'object' && typeof res.taskId === 'string' && res.taskId !== '' ? res.taskId : null) ?? /Task ID:\s*([A-Za-z0-9_-]+)/.exec(output)?.[1] ?? null
        const isLaunch = named !== null && !(res !== null && typeof res === 'object' && typeof res.error === 'string')
        if (isLaunch) {
          const flow: Running = { id: e.tool_use_id, taskId: named, isListed: false, at: startedAt }
          await update($, flowsOpen, cur => [...cur.filter(x => x.id !== flow.id), flow].slice(-MAX_RUNNING)).catch(() => undefined)
        }
      } else if (toolName === 'TaskStop') {
        const a = e as unknown as Record<string, unknown>
        const stopped = typeof a.task_id === 'string' ? a.task_id : typeof a.shell_id === 'string' ? a.shell_id : ''
        if (stopped !== '') await update($, flowsOpen, cur => (cur.some(x => x.taskId === stopped) ? cur.filter(x => x.taskId !== stopped) : cur)).catch(() => undefined)
      }
    }
    // A call the engine refused or stopped did not fail. It is shown as denied in the task's steps, like a
    // hook's deny, and is no error: the tracker must not ask Claude to run a refused command again.
    const refused = !denied && r.isError === true && REFUSED_RE.test(output)
    const notRun = denied || refused
    // A check that exits 0 behind a pipe but reports failures has failed.
    const isMasked = isCheck && !notRun && r.isError !== true && MASKED_RE.test(command) && looksFailed(output)
    const failed = (r.isError === true && !refused) || isMasked
    // A failed check is never a probe. Else a probe is what the engine itself held read-only (`isReadOnly`, set
    // by the check its permissions use; an MCP server's own word is not taken) or what isLook knows to only read.
    const heldReadOnly = r.isReadOnly === true && !toolName.startsWith('mcp__')
    const isMapAnswer = isMapCheck(command) && MAP_ANSWER_RE.test(output) && !MAP_FAULT_RE.test(output)
    const kind: ErrorKind = isCheck ? 'check' : heldReadOnly || isLook(command) || isMapAnswer ? 'probe' : 'error'
    const ms = (await $.clock.now()) - startedAt
    const errText = failed
      ? clip(isMasked ? output.slice(-400) : output !== '' ? output : 'failed', 140)
      : notRun
        ? clip(r.deny ?? (output !== '' ? output : 'denied'), 140)
        : null
    await patchTask($, taskId, t => ({
      ...t,
      steps: t.steps.map(s =>
        s.id === step.id ? { ...s, status: failed ? 'error' : notRun ? 'denied' : 'ok', ms, error: errText } : s,
      ),
      errors: failed ? [...t.errors, `${e.tool}${summary !== '' ? ` · ${clip(summary, 40)}` : ''}: ${errText ?? ''}`].slice(-20) : t.errors,
      checksPassed: t.checksPassed + (ran !== null && !failed && !notRun ? 1 : 0),
      checksFailed: t.checksFailed + (isCheck && failed ? 1 : 0),
    }))
    const key = errorKey(e.tool, command, paths, summary, ran)
    if (failed) {
      const item: ErrorItem = {
        id: step.id,
        taskId,
        key,
        tool: e.tool,
        summary,
        command: command !== '' ? clipBlock(command, 600) : null,
        // A masked failure is at the end of the output; a real one starts with its cause.
        detail: output === '' ? 'failed (no output)' : isMasked ? clipBlock(output.slice(-1500), 1500) : clipBlock(output, 1500),
        kind,
        isCheck,
        isSubagent: e.agentId !== undefined,
        at: startedAt,
        // A probe is an answer Claude already read: kept for the record, closed, never sent.
        status: kind === 'probe' ? 'dismissed' : 'open',
        resolvedBy: kind === 'probe' ? 'probe' : null,
        note: null,
        fixAttempts: 0,
      }
      // The same call failing again replaces its older entry: one row per cause.
      await update($, errors, cur => {
        const old = cur.find(x => isLive(x) && x.key === key)
        const all = [...cur.filter(x => x !== old), { ...item, fixAttempts: old?.fixAttempts ?? 0 }]
        // Over the cap the oldest closed rows go first (a failed look-up is a closed row). An open error now
        // waits for the end of the whole request, and many look-ups in between must not push it off the list.
        let over = all.length - MAX_ERRORS
        const kept = over > 0 ? all.filter(x => isLive(x) || over-- <= 0) : all
        return kept.slice(-MAX_ERRORS)
      }).catch(() => undefined)
    } else if (!notRun) {
      // The same command, check or file passing later is the fix. The key of a check is the check the command
      // runs (errorKey): a command that only names one has its own key, and so closes no failed check.
      await update($, errors, cur =>
        cur.some(x => isLive(x) && x.key === key)
          ? cur.map(x => (isLive(x) && x.key === key ? { ...x, status: 'resolved' as const, resolvedBy: 'rerun' as const } : x))
          : cur,
      ).catch(() => undefined)
    }
    await update($, stats, s => ({
      ...s,
      turnTools: s.turnTools + 1,
      turnErrors: s.turnErrors + (failed ? 1 : 0),
      toolErrors: s.toolErrors + (failed ? 1 : 0),
      testsPassed: s.testsPassed + (ran !== null && !failed && !notRun ? 1 : 0),
      testsFailed: s.testsFailed + (isCheck && failed ? 1 : 0),
      lastError: failed ? `${e.tool}${isCheck ? ' (test)' : ''}` : s.lastError,
    })).catch(() => undefined)
    if (isCheck && failed) {
      $.ui.toast(`✗ Check failed: ${clip(command, 50)}`)
    }
    return r
  }).catch(($, e, next) => {
    // Here next(e) is replay-safe: a tool that already ran is not run again, its result is handed back.
    void noteOwnFailure($, 'tool.call', next.error)
    return next(e)
  })

  on('turn.complete', async ($, e, next) => {
    const r = await next(e)
    const u = e.usage
    const isMain = e.agentId === undefined
    if (e.agentId !== undefined) {
      // First, before anything that could fail: this agent's turn is over, it holds the batch no longer.
      const id: string = e.agentId
      await update($, agentsBusy, cur => (cur.some(x => x.id === id) ? cur.filter(x => x.id !== id) : cur)).catch(() => undefined)
    }
    const failed = e.reason === 'error' || e.reason === 'refusal'
    const status: TaskStatus = e.isAborted ? 'aborted' : failed ? 'failed' : 'done'
    const taskId = isMain ? e.turnId : await read($, currentTask)
    await patchTask($, taskId, t => ({
      ...t,
      tokensIn: t.tokensIn + (u ? u.input_tokens + u.cache_creation_input_tokens : 0),
      tokensOut: t.tokensOut + (u ? u.output_tokens : 0),
      tokensCached: t.tokensCached + (u ? u.cache_read_input_tokens : 0),
      model: u?.model ?? t.model,
      ...(isMain
        ? {
            status: status as Task['status'],
            durationMs: e.durationMs,
            errors: failed ? [...t.errors, `Task ended: ${e.reason}`] : t.errors,
            steps: t.steps.map(s => (s.status === 'running' ? { ...s, status: 'denied' as const, error: 'not finished' } : s)),
          }
        : {}),
    }))
    await update($, stats, s => ({
      ...s,
      tokensIn: s.tokensIn + (u ? u.input_tokens + u.cache_creation_input_tokens : 0),
      tokensOut: s.tokensOut + (u ? u.output_tokens : 0),
      tokensCached: s.tokensCached + (u ? u.cache_read_input_tokens : 0),
      ...(isMain
        ? {
            status,
            tasksDone: s.tasksDone + (status === 'done' ? 1 : 0),
            tasksFailed: s.tasksFailed + (failed ? 1 : 0),
            lastError: failed ? `turn ${e.reason}` : s.lastError,
          }
        : {}),
    }))
    if (isMain && status === 'done') {
      // The desktop app ticks the running line off when the turn ends normally: so does the timeline.
      const now = await $.clock.now()
      await update($, checkpoints, cur =>
        cur.some(c => c.status === 'running' && c.closesAtTurnEnd) ? cur.map(c => (c.status === 'running' && c.closesAtTurnEnd ? stamp(c, 'done', now) : c)) : cur,
      ).catch(() => undefined)
    }
    if (isMain) {
      await refreshUsage($).catch(() => undefined)
      void refreshRepos($, false).catch(() => undefined)
      // A turn changes files: the map may no longer match them.
      void refreshMap($).catch(() => undefined)
      if (failed) $.ui.toast(`✗ Task failed (${e.reason})`)
      // What is still open goes back to Claude in one batch, and only once the work is at rest: not
      // while an agent or a workflow runs behind this turn, and not while the task list has open lines.
      const why = await whyNoPrompt($)
      if ((why === 'env') !== (await read($, isMuted).catch(() => false))) await update($, isMuted, () => why === 'env').catch(() => undefined)
      // A stopped or refused turn sends nothing, and drops a batch that was waiting.
      const isOrdinary = !e.isAborted && e.reason !== 'refusal'
      await update($, batch, b => (b.isDue === isOrdinary && (isOrdinary || b.hold === null) ? b : { ...b, isDue: isOrdinary, hold: isOrdinary ? b.hold : null })).catch(() => undefined)
      // An engine that reports its state says `idle` after this turn, and the batch goes out then (the
      // hook on session.state). One that never reported it, or already said idle, is asked here.
      const state = await read($, engineState).catch(() => null)
      if (isOrdinary && (state === null || state === 'idle')) await sendBatch($).catch(() => undefined)
    }
    return r
  })

  // The engine says what the session is doing. `idle` is the moment the work has ended: no turn runs and
  // no background agent. A batch that is due goes out then, if nothing the tracker knows of still runs.
  on('session.state', async ($, e, next) => {
    const r = await next(e)
    await update($, engineState, () => e.status).catch(() => undefined)
    if (e.status === 'idle') await sendBatch($).catch(() => undefined)
    return r
  })

  // ── The band: three columns above the prompt ─────────────────────────────────
  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    if (e.props.hasSurvey || (await read($, isHidden))) return next(e)

    const s = await read($, stats)
    const { Box, Button, Text } = $.ui.resolve(e)

    const st = STATUS[s.status]
    const ctx = s.contextPercent
    const ctxColor = ctx === null ? 'inactive' : ctx >= 80 ? 'error' : ctx >= 60 ? 'warning' : 'claude'
    const cost = s.costUsd === null ? '—' : `$${s.costUsd.toFixed(2)}`
    const dot = <Text dimColor>{' · '}</Text>
    const own = (await read($, repos))[0]
    const openPrs = (own?.prs ?? []).filter(p => p.state === 'OPEN').length
    const lastTask = (await read($, tasks)).slice(-1)[0]
    const errList = await read($, errors)
    const openErrs = errList.filter(x => x.status === 'open')
    const stuckErrs = errList.filter(x => x.status === 'stuck')
    const fixedErrs = errList.filter(x => x.status === 'resolved').length
    const newestErr = (openErrs.length > 0 ? openErrs : stuckErrs).slice(-1)[0]
    const mode = await read($, autoFix)
    const muted = await read($, isMuted)
    const held = (await read($, batch)).hold
    const points = await read($, checkpoints)
    const nowPoint = points.find(c => c.status === 'running')

    const isWide = e.props.bodyColumns >= 72
    const line = (key: string, body: JSX.Element): JSX.Element => (
      <Box key={key} overflow="hidden">
        {body}
      </Box>
    )
    // One column: a small grey heading (with optional controls), then its lines.
    const column = (key: string, title: string, lines: JSX.Element[], extra?: JSX.Element | null): JSX.Element => (
      <Box key={key} flexDirection="column" width={isWide ? '33%' : '100%'} flexShrink={1} overflow="hidden">
        <Box flexDirection="row" alignItems="center" gap="sm">
          <Text size="caption" dimColor>{title.toUpperCase()}</Text>
          <Box flexGrow={1} />
          {extra ?? null}
        </Box>
        {lines}
      </Box>
    )

    const workflow = column('workflow', 'Workflow', [
      line(
        'w1',
        <Text wrap="truncate-end" maxLines={1}>
          <Text color={st.color}>{'● '}</Text>
          <Text weight="semibold" color={st.color}>{st.label}</Text>
          {nowPoint !== undefined ? (
            <Text>
              <Text weight="medium">{` Task ${nowPoint.n}/${points.length}`}</Text>
              <Text dimColor>{`: ${nowPoint.text}`}</Text>
            </Text>
          ) : (
            <Text dimColor>{` ${s.task !== '' ? s.task : 'waiting'}${points.length > 0 ? ` · ${points.filter(c => c.status === 'done').length}/${points.length} tasks` : ''}`}</Text>
          )}
        </Text>,
      ),
      line(
        'w2',
        <Text size="footnote" tabular wrap="truncate-end" maxLines={1}>
          <Text dimColor>{'tasks '}</Text>
          <Text color={s.tasksDone > 0 ? 'success' : 'inactive'}>{`✓${s.tasksDone}`}</Text>
          <Text> </Text>
          <Text color={s.tasksFailed > 0 ? 'error' : 'inactive'}>{`✗${s.tasksFailed}`}</Text>
          {dot}
          <Text dimColor>{'checks '}</Text>
          <Text color={s.testsPassed > 0 ? 'success' : 'inactive'}>{`${s.testsPassed}✓`}</Text>
          <Text> </Text>
          <Text color={s.testsFailed > 0 ? 'error' : 'inactive'}>{`${s.testsFailed}✗`}</Text>
        </Text>,
      ),
      line(
        'w3',
        openErrs.length === 0 && stuckErrs.length === 0 ? (
          <Text size="footnote" tabular wrap="truncate-end" maxLines={1}>
            <Text color="success">{'no open errors'}</Text>
            {fixedErrs > 0 ? <Text dimColor>{` · ${fixedErrs} resolved`}</Text> : null}
          </Text>
        ) : (
          <Box flexDirection="row" gap="sm" alignItems="center">
            <Button
              key="errors"
              plain
              onPress={async () => {
                await update($, openError, () => newestErr?.id ?? null)
                void openBoard($)
              }}
            >
              {openErrs.length > 0 ? (
                <Text size="footnote" color="error" weight="semibold">{`✗ ${openErrs.length} open error${openErrs.length === 1 ? '' : 's'}`}</Text>
              ) : null}
              {stuckErrs.length > 0 ? (
                <Text size="footnote" color="warning" weight="semibold">{`${openErrs.length > 0 ? ' · ' : ''}⚠ ${stuckErrs.length} need${stuckErrs.length === 1 ? 's' : ''} you`}</Text>
              ) : null}
              <Text size="footnote" dimColor wrap="truncate-end" maxLines={1}>
                {newestErr !== undefined ? ` · ${newestErr.tool}${newestErr.isCheck ? ' (check)' : ''} ${clip(newestErr.summary, 24)}` : ''}
              </Text>
            </Button>
            <Button key="fix-all" label="Fix" plain onPress={() => void sendFix($, null, 'Pressed Fix on the work-tracker band')} />
            <Text size="caption" dimColor>
              {muted ? 'auto off (env)' : mode === 'off' ? 'auto off' : held !== null ? 'auto: waits for the work' : mode === 'all' ? 'auto' : 'auto: checks'}
            </Text>
          </Box>
        )
      ),
    ])

    const tokenCol = column('tokens', 'Tokens', [
      line(
        't1',
        <Text tabular wrap="truncate-end" maxLines={1}>
          <Text weight="semibold">{fmtTokens(s.tokensIn + s.tokensOut)}</Text>
          <Text dimColor>{' tokens · '}</Text>
          <Text weight="medium">{cost}</Text>
        </Text>,
      ),
      line(
        't2',
        <Text size="footnote" tabular wrap="truncate-end" maxLines={1}>
          <Text dimColor>{`${fmtTokens(s.tokensOut)} out · ${fmtTokens(s.tokensCached)} cache`}</Text>
          {lastTask !== undefined ? <Text dimColor>{` · last ${fmtTokens(lastTask.tokensIn + lastTask.tokensOut)}`}</Text> : null}
        </Text>,
      ),
      line(
        't3',
        <Text size="footnote" tabular wrap="truncate-end" maxLines={1}>
          <Text color={ctxColor}>{ctx === null ? '—' : bar(ctx, 100, 10)}</Text>
          <Text weight="medium" color={ctxColor}>{ctx === null ? ' — ctx' : ` ${ctx}% ctx`}</Text>
        </Text>,
      ),
    ])

    const gitCol = column(
      'git',
      'Git',
      [
        line(
          'g1',
          <Text wrap="truncate-end" maxLines={1}>
            <Text dimColor>{'⎇ '}</Text>
            <Text weight="semibold">{s.branch ?? 'no git'}</Text>
            {s.dirty > 0 ? <Text color="warning">{` ±${s.dirty}`}</Text> : <Text color="success">{' clean'}</Text>}
          </Text>,
        ),
        line(
          'g2',
          <Text size="footnote" tabular wrap="truncate-end" maxLines={1}>
            {own && own.ahead !== null ? (
              <Text>
                <Text color={own.ahead > 0 ? 'warning' : 'inactive'}>{`↑${own.ahead}`}</Text>
                <Text> </Text>
                <Text color={(own.behind ?? 0) > 0 ? 'warning' : 'inactive'}>{`↓${own.behind ?? 0}`}</Text>
                {dot}
              </Text>
            ) : (
              <Text dimColor>{'no upstream · '}</Text>
            )}
            <Text color={openPrs > 0 ? 'success' : 'inactive'}>{`${openPrs} open PR${openPrs === 1 ? '' : 's'}`}</Text>
          </Text>,
        ),
        line(
          'g3',
          <Box flexDirection="row" gap="sm">
            <Button
              key="board"
              label="Board"
              plain
              dimColor
              onPress={() => {
                void openBoard($)
                void refreshRepos($, true).catch(() => undefined)
                void refreshMap($).catch(() => undefined)
              }}
            />
            <Button
              key="reset"
              label="Reset"
              plain
              dimColor
              onPress={() => update($, stats, x => ({ ...EMPTY, branch: x.branch, dirty: x.dirty }))}
            />
            <Button key="hide" label="Hide" plain dimColor onPress={() => update($, isHidden, () => true)} />
          </Box>,
        ),
      ],
    )

    return (
      <Box flexDirection={isWide ? 'row' : 'column'} gap="md" paddingX={1} alignItems="flex-start">
        {workflow}
        {tokenCol}
        {gitCol}
      </Box>
    )
  })

  // ── The board: Workflow · Tokens · Git ───────────────────────────────────
  on('ui.render', { component: 'Pane', requestId: BOARD }, async ($, e) => {
    const { Box, Button, Text, Link, Progress } = $.ui.resolve(e)
    const list = await read($, tasks)
    const pick = await read($, selected)
    const s = await read($, stats)
    const repoList = await read($, repos)
    const gitBusy = await read($, isGitBusy)
    const map = await read($, projectMap)
    const mapBusy = await read($, isMapBusy)
    const errList = await read($, errors)
    const openId = await read($, openError)
    const mode = await read($, autoFix)
    const muted = await read($, isMuted)
    const held = (await read($, batch)).hold
    const isBatchUsed = (await read($, autoRuns)) >= MAX_AUTO_RUNS
    const points = await read($, checkpoints)
    const pointsDone = points.filter(c => c.status === 'done').length
    const pointNow = points.find(c => c.status === 'running')
    const openErrs = errList.filter(isLive).reverse()
    const openCount = errList.filter(x => x.status === 'open').length
    const stuckCount = openErrs.length - openCount
    const closedErrs = errList.filter(x => !isLive(x)).reverse().slice(0, 6)

    const newestFirst = [...list].reverse()
    const sel = list.find(t => t.id === pick) ?? newestFirst[0] ?? null
    const isWide = e.props.bodyColumns >= 96
    const colWidth = isWide ? '33%' : '100%'

    const header = (title: string, meta: string, extra?: JSX.Element | null): JSX.Element => (
      <Box flexDirection="row" alignItems="center" gap="sm" marginBottom="xs">
        <Text weight="semibold">{title}</Text>
        <Text size="caption" dimColor>{meta}</Text>
        <Box flexGrow={1} />
        {extra ?? null}
      </Box>
    )
    const section = (label: string): JSX.Element => (
      <Box marginTop="sm">
        <Text size="caption" dimColor>{label.toUpperCase()}</Text>
      </Box>
    )
    const column = (key: string, body: JSX.Element): JSX.Element => (
      <Box key={key} flexDirection="column" width={colWidth} flexShrink={1} borderStyle="round" borderColor="subtle" paddingX={1}>
        {body}
      </Box>
    )

    // Column 1: Workflow — every task, its status, and its steps when picked.
    const done = list.filter(t => t.status === 'done').length
    const bad = list.filter(t => t.status === 'failed').length
    const workflow = (
      <Box flexDirection="column">
        {header('Workflow', `${list.length} tasks · ✓${done} ✗${bad}`)}
        <Box flexDirection="row" alignItems="center" gap="sm">
          <Text size="caption" color={openCount > 0 ? 'error' : stuckCount > 0 ? 'warning' : 'success'}>
            {`ERRORS · ${openCount > 0 ? `${openCount} OPEN` : 'NONE OPEN'}${stuckCount > 0 ? ` · ${stuckCount} NEED YOU` : ''}`}
          </Text>
          <Box flexGrow={1} />
          {openErrs.length > 0 ? (
            <Button key="err-fix-all" label="Fix all" plain onPress={() => void sendFix($, null, 'Pressed Fix all on the work board')} />
          ) : null}
          <Button key="err-auto" label={AUTO_LABEL[mode]} plain dimColor onPress={() => update($, autoFix, m => AUTO_NEXT[m])} />
        </Box>
        {muted ? <Text size="caption" dimColor>WORK_TRACKER_PROMPTS is off: nothing is sent by itself. Fix still sends.</Text> : null}
        {!muted && mode !== 'off' && openErrs.some(x => x.status === 'open') ? (
          <Text size="caption" dimColor>
            {held !== null
              ? `Sent in one batch when the work ends. Waiting: ${HOLD_LABEL[held]}.`
              : isBatchUsed
                ? 'The batch of this request was sent. What is open waits for the end of your next request. Fix still sends.'
                : 'Sent in one batch when the work ends.'}
          </Text>
        ) : null}
        {[...openErrs, ...closedErrs].map(x => {
          const isOpen = isLive(x)
          const isStuck = x.status === 'stuck'
          const isShown = openId === x.id
          const from = list.find(t => t.id === x.taskId)
          return (
            <Box key={`err-${x.id}`} flexDirection="column">
              <Button key={`err-row-${x.id}`} plain onPress={() => update($, openError, v => (v === x.id ? null : x.id))}>
                <Text size="footnote" color={isStuck ? 'warning' : isOpen ? 'error' : x.status === 'resolved' ? 'success' : 'inactive'}>
                  {isStuck ? '⚠ ' : isOpen ? '✗ ' : x.status === 'resolved' ? '✓ ' : '– '}
                </Text>
                <Text size="footnote" weight={isShown ? 'semibold' : 'regular'} dimColor={!isOpen} wrap="truncate-end" maxLines={1}>
                  {`${x.isSubagent ? '↳ ' : ''}${x.tool}${x.isCheck ? ' check' : ''}${x.summary !== '' ? ` · ${clip(x.summary, 40)}` : ''}`}
                </Text>
                <Text size="caption" dimColor>
                  {isStuck
                    ? ` · needs you${x.fixAttempts > 0 ? ` · sent ${x.fixAttempts}×` : ''}`
                    : isOpen
                      ? x.fixAttempts > 0 ? ` · sent ${x.fixAttempts}×` : ''
                      : x.resolvedBy === 'rerun'
                        ? ' · passed on re-run'
                        : x.resolvedBy === 'probe'
                          ? ' · probe, not sent'
                          : x.resolvedBy === 'claude'
                            ? x.status === 'resolved' ? ' · fixed by Claude' : ' · closed by Claude'
                            : ' · dismissed'}
                </Text>
              </Button>
              {isShown ? (
                <Box flexDirection="column" borderStyle="round" borderColor={isStuck ? 'warning' : isOpen ? 'error' : 'subtle'} paddingX={1}>
                  {from !== undefined ? <Text size="caption" dimColor wrap="truncate-end" maxLines={1}>{`Task: ${from.prompt}`}</Text> : null}
                  {x.command !== null ? (
                    <Text size="caption" mono wrap="wrap" maxLines={6}>{`$ ${x.command}`}</Text>
                  ) : null}
                  <Text size="caption" dimColor>Cause</Text>
                  <Text size="caption" mono color={isOpen ? 'error' : 'inactive'} wrap="wrap" maxLines={18}>{x.detail}</Text>
                  {x.note !== null ? <Text size="caption" wrap="wrap" maxLines={4}>{`Claude: ${x.note}`}</Text> : null}
                  {isOpen ? (
                    <Box flexDirection="row" gap="sm">
                      <Button key={`err-fix-${x.id}`} label="Fix this" plain onPress={() => void sendFix($, [x.id], 'Pressed Fix this on the work board')} />
                      <Button
                        key={`err-dismiss-${x.id}`}
                        label="Dismiss"
                        plain
                        dimColor
                        onPress={() =>
                          update($, errors, cur => cur.map(y => (y.id === x.id ? { ...y, status: 'dismissed' as const, resolvedBy: 'user' as const, note: null } : y)))
                        }
                      />
                    </Box>
                  ) : null}
                </Box>
              ) : null}
            </Box>
          )
        })}
        {points.length > 0 ? (
          <Box flexDirection="column">
            {section(`Timeline · ${pointNow !== undefined ? `Task ${pointNow.n} of ${points.length}` : `${pointsDone} of ${points.length} done`}`)}
            <Text size="caption" mono tabular>
              <Text color={pointsDone === points.length ? 'success' : 'claude'}>{bar(pointsDone, points.length, 16)}</Text>
              <Text dimColor>{` ${pointsDone}/${points.length}`}</Text>
            </Text>
            {points.map(c => (
              <Text key={`cp-${c.n}`} size="footnote" tabular wrap="truncate-end" maxLines={1}>
                <Text size="caption" mono dimColor>{`${fmtClock(c.startedAt)} `}</Text>
                <Text color={c.status === 'done' ? 'success' : c.status === 'running' ? 'claude' : 'inactive'}>
                  {c.status === 'done' ? '✓ ' : c.status === 'running' ? '● ' : '○ '}
                </Text>
                <Text weight={c.status === 'running' ? 'semibold' : 'regular'} dimColor={c.status === 'pending'}>{`Task ${c.n}: ${c.text}`}</Text>
                <Text size="caption" dimColor>
                  {c.status === 'done' && c.startedAt !== null && c.endedAt !== null ? ` · ${fmtMs(c.endedAt - c.startedAt)}` : c.status === 'running' ? ' · running' : ''}
                </Text>
              </Text>
            ))}
          </Box>
        ) : null}
        {section('Prompts')}
        {newestFirst.length === 0 ? <Text dimColor>No tasks yet. Send a prompt to start.</Text> : null}
        {newestFirst.slice(0, 25).map(t => {
          const st = STATUS[t.status]
          const isSel = sel?.id === t.id
          const errs = t.errors.length
          return (
            <Button key={`task-${t.id}`} plain onPress={() => update($, selected, () => t.id)}>
              <Text color={st.color}>{`${st.icon} `}</Text>
              <Text weight={isSel ? 'semibold' : 'regular'} wrap="truncate-end" maxLines={1}>
                {clip(t.prompt, 46)}
              </Text>
              <Text size="caption" dimColor>
                {` ${t.status === 'running' ? 'running' : fmtMs(t.durationMs)}${t.stepCount > 0 ? ` · ${t.stepCount} steps` : ''}`}
              </Text>
              {errs > 0 ? <Text size="caption" color="error">{` · ${errs} err`}</Text> : null}
            </Button>
          )
        })}
        {sel !== null ? (
          <Box flexDirection="column">
            {section(`Steps · ${clip(sel.prompt, 30)}`)}
            {sel.stepCount > sel.steps.length ? (
              <Text size="caption" dimColor>{`+${sel.stepCount - sel.steps.length} earlier steps`}</Text>
            ) : null}
            {sel.steps.length === 0 ? <Text size="footnote" dimColor>No tool calls in this task.</Text> : null}
            {sel.steps.map(step => {
              const look = STEP[step.status]
              return (
                <Box key={`step-${step.id}`} flexDirection="column">
                  <Text size="footnote" wrap="truncate-end" maxLines={1}>
                    <Text color={look.color}>{`${look.icon} `}</Text>
                    {step.isSubagent ? <Text dimColor>{'↳ '}</Text> : null}
                    <Text weight="medium">{step.tool}</Text>
                    {step.isCheck ? <Text color={step.status === 'error' ? 'error' : 'success'}>{' check'}</Text> : null}
                    <Text dimColor>{step.summary !== '' ? ` ${step.summary}` : ''}</Text>
                    <Text size="caption" dimColor>{step.ms !== null ? ` ${fmtMs(step.ms)}` : ''}</Text>
                  </Text>
                  {step.error !== null && step.status !== 'ok' ? (
                    <Text size="caption" color={step.status === 'error' ? 'error' : 'warning'} wrap="truncate-end" maxLines={2}>
                      {`   ${step.error}`}
                    </Text>
                  ) : null}
                </Box>
              )
            })}
          </Box>
        ) : null}
      </Box>
    )

    // Column 2: Tokens — session totals, the picked task, problems, per-task bars.
    const ctx = s.contextPercent
    const ctxColor = ctx === null ? 'inactive' : ctx >= 80 ? 'error' : ctx >= 60 ? 'warning' : 'claude'
    const recent = newestFirst.slice(0, 12)
    const maxTok = Math.max(1, ...recent.map(t => t.tokensIn + t.tokensOut))
    const problems: { text: string; color: string }[] = []
    if (sel !== null) {
      for (const err of sel.errors) problems.push({ text: err, color: 'error' })
      if (sel.checksFailed > 0) problems.push({ text: `${sel.checksFailed} check run(s) failed`, color: 'error' })
      if (sel.tokensIn + sel.tokensOut > 300_000) problems.push({ text: 'Heavy task: over 300k tokens', color: 'warning' })
      if (sel.stepCount > 60) problems.push({ text: `${sel.stepCount} tool calls: consider splitting the task`, color: 'warning' })
    }
    if (ctx !== null && ctx >= 80) problems.push({ text: `Context ${ctx}% full: compact or start a new session`, color: 'error' })
    else if (ctx !== null && ctx >= 60) problems.push({ text: `Context ${ctx}% full`, color: 'warning' })

    const tokens = (
      <Box flexDirection="column">
        {header('Tokens', `${fmtTokens(s.tokensIn + s.tokensOut)} total · ${s.costUsd === null ? '—' : `$${s.costUsd.toFixed(2)}`}`)}
        <Text size="footnote" tabular>
          <Text dimColor>{'in '}</Text>
          <Text weight="medium">{fmtTokens(s.tokensIn)}</Text>
          <Text dimColor>{'  out '}</Text>
          <Text weight="medium">{fmtTokens(s.tokensOut)}</Text>
          <Text dimColor>{'  cache '}</Text>
          <Text weight="medium">{fmtTokens(s.tokensCached)}</Text>
        </Text>
        {ctx !== null ? (
          <Progress label="Context window" value={ctx} max={100} color={ctxColor} valueText={`${ctx}% context`} />
        ) : (
          <Text size="caption" dimColor>Context fills in after the first task.</Text>
        )}
        {sel !== null ? (
          <Box flexDirection="column">
            {section('Selected task')}
            <Text size="footnote" wrap="truncate-end" maxLines={2}>{sel.prompt}</Text>
            <Text size="footnote" tabular>
              <Text weight="medium">{fmtTokens(sel.tokensIn + sel.tokensOut)}</Text>
              <Text dimColor>{` tokens (${fmtTokens(sel.tokensIn)} in · ${fmtTokens(sel.tokensOut)} out · ${fmtTokens(sel.tokensCached)} cache)`}</Text>
            </Text>
            <Text size="caption" dimColor>
              {`${sel.model ?? 'model —'} · ${fmtMs(sel.durationMs) || 'running'} · ${sel.stepCount} steps · checks ${sel.checksPassed}✓ ${sel.checksFailed}✗`}
            </Text>
          </Box>
        ) : null}
        {section(`Problems · ${problems.length}`)}
        {problems.length === 0 ? <Text size="footnote" color="success">No problems found.</Text> : null}
        {problems.slice(0, 12).map((p, i) => (
          <Text key={`p-${i}`} size="footnote" color={p.color} wrap="truncate-end" maxLines={2}>
            {`• ${p.text}`}
          </Text>
        ))}
        {section('Tokens per task')}
        <Box flexDirection="column" overflowX="scroll">
          {recent.map(t => (
            <Text key={`tok-${t.id}`} size="caption" mono tabular wrap="clip" maxLines={1}>
              <Text color={STATUS[t.status].color}>{`${STATUS[t.status].icon} `}</Text>
              <Text color={t.id === sel?.id ? 'claude' : 'inactive'}>{bar(t.tokensIn + t.tokensOut, maxTok, 12)}</Text>
              <Text>{` ${fmtTokens(t.tokensIn + t.tokensOut).padStart(6)} `}</Text>
              <Text dimColor>{clip(t.prompt, 22)}</Text>
            </Text>
          ))}
        </Box>
      </Box>
    )

    // Column 3: Git — each repo the work touched: branch, sync, merged, PRs.
    const gitCol = (
      <Box flexDirection="column">
        {header(
          'Git',
          `${repoList.length} repo${repoList.length === 1 ? '' : 's'}`,
          <Button
            key="git-refresh"
            label={gitBusy ? 'Refreshing…' : 'Refresh'}
            plain
            dimColor
            onPress={() => void refreshRepos($, true).catch(() => undefined)}
          />,
        )}
        {repoList.length === 0 ? <Text dimColor>{gitBusy ? 'Reading repos…' : 'No git repo found yet.'}</Text> : null}
        {repoList.map(repo => {
          const prByHead = new Map((repo.prs ?? []).map(p => [p.head, p] as const))
          const shownHeads = new Set(repo.branches.map(b => b.name))
          const otherPrs = (repo.prs ?? []).filter(p => !shownHeads.has(p.head)).slice(0, 4)
          const prBadge = (p: Pr): JSX.Element => (
            <Text
              size="caption"
              color={p.state === 'MERGED' ? 'merged' : p.state === 'OPEN' ? (p.isDraft ? 'inactive' : 'success') : 'error'}
            >
              {` #${p.number} ${p.isDraft && p.state === 'OPEN' ? 'draft' : p.state.toLowerCase()}`}
            </Text>
          )
          return (
            <Box key={`repo-${repo.root}`} flexDirection="column" marginBottom="sm">
              <Text size="footnote" wrap="truncate-end" maxLines={1}>
                <Text weight="semibold">{repo.name}</Text>
                <Text dimColor>{'  ⎇ '}</Text>
                <Text weight="medium" mono>{repo.branch ?? '—'}</Text>
                {repo.dirty > 0 ? <Text color="warning">{` ±${repo.dirty}`}</Text> : null}
              </Text>
              <Text size="caption" dimColor>
                {`${repo.ahead === null ? 'no upstream' : `↑${repo.ahead} ↓${repo.behind ?? 0}`}${repo.base !== null ? ` · base ${repo.base}` : ''}`}
              </Text>
              {repo.branches.map(b => {
                const pr = prByHead.get(b.name)
                return (
                  <Text key={`br-${repo.root}-${b.name}`} size="caption" wrap="truncate-end" maxLines={1}>
                    <Text color={b.isCurrent ? 'claude' : 'inactive'}>{b.isCurrent ? '● ' : '○ '}</Text>
                    <Text mono>{clip(b.name, 34)}</Text>
                    <Text color={b.isMerged ? 'success' : 'warning'}>{b.isMerged ? ' merged' : ' not merged'}</Text>
                    {pr !== undefined ? prBadge(pr) : <Text dimColor>{' no PR'}</Text>}
                    <Text dimColor>{` · ${b.age}`}</Text>
                  </Text>
                )
              })}
              {otherPrs.length > 0 ? <Text size="caption" dimColor>Other pull requests</Text> : null}
              {otherPrs.map(p => (
                <Box key={`pr-${repo.root}-${p.number}`} flexDirection="row" gap="xs">
                  {prBadge(p)}
                  <Link href={p.url} label={clip(p.title, 40)} />
                </Box>
              ))}
              {repo.prNote !== null ? <Text size="caption" color="warning">{`PRs: ${repo.prNote}`}</Text> : null}
            </Box>
          )
        })}
      </Box>
    )

    // Under Git: the project map. What the vault holds, whether it still matches the files, and the way into Obsidian.
    const staleRepos = map.repos.filter(r => r.isFresh === false).length
    // Fresh is said only when every repo of the map was tested and none changed: a repo that was left out
    // (more than this box reads, or a path that is not inside the workspace) counts as not tested.
    const unknownRepos = map.repos.filter(r => r.isFresh === null).length + map.skipped + (map.repos.length === 0 ? 1 : 0)
    const mapState = staleRepos > 0 ? 'stale' : unknownRepos > 0 ? 'not checked' : 'fresh'
    const askForMap = (): void => void fillMapRequest($).catch(() => undefined)
    const mapCol = (
      <Box flexDirection="column">
        {header(
          'Map',
          map.status === 'ready' ? `${map.areas} area${map.areas === 1 ? '' : 's'} · ${map.files} file${map.files === 1 ? '' : 's'}` : 'project map',
          <Button key="map-refresh" label={mapBusy ? 'Reading…' : 'Refresh'} plain dimColor onPress={() => void refreshMap($).catch(() => undefined)} />,
        )}
        {/* While a read runs, "no map" is not known yet: the atom starts as `none`. */}
        {map.status === 'none' && mapBusy ? <Text size="footnote" dimColor>Reading the project map…</Text> : null}
        {map.status === 'none' && !mapBusy ? (
          <Box flexDirection="column">
            <Text size="footnote" dimColor wrap="wrap" maxLines={3}>{`No project map in ${MAP_DIR} yet. A map lets Claude read one short index before it opens files.`}</Text>
            <Box flexDirection="row" gap="sm">
              <Button key="map-build" label="Build map" plain onPress={askForMap} />
            </Box>
          </Box>
        ) : null}
        {map.status === 'bad' ? (
          <Box flexDirection="column">
            <Text size="footnote" color="warning" wrap="wrap" maxLines={3}>{`${MAP_DIR}/map.json is not a map this version reads.`}</Text>
            <Box flexDirection="row" gap="sm">
              <Button key="map-build" label="Rebuild map" plain onPress={askForMap} />
            </Box>
          </Box>
        ) : null}
        {map.status === 'ready' ? (
          <Box flexDirection="column">
            <Text size="footnote" tabular wrap="truncate-end" maxLines={1}>
              <Text color={staleRepos > 0 ? 'warning' : unknownRepos > 0 ? 'inactive' : 'success'}>{staleRepos > 0 ? '○ ' : '● '}</Text>
              <Text weight="semibold" color={staleRepos > 0 ? 'warning' : unknownRepos > 0 ? 'inactive' : 'success'}>{mapState}</Text>
              <Text dimColor>{` · index ~${fmtTokens(map.indexTokens)} of ~${fmtTokens(map.tokens)} tokens`}</Text>
            </Text>
            {map.repos.map((r, i) => (
              <Text key={`map-repo-${i}`} size="caption" wrap="truncate-end" maxLines={1}>
                <Text color={r.isFresh === false ? 'warning' : r.isFresh === null ? 'inactive' : 'success'}>{r.isFresh === false ? '○ ' : '● '}</Text>
                <Text weight="medium">{r.role}</Text>
                <Text dimColor>{` ${r.path === '.' ? '' : `${clip(r.path, 24)} · `}${r.areas} area${r.areas === 1 ? '' : 's'} · ${r.files} file${r.files === 1 ? '' : 's'} · ~${fmtTokens(r.tokens)}`}</Text>
                {r.isFresh === false ? <Text color="warning">{' · changed since the map'}</Text> : null}
              </Text>
            ))}
            {map.skipped > 0 ? (
              <Text size="caption" dimColor wrap="truncate-end" maxLines={1}>{`${map.skipped} more repo${map.skipped === 1 ? '' : 's'} of the map not read here`}</Text>
            ) : null}
            {map.top.length > 0 ? section('Largest areas') : null}
            {map.top.map((a, i) => (
              <Text key={`map-area-${i}`} size="caption" mono tabular wrap="truncate-end" maxLines={1}>
                <Text color="inactive">{bar(a.tokens, Math.max(1, map.top[0]?.tokens ?? 1), 8)}</Text>
                <Text>{` ${fmtTokens(a.tokens).padStart(6)} `}</Text>
                <Text dimColor>{clip(map.repos.length > 1 ? `${a.role}: ${a.path}` : a.path, 34)}</Text>
              </Text>
            ))}
            <Box flexDirection="row" gap="sm" marginTop="xs">
              <Button key="map-open" label="Open in Obsidian" plain onPress={() => void openInObsidian($).catch(() => undefined)} />
              <Box flexGrow={1} />
              {staleRepos > 0 ? <Button key="map-build" label="Rebuild map" plain onPress={askForMap} /> : null}
            </Box>
            <Text size="caption" dimColor wrap="truncate-end" maxLines={1}>{`${MAP_DIR}/MAP.md`}</Text>
          </Box>
        ) : null}
      </Box>
    )

    const box = (key: string, body: JSX.Element): JSX.Element => (
      <Box key={key} flexDirection="column" borderStyle="round" borderColor="subtle" paddingX={1}>
        {body}
      </Box>
    )

    return (
      <Box flexDirection={isWide ? 'row' : 'column'} gap="sm" alignItems="flex-start">
        {column('workflow', workflow)}
        {column('tokens', tokens)}
        <Box key="git-map" flexDirection="column" width={colWidth} flexShrink={1} gap="sm">
          {box('git', gitCol)}
          {box('map', mapCol)}
        </Box>
      </Box>
    )
  })
}
