import { expect, mock, test } from 'claude-code/testing'
import type { TestBody } from 'claude-code/testing'

const BOARD = {
  plugin: 'work-tracker',
  component: 'Pane',
  requestId: 'work-board',
  props: {
    title: 'Work board',
    isFocused: false,
    bodyColumns: 140,
    placement: 'dock',
    scroll: { offset: 0, bodyRows: 60 },
    view: {},
  },
} as const

const SCREEN = { surface: 'desktop', isInteractive: true, isFullscreen: false, columns: 120 } as const
const RUN = { exitCode: 1, stdout: '', stderr: '', isStdoutTruncated: false, isStderrTruncated: false }
const ok = (stdout: string) => ({ value: { ...RUN, exitCode: 0, stdout } })

// The line project-map.mjs hashes a repo with. The mod must run the very same one, or a fresh map reads as stale.
const FINGERPRINT_SH =
  'r=$(cd "$2" && pwd -P) || exit 9; case "$(pwd -P)/" in "$r"/*) ;; *) exit 9 ;; esac; export GIT_CONFIG_COUNT=2 GIT_CONFIG_KEY_0=safe.bareRepository GIT_CONFIG_VALUE_0=explicit GIT_CONFIG_KEY_1=core.fsmonitor GIT_CONFIG_VALUE_1=false GIT_OPTIONAL_LOCKS=0; git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 9; { git ls-files -s -- . ":(exclude)$1"; echo ---; git diff-files -p --no-ext-diff --no-textconv -- . ":(exclude)$1"; echo ---; git ls-files -o --exclude-standard -- . ":(exclude)$1"; } | git hash-object --stdin'

const FRESH = 'a'.repeat(40)
const OTHER = 'b'.repeat(40)

const MAP = {
  version: 1,
  tool: 'project-map',
  out: 'docs/map',
  totals: { areas: 3, files: 21, lines: 900, tokens: 9000, indexTokens: 310 },
  repos: [
    {
      role: 'backend',
      path: 'api',
      exclude: '.project-map-none',
      fingerprint: `git:${FRESH}`,
      files: 9,
      lines: 500,
      tokens: 6000,
      areas: [{ path: 'src/modules/orders', note: 'backend/src/modules/orders', files: 9, lines: 500, tokens: 6000, uses: 1, usedBy: 0 }],
    },
    {
      role: 'frontend',
      path: 'web',
      exclude: '.project-map-none',
      fingerprint: `git:${FRESH}`,
      files: 12,
      lines: 400,
      tokens: 3000,
      areas: [
        { path: 'src/features/orders', note: 'frontend/src/features/orders', files: 8, lines: 300, tokens: 2400, uses: 2, usedBy: 1 },
        { path: '', note: 'frontend/_root', files: 4, lines: 100, tokens: 600, uses: 0, usedBy: 0 },
      ],
    },
  ],
}

type Call = { argv: readonly string[]; cwd: string | undefined }
type World = { calls: Call[]; reads: string[]; fills: string[]; fillModes: string[]; toasts: string[]; settle: () => Promise<void> }
/** The prompt box of the session: what the person has typed, and whether it takes a fill (not under a dialog). `hold` keeps the read of map.json waiting. */
type Box = { draft?: string; isFilled?: boolean; hold?: Promise<void> }

/** The engine under the mod: a workspace `/ws` (a git repo) whose map.json is `text`, or has none when it is null. */
function workspace(
  on: Parameters<TestBody>[1],
  text: string | null,
  hashOf: (cwd: string) => string,
  cwd = '/ws',
  canOpen = true,
  box: Box = {},
): World {
  const calls: Call[] = []
  const reads: string[] = []
  const fills: string[] = []
  const fillModes: string[] = []
  const toasts: string[] = []
  // The map is read by work nobody awaits (`void refreshMap`): the clock's settle lets it run to its end.
  const clock = mock.clock(on)
  on('session.cwd', () => ({ value: cwd }))
  on('ui.toast', (_, e) => {
    toasts.push(e.text)
    return { value: undefined }
  })
  on('ui.open', () => ({ value: { isPlaced: true } }))
  on('command.register', (_, e) => ({ value: { command: e.name } }))
  on('command.run', () => ({ text: '' }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  on('prompt.read', () => ({ value: { text: box.draft ?? '', cursor: (box.draft ?? '').length } }))
  on('prompt.fill', (_, e) => {
    fills.push(e.text)
    fillModes.push(e.mode)
    return { isFilled: box.isFilled ?? true, text: e.text, cursor: e.text.length }
  })
  on('fs.read', async (_, e) => {
    if (box.hold !== undefined) await box.hold
    reads.push(e.path)
    if (text !== null && e.path === '/ws/docs/map/map.json') return { value: text }
    throw new Error('ENOENT')
  })
  on('process.run', (_, e) => {
    const at = e.init?.cwd
    calls.push({ argv: e.argv, cwd: at })
    if (e.argv[0] === 'git' && e.argv.includes('--show-toplevel')) return ok(`${cwd}\n`)
    if (e.argv[0] === 'sh') return ok(`${hashOf(at ?? '')}\n`)
    if (e.argv[0] === 'open' && canOpen) return ok('')
    return { value: RUN }
  })
  return { calls, reads, fills, fillModes, toasts, settle: () => clock.settle() }
}

/** `/board`, as a person types it, and the read of the map it starts run to its end. */
async function openBoard($: Parameters<TestBody>[0], w: World): Promise<void> {
  await $.command.run({ command: 'board', args: '', origin: { kind: 'composer' }, presentation: SCREEN })
  await w.settle()
}

test('the board shows the project map under Git: what it holds, which repo changed since, and the way into Obsidian', async ($, on) => {
  const w = workspace(on, JSON.stringify(MAP), cwd => (cwd === '/ws/web' ? OTHER : FRESH))
  const { calls, fills, toasts } = w
  await openBoard($, w)

  for (const surface of ['desktop', 'terminal'] as const) {
    const ui = await $.ui.mount({ ...BOARD, surface })
    expect((await ui.find({ type: 'Text', text: /^Git$/ }))?.text).toBe('Git')
    expect((await ui.find({ type: 'Text', text: /^Map$/ }))?.text).toBe('Map')
    expect((await ui.find({ type: 'Text', text: /3 areas · 21 files/ }))?.text).toContain('3 areas')
    expect((await ui.find({ type: 'Text', text: /index ~310 of ~9\.0k tokens/ }))?.text).toContain('stale')
    expect((await ui.find({ type: 'Text', text: /backend api · 1 area · 9 files/ }))?.text).not.toContain('changed since the map')
    expect((await ui.find({ type: 'Text', text: /frontend web · 2 areas · 12 files/ }))?.text).toContain('changed since the map')
    expect((await ui.find({ type: 'Text', text: /backend: src\/modules\/orders/ }))?.text).toContain('6.0k')
    expect((await ui.find({ type: 'Text', text: /frontend: \(root files\)/ }))?.text).toContain('600')
    expect(await ui.find({ type: 'Button', key: 'map-open' })).toBeTruthy()
    await ui.unmount()
  }

  // One test per repo of the map, with the generator's own line, the left-out folder as an argument, in the repo's folder.
  const tests = calls.filter(c => c.argv[0] === 'sh')
  expect(tests.map(c => c.cwd)).toEqual(['/ws/api', '/ws/web'])
  for (const c of tests) expect([...c.argv]).toEqual(['sh', '-c', FINGERPRINT_SH, 'sh', '.project-map-none', '/ws'])

  // A stale map offers a rebuild: it fills the prompt box and sends nothing.
  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  await ui.press({ key: 'map-build' })
  expect(fills.length).toBe(1)
  expect(fills[0]).toContain('project map')

  // Open in Obsidian hands the index of the vault to the system's opener, as an address and nothing more.
  await ui.press({ key: 'map-open' })
  const opened = calls.filter(c => c.argv[0] === 'open')
  expect(opened.map(c => [...c.argv])).toEqual([['open', 'obsidian://open?path=%2Fws%2Fdocs%2Fmap%2FMAP.md']])
  expect(toasts.some(t => t.includes('handed to Obsidian'))).toBe(true)
  await ui.unmount()
})

test('a machine with no opener for the address says how to open the vault by hand', async ($, on) => {
  const w = workspace(on, JSON.stringify(MAP), () => FRESH, '/ws', false)
  await openBoard($, w)
  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  await ui.press({ key: 'map-open' })
  expect(w.calls.filter(c => c.argv.some(a => a.startsWith('obsidian://'))).map(c => c.argv[0])).toEqual(['open', 'xdg-open', 'cmd'])
  expect(w.toasts.some(t => t.includes('Open folder as vault'))).toBe(true)
  await ui.unmount()
})

test('a map that matches every repo is fresh and offers no rebuild', async ($, on) => {
  const w = workspace(on, JSON.stringify(MAP), () => FRESH)
  await openBoard($, w)
  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect((await ui.find({ type: 'Text', text: /index ~310/ }))?.text).toContain('fresh')
  expect(await ui.find({ type: 'Button', key: 'map-build' })).toBeFalsy()
  await ui.unmount()
})

test('a workspace with no map says so and offers to build one', async ($, on) => {
  const w = workspace(on, null, () => FRESH)
  const { reads, calls, fills } = w
  await openBoard($, w)
  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect((await ui.find({ type: 'Text', text: /No project map in docs\/map yet/ }))?.text).toContain('No project map')
  expect(await ui.find({ type: 'Button', key: 'map-open' })).toBeFalsy()
  await ui.press({ key: 'map-build' })
  expect(fills.length).toBe(1)
  await ui.unmount()
  // Looked for once: the session folder is its own git root here, and it has no folder above it but the disk's root.
  expect(reads).toEqual(['/ws/docs/map/map.json'])
  expect(calls.filter(c => c.argv[0] === 'sh').length).toBe(0)
})

test('a session inside one repo of a workspace finds the map of the folder above its git root', async ($, on) => {
  const w = workspace(on, JSON.stringify(MAP), () => FRESH, '/ws/api')
  const { reads, calls } = w
  await openBoard($, w)
  expect(reads).toEqual(['/ws/api/docs/map/map.json', '/ws/docs/map/map.json'])
  // The repos of the map are tested from the folder that holds the map, not from the session's folder.
  expect(calls.filter(c => c.argv[0] === 'sh').map(c => c.cwd)).toEqual(['/ws/api', '/ws/web'])
  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect((await ui.find({ type: 'Text', text: /index ~310/ }))?.text).toContain('fresh')
  await ui.unmount()
})

for (const [name, text] of [
  ['text that is not JSON', 'not json'],
  ['a list', '[]'],
  ['another version', JSON.stringify({ ...MAP, version: 99 })],
  ['no repos', JSON.stringify({ version: 1 })],
] as const) {
  test(`a map.json that is no map of this version (${name}) is shown as such, and nothing is run for it`, async ($, on) => {
    const w = workspace(on, text, () => FRESH)
    await openBoard($, w)
    const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
    expect((await ui.find({ type: 'Text', text: /is not a map this version reads/ }))?.text).toContain('map.json')
    expect(await ui.find({ type: 'Button', key: 'map-open' })).toBeFalsy()
    await ui.unmount()
    expect(w.calls.filter(c => c.argv[0] === 'sh').length).toBe(0)
  })
}

test('a repo path of map.json that leaves the workspace is dropped, and a left-out folder is only ever an argument', async ($, on) => {
  const hostile = {
    ...MAP,
    repos: [
      { ...MAP.repos[0], role: 'up', path: '../../etc' },
      { ...MAP.repos[0], role: 'abs', path: '/etc' },
      { ...MAP.repos[0], role: 'home', path: '~/x' },
      { ...MAP.repos[0], role: 'odd', path: 'api', exclude: '"; touch /tmp/pwned; echo "' },
      { ...MAP.repos[0], role: 'climb', path: 'web', exclude: '../../secret' },
      { ...MAP.repos[0], role: 'nofp', path: 'docs', fingerprint: 'stat:123' },
    ],
  }
  const w = workspace(on, JSON.stringify(hostile), () => FRESH)
  const { calls } = w
  await openBoard($, w)
  const tests = calls.filter(c => c.argv[0] === 'sh')
  // Only the two repos inside the workspace that carry a git fingerprint are tested.
  expect(tests.map(c => c.cwd)).toEqual(['/ws/api', '/ws/web'])
  // The script is the fixed line; the value of map.json is argv[4] and nothing else. One that climbs out is replaced.
  expect([...(tests[0]?.argv ?? [])]).toEqual(['sh', '-c', FINGERPRINT_SH, 'sh', '"; touch /tmp/pwned; echo "', '/ws'])
  expect([...(tests[1]?.argv ?? [])]).toEqual(['sh', '-c', FINGERPRINT_SH, 'sh', '.project-map-none', '/ws'])

  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect(await ui.find({ type: 'Text', text: /^● up/ })).toBeFalsy()
  expect(await ui.find({ type: 'Text', text: /abs / })).toBeFalsy()
  // A repo this mod cannot test is not called fresh.
  expect((await ui.find({ type: 'Text', text: /index ~310/ }))?.text).toContain('not checked')
  await ui.unmount()
})

// Fresh is a claim about every repo of the map. A repo this box did not test must not be covered by it.
for (const [name, map, shown] of [
  [
    'nine repos, the ninth changed and is past the eight this box reads',
    { ...MAP, repos: Array.from({ length: 9 }, (_, i) => ({ ...MAP.repos[0], role: `r${i}`, path: `p${i}` })) },
    /1 more repo of the map not read here/,
  ],
  ['its only repo has a path outside the workspace', { ...MAP, repos: [{ ...MAP.repos[0], path: '/etc' }] }, /1 more repo of the map not read here/],
  ['it names no repo', { ...MAP, repos: [] }, /index ~310/],
  ['a repo path holds a control character', { ...MAP, repos: [{ ...MAP.repos[0], path: 'api\u001b[2J' }] }, /1 more repo of the map not read here/],
] as const) {
  test(`a map is not called fresh when a repo of it was not tested (${name})`, async ($, on) => {
    const w = workspace(on, JSON.stringify(map), cwd => (cwd === '/ws/p8' ? OTHER : FRESH))
    await openBoard($, w)
    for (const surface of ['desktop', 'terminal'] as const) {
      const ui = await $.ui.mount({ ...BOARD, surface })
      const state = (await ui.find({ type: 'Text', text: /index ~310/ }))?.text ?? ''
      expect(state).toContain('not checked')
      expect(state).not.toContain('fresh')
      expect(await ui.find({ type: 'Text', text: shown })).toBeTruthy()
      // The totals are those of the whole map, not of the repos read.
      expect((await ui.find({ type: 'Text', text: /3 areas · 21 files/ }))?.text).toContain('21 files')
      await ui.unmount()
    }
    // Nothing is run in a folder outside the workspace, and no ninth repo is tested.
    expect(w.calls.filter(c => c.argv[0] === 'sh').every(c => (c.cwd ?? '').startsWith('/ws/'))).toBe(true)
    expect(w.calls.filter(c => c.argv[0] === 'sh').length).toBeLessThan(9)
  })
}

test('a role name of map.json reaches the board without its control characters', async ($, on) => {
  const w = workspace(on, JSON.stringify({ ...MAP, repos: [{ ...MAP.repos[0], role: 'back\u001b[31mend' }, { ...MAP.repos[0], role: 'backend', path: 'web' }] }), () => FRESH)
  await openBoard($, w)
  const ui = await $.ui.mount({ ...BOARD, surface: 'terminal' })
  // Two repos that end up with one name are both drawn.
  expect((await ui.find({ type: 'Text', text: /back\[31mend api/ }))?.text).not.toContain('\u001b')
  expect(await ui.find({ type: 'Text', text: /backend web/ })).toBeTruthy()
  await ui.unmount()
})

test('git that gives no hash leaves a repo not checked, never fresh', async ($, on) => {
  const w = workspace(on, JSON.stringify(MAP), () => 'fatal: not a git repository')
  await openBoard($, w)
  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect((await ui.find({ type: 'Text', text: /index ~310/ }))?.text).toContain('not checked')
  expect((await ui.find({ type: 'Text', text: /frontend web/ }))?.text).not.toContain('changed since the map')
  await ui.unmount()
})

test('the map is read again when a main turn ends', async ($, on) => {
  let hash = FRESH
  const w = workspace(on, JSON.stringify(MAP), () => hash)
  on('session.usage', () => ({ value: { startedAt: 0, context: { window: 200_000, percent: 10 }, rateLimits: [], cost: { usd: 0 } } }))
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))
  await openBoard($, w)
  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect((await ui.find({ type: 'Text', text: /index ~310/ }))?.text).toContain('fresh')

  hash = OTHER
  await $.turn.start({ text: 'edit a file', turnId: 't1' })
  await $.turn.complete({
    answer: 'done',
    durationMs: 10,
    isAborted: false,
    reason: 'answer',
    turnId: 't1',
    usage: { input_tokens: 1, output_tokens: 1, cache_read_input_tokens: 0, cache_creation_input_tokens: 0, model: 'm' },
  })
  await w.settle()
  expect((await ui.find({ type: 'Text', text: /index ~310/ }))?.text).toContain('stale')
  await ui.unmount()
})

// Added in 0.6.1, after the review of 0.6.0. The first two are reads the README names that had no test: a
// change that removed one failed nothing.
test('session start alone reads the map: no /board, no turn', async ($, on) => {
  const w = workspace(on, JSON.stringify(MAP), () => FRESH)
  await $.session.start({ cwd: '/ws', surface: null, isInteractive: false })
  await w.settle()
  expect(w.reads).toContain('/ws/docs/map/map.json')
  expect(w.calls.filter(c => c.argv[0] === 'sh').map(c => c.cwd)).toEqual(['/ws/api', '/ws/web'])
})

test('a press on Refresh reads the map again', async ($, on) => {
  const w = workspace(on, JSON.stringify(MAP), () => FRESH)
  await openBoard($, w)
  const before = w.calls.filter(c => c.argv[0] === 'sh').length
  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  await ui.press({ key: 'map-refresh' })
  await w.settle()
  expect(w.calls.filter(c => c.argv[0] === 'sh').length).toBe(before + 2)
  await ui.unmount()
})

// Build map and Rebuild map put a request into the prompt box. A fill with no mode replaces the draft: what the
// person had typed was lost. Now the request goes after it, and a box that takes no text is said in a toast.
for (const [name, text, press] of [
  ['Build map, no map yet', null, 'Build map'],
  ['Rebuild map, a stale map', JSON.stringify(MAP), 'Rebuild map'],
] as const) {
  test(`${name}: a typed draft is kept and the request goes after it`, async ($, on) => {
    const w = workspace(on, text, () => OTHER, '/ws', true, { draft: 'half a thought' })
    await openBoard($, w)
    const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
    expect(await ui.find({ type: 'Button', key: 'map-build', text: press })).toBeTruthy()
    await ui.press({ key: 'map-build' })
    await ui.unmount()
    expect(w.fillModes).toEqual(['append'])
    expect(w.fills[0]?.startsWith('\nBuild or refresh the project map')).toBe(true)
    expect(w.toasts).toEqual([])
  })
}

test('Build map with an empty prompt box fills it, and a box that takes no text is said in a toast', async ($, on) => {
  const w = workspace(on, null, () => FRESH, '/ws', true, { draft: '  ', isFilled: false })
  await openBoard($, w)
  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  await ui.press({ key: 'map-build' })
  await ui.unmount()
  // Only blanks in the box: nothing of the person's to keep, so the request replaces them.
  expect(w.fillModes).toEqual(['replace'])
  expect(w.fills[0]?.startsWith('Build or refresh the project map')).toBe(true)
  expect(w.toasts).toEqual(['The prompt box took no text. Ask Claude to build the project map.'])
})

// The atom starts as "no map". Until the first read has ended that is not known, so the box must not say it.
test('while the first read of the map runs the box says so, and offers no build', async ($, on) => {
  let release: () => void = () => undefined
  const hold = new Promise<void>(done => {
    release = done
  })
  const w = workspace(on, JSON.stringify(MAP), () => FRESH, '/ws', true, { hold })
  await $.command.run({ command: 'board', args: '', origin: { kind: 'composer' }, presentation: SCREEN })
  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect((await ui.find({ type: 'Text', text: /^Reading the project map/ }))?.text).toContain('Reading the project map')
  expect(await ui.find({ type: 'Text', text: /No project map in docs\/map yet/ })).toBeFalsy()
  expect(await ui.find({ type: 'Button', key: 'map-build' })).toBeFalsy()
  release()
  await w.settle()
  expect(await ui.find({ type: 'Text', text: /^Reading the project map/ })).toBeFalsy()
  expect((await ui.find({ type: 'Text', text: /index ~310/ }))?.text).toContain('fresh')
  await ui.unmount()
})
