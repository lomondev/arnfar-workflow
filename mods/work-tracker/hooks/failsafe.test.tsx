import { expect, test } from 'claude-code/testing'

// The tracker only watches. When its own bookkeeping fails, the call it watches must still run once and
// answer as it would without the tracker: the engine skips the failed hook and replays what next(e) settled to.

const USAGE = { startedAt: 0, context: { window: 200_000, percent: 10 }, rateLimits: [], cost: { usd: 0 } }
const RUN = { exitCode: 1, stdout: '', stderr: '', isStdoutTruncated: false, isStderrTruncated: false }
const START = { cwd: '/repo', surface: null, isInteractive: false } as const
/** Lets work a hook started with `void` run on: the module has no timers, so this yields to it. */
const settle = async (): Promise<void> => {
  for (let i = 0; i < 200; i++) await Promise.resolve()
}
const WRITE = { tool: 'Bash', command: 'echo hi > out.txt', description: 'Write', tool_use_id: 'a' } as const

test('a tracker failure after the tool ran keeps the result and does not run the tool again', async ($, on) => {
  let isBroken = false
  let failures = 0
  let ran = 0
  on('clock.now', () => {
    if (isBroken) {
      failures++
      throw new Error('clock is gone')
    }
    return { value: 1_000 }
  })
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: USAGE }))
  on('process.run', () => ({ value: RUN }))
  on('ui.toast', () => ({ value: undefined }))
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('tool.call', () => {
    ran++
    isBroken = true
    return { result: { ok: true }, text: 'written' }
  })

  await $.turn.start({ text: 'write a file', turnId: 't1' })
  const r = await $.tool.call(WRITE)

  expect(failures).toBeGreaterThan(0)
  expect(ran).toBe(1)
  expect(r.text).toBe('written')
  expect(r.isError).not.toBe(true)
})

test('a tracker failure before the tool runs does not stop the tool', async ($, on) => {
  let isBroken = false
  let failures = 0
  let ran = 0
  on('clock.now', () => {
    if (isBroken) {
      failures++
      throw new Error('clock is gone')
    }
    return { value: 1_000 }
  })
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: USAGE }))
  on('process.run', () => ({ value: RUN }))
  on('ui.toast', () => ({ value: undefined }))
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('tool.call', () => {
    ran++
    return { result: { ok: true }, text: 'written' }
  })

  await $.turn.start({ text: 'write a file', turnId: 't1' })
  isBroken = true
  const r = await $.tool.call(WRITE)

  expect(failures).toBeGreaterThan(0)
  expect(ran).toBe(1)
  expect(r.text).toBe('written')
})

test('a tracker failure as a turn starts does not stop the turn', async ($, on) => {
  let failures = 0
  let started = 0
  on('clock.now', () => {
    failures++
    throw new Error('clock is gone')
  })
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: USAGE }))
  on('process.run', () => ({ value: RUN }))
  on('ui.toast', () => ({ value: undefined }))
  on('turn.start', (_, e) => {
    started++
    return { turnId: e.turnId }
  })

  await $.turn.start({ text: 'write a file', turnId: 't1' })

  expect(failures).toBeGreaterThan(0)
  expect(started).toBe(1)
})

test('a tracker failure as a prompt is sent lets the prompt in once, unchanged, and is noted', async ($, on) => {
  let entered = 0
  let noted: string | null = null
  on('state.set', (_, e, next) => {
    if (e.key === 'autoRuns') return { deny: 'state is gone' }
    if (e.key === 'stats') noted = e.value.lastError
    return next(e)
  })
  on('prompt.submit', (_, e) => {
    entered++
    return { text: e.text }
  })

  const r = await $.prompt.submit({ text: 'fix the build', wait: false, origin: { kind: 'composer' } })
  await settle()

  expect(entered).toBe(1)
  expect(r.text).toBe('fix the build')
  expect(r.drop).toBeUndefined()
  // The hook's own .catch ran: the event and the cause are where the tracker keeps its last error.
  expect(noted).toContain('tracker prompt.submit')
  expect(noted).toContain('state is gone')
})

test('a tracker failure inside a tool call runs the tool once, keeps its result, and is noted', async ($, on) => {
  let isBroken = false
  let ran = 0
  let noted: string | null = null
  on('clock.now', () => (isBroken ? { deny: 'clock is gone' } : { value: 1_000 }))
  on('state.set', (_, e, next) => {
    if (e.key === 'stats') noted = e.value.lastError
    return next(e)
  })
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: USAGE }))
  on('process.run', () => ({ value: RUN }))
  on('ui.toast', () => ({ value: undefined }))
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('tool.call', () => {
    ran++
    return { result: { ok: true }, text: 'written' }
  })

  await $.turn.start({ text: 'write a file', turnId: 't1' })
  isBroken = true
  const r = await $.tool.call(WRITE)
  await settle()

  expect(ran).toBe(1)
  expect(r.text).toBe('written')
  expect(r.deny).toBeUndefined()
  expect(noted).toContain('tracker tool.call')
  expect(noted).toContain('clock is gone')
})

test('a git refresh that was cut off does not block every later refresh', async ($, on) => {
  let runs = 0
  let isCutOff = true
  on('clock.now', () => ({ value: 1_000 }))
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: USAGE }))
  on('ui.toast', () => ({ value: undefined }))
  on('ui.open', () => ({ value: { isPlaced: true } }))
  on('command.register', (_, e) => ({ value: { command: e.name } }))
  on('tool.register', (_, e) => ({ value: { tool: e.name } }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  on('process.run', () => {
    runs++
    // The first refresh never comes back: the mod was reloaded, or the app closed, while git ran.
    if (isCutOff) return new Promise(() => undefined)
    return { value: { ...RUN, exitCode: 0, stdout: '/repo' } }
  })

  await $.session.start(START)
  await settle()
  const first = runs
  expect(first).toBeGreaterThan(0)

  // A reload runs session.start again with $.state kept: the flag of the lost refresh must not hold this one.
  isCutOff = false
  await $.session.start(START)
  await settle()
  expect(runs).toBeGreaterThan(first)
})
