import { expect, test } from 'claude-code/testing'

const BOARD = {
  plugin: 'work-tracker',
  component: 'Pane',
  requestId: 'work-board',
  props: {
    title: 'Work board',
    isFocused: false,
    bodyColumns: 140,
    placement: 'dock',
    scroll: { offset: 0, bodyRows: 40 },
    view: {},
  },
} as const

test('the board lists a task, its steps, tokens and an error', async ($, on) => {
  let now = 1_000
  on('clock.now', () => ({ value: (now += 500) }))
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: { startedAt: 0, context: { window: 200_000, percent: 42 }, rateLimits: [], cost: { usd: 1.5 } } }))
  on('process.run', () => ({ value: { exitCode: 1, stdout: '', stderr: '', isStdoutTruncated: false, isStderrTruncated: false } }))
  on('ui.toast', () => ({ value: undefined }))
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))
  let call = 0
  on('tool.call', () => (call++ === 0 ? { result: {} } : { result: {}, isError: true, text: 'Type error in foo.ts' }))

  await $.turn.start({ text: 'fix the build', turnId: 't1' })
  await $.tool.call({ tool: 'Bash', command: 'bun run typecheck', description: 'Typecheck', tool_use_id: 'a' })
  await $.tool.call({ tool: 'Bash', command: 'bun run typecheck', description: 'Typecheck again', tool_use_id: 'b' })
  await $.turn.complete({
    answer: 'done',
    durationMs: 4000,
    isAborted: false,
    reason: 'answer',
    turnId: 't1',
    usage: { input_tokens: 1200, output_tokens: 300, cache_read_input_tokens: 5000, cache_creation_input_tokens: 0, model: 'claude-opus-5-5' },
  })

  for (const surface of ['desktop', 'terminal'] as const) {
    const ui = await $.ui.mount({ ...BOARD, surface })
    expect((await ui.find({ type: 'Text', text: /^Workflow$/ }))?.text).toBe('Workflow')
    expect(await ui.find({ type: 'Button', key: 'task-t1' })).toBeTruthy()
    expect((await ui.find({ type: 'Text', text: /Type error in foo\.ts/ }))?.text).toContain('Type error')
    expect((await ui.find({ type: 'Text', text: /^Tokens$/ }))?.text).toBe('Tokens')
    expect((await ui.find({ type: 'Text', text: /^Git$/ }))?.text).toBe('Git')
    await ui.unmount()
  }
})

test('an error shows its cause on a click, is sent to Claude, and resolves on a passing re-run', async ($, on) => {
  let now = 1_000
  const prompts: string[] = []
  on('clock.now', () => ({ value: (now += 500) }))
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: { startedAt: 0, context: { window: 200_000, percent: 10 }, rateLimits: [], cost: { usd: 0 } } }))
  on('process.run', () => ({ value: { exitCode: 1, stdout: '', stderr: '', isStdoutTruncated: false, isStderrTruncated: false } }))
  on('ui.toast', () => ({ value: undefined }))
  on('ui.open', () => ({ value: { isPlaced: true } }))
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))
  on('prompt.submit', (_, e) => {
    prompts.push(e.text)
    return { text: e.text }
  })
  let pass = false
  on('tool.call', () => (pass ? { result: {} } : { result: {}, isError: true, text: 'src/a.ts(3,1): error TS2322\nType string is not assignable to number' }))

  const done = (turnId: string) =>
    $.turn.complete({
      answer: '', durationMs: 10, isAborted: false, reason: 'answer', turnId,
      usage: { input_tokens: 1, output_tokens: 1, cache_read_input_tokens: 0, cache_creation_input_tokens: 0, model: 'm' },
    })

  await $.turn.start({ text: 'build', turnId: 't1' })
  await $.tool.call({ tool: 'Bash', command: 'bun run typecheck', description: 'Typecheck', tool_use_id: 'a' })
  await done('t1')

  // Auto-fix sent the open error, with its command and cause.
  expect(prompts.length).toBe(1)
  expect(prompts[0]).toContain('bun run typecheck')
  expect(prompts[0]).toContain('TS2322')

  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect((await ui.find({ type: 'Text', text: /ERRORS · 1 OPEN/ }))?.text).toContain('1 OPEN')
  await ui.press({ key: 'err-row-a' })
  expect((await ui.find({ type: 'Text', text: /not assignable to number/ }))?.text).toContain('TS2322')
  await ui.press({ key: 'err-fix-a' })
  expect(prompts.length).toBe(2)

  // The same check passing later resolves it; nothing more is sent.
  pass = true
  await $.turn.start({ text: 'fix', turnId: 't2' })
  await $.tool.call({ tool: 'Bash', command: 'cd x && bun run typecheck', description: 'Typecheck', tool_use_id: 'b' })
  await done('t2')
  expect(prompts.length).toBe(2)
  expect((await ui.find({ type: 'Text', text: /ERRORS · NONE OPEN/ }))?.text).toContain('NONE OPEN')
  expect((await ui.find({ type: 'Text', text: /passed on re-run/ }))?.text).toContain('re-run')
  await ui.unmount()
})

const USAGE = { input_tokens: 1, output_tokens: 1, cache_read_input_tokens: 0, cache_creation_input_tokens: 0, model: 'm' }

test('a failed read-only probe is closed by itself and never sent', async ($, on) => {
  let now = 1_000
  const prompts: string[] = []
  on('clock.now', () => ({ value: (now += 500) }))
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: { startedAt: 0, context: { window: 200_000, percent: 10 }, rateLimits: [], cost: { usd: 0 } } }))
  on('process.run', () => ({ value: { exitCode: 1, stdout: '', stderr: '', isStdoutTruncated: false, isStderrTruncated: false } }))
  on('ui.toast', () => ({ value: undefined }))
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))
  on('prompt.submit', (_, e) => {
    prompts.push(e.text)
    return { text: e.text }
  })
  on('tool.call', () => ({ result: {}, isError: true, text: 'fatal: not a git repository (or any of the parent directories): .git' }))

  await $.turn.start({ text: 'push to main', turnId: 'p1' })
  await $.tool.call({
    tool: 'Bash',
    command: 'git status 2>&1 | head -20; ls -la | head -40; git -C .. rev-parse --show-toplevel 2>&1',
    description: 'Check git state and folder contents',
    tool_use_id: 'probe-1',
  })
  await $.turn.complete({ answer: '', durationMs: 10, isAborted: false, reason: 'answer', turnId: 'p1', usage: USAGE })

  expect(prompts.length).toBe(0)
  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect((await ui.find({ type: 'Text', text: /ERRORS · NONE OPEN/ }))?.text).toBe('ERRORS · NONE OPEN')
  expect((await ui.find({ type: 'Text', text: /probe, not sent/ }))?.text).toContain('probe')
  await ui.unmount()
})

test('an error is sent once, Claude closes it with the tool, and it is never sent again', async ($, on) => {
  let now = 1_000
  const prompts: string[] = []
  on('clock.now', () => ({ value: (now += 500) }))
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: { startedAt: 0, context: { window: 200_000, percent: 10 }, rateLimits: [], cost: { usd: 0 } } }))
  on('process.run', () => ({ value: { exitCode: 1, stdout: '', stderr: '', isStdoutTruncated: false, isStderrTruncated: false } }))
  on('ui.toast', () => ({ value: undefined }))
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))
  on('prompt.submit', (_, e) => {
    prompts.push(e.text)
    return { text: e.text }
  })
  on('tool.call', () => ({ result: {}, isError: true, text: 'make: *** [build] Error 2' }))
  const done = (turnId: string) => $.turn.complete({ answer: '', durationMs: 10, isAborted: false, reason: 'answer', turnId, usage: USAGE })

  await $.turn.start({ text: 'build', turnId: 'r1' })
  await $.tool.call({ tool: 'Bash', command: 'make build', description: 'Build', tool_use_id: 'toolu_build_1' })
  await $.tool.call({ tool: 'Bash', command: 'make deploy', description: 'Deploy', tool_use_id: 'toolu_deploy_2' })
  await done('r1')
  expect(prompts.length).toBe(1)
  expect(prompts[0]).toContain('id: toolu_build_1')
  expect(prompts[0]).toContain('mcp__work-tracker__resolve_error')

  // The fix turn: one closed as not relevant, the other left unanswered.
  await $.turn.start({ text: prompts[0] ?? '', turnId: 'r2' })
  const closed = await $.tool.call({
    tool: 'mcp__work-tracker__resolve_error',
    id: 'toolu_build_1',
    outcome: 'not_relevant',
    note: 'A one-off probe.',
    tool_use_id: 'x1',
  })
  expect(JSON.stringify(closed.result)).toContain('Closed')
  await done('r2')
  // Sent once already: the unanswered one is not sent again, it waits for the user.
  await $.turn.start({ text: 'next', turnId: 'r3' })
  await done('r3')
  expect(prompts.length).toBe(1)

  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect((await ui.find({ type: 'Text', text: /ERRORS · NONE OPEN · 1 NEED YOU/ }))?.text).toContain('1 NEED YOU')
  expect((await ui.find({ type: 'Text', text: /closed by Claude/ }))?.text).toContain('Claude')
  await ui.unmount()
})

test('a check that fails behind a pipe is detected, and fixed is refused until it passes', async ($, on) => {
  let now = 1_000
  const prompts: string[] = []
  on('clock.now', () => ({ value: (now += 500) }))
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: { startedAt: 0, context: { window: 200_000, percent: 10 }, rateLimits: [], cost: { usd: 0 } } }))
  on('process.run', () => ({ value: { exitCode: 1, stdout: '', stderr: '', isStdoutTruncated: false, isStderrTruncated: false } }))
  on('ui.toast', () => ({ value: undefined }))
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))
  on('prompt.submit', (_, e) => {
    prompts.push(e.text)
    return { text: e.text }
  })
  let out = ' 12 pass\n 3 fail\nRan 15 tests across 4 files.'
  on('tool.call', () => ({ result: {}, text: out }))
  const done = (turnId: string) => $.turn.complete({ answer: '', durationMs: 10, isAborted: false, reason: 'answer', turnId, usage: USAGE })

  await $.turn.start({ text: 'test', turnId: 'm1' })
  await $.tool.call({ tool: 'Bash', command: 'bun test 2>&1 | tail -5', description: 'Run tests', tool_use_id: 'toolu_masked_1' })
  await done('m1')
  expect(prompts.length).toBe(1)
  expect(prompts[0]).toContain('3 fail')

  const refused = await $.tool.call({ tool: 'mcp__work-tracker__resolve_error', id: 'toolu_masked_1', outcome: 'fixed', note: 'done', tool_use_id: 'x2' })
  expect(JSON.stringify(refused.result)).toContain('Not closed')

  out = ' 15 pass\n 0 fail\nRan 15 tests across 4 files.'
  await $.turn.start({ text: 'fix', turnId: 'm2' })
  await $.tool.call({ tool: 'Bash', command: 'bun test 2>&1 | tail -5', description: 'Run tests', tool_use_id: 'toolu_masked_2' })
  await done('m2')
  expect(prompts.length).toBe(1)
  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect((await ui.find({ type: 'Text', text: /ERRORS · NONE OPEN/ }))?.text).toBe('ERRORS · NONE OPEN')
  expect((await ui.find({ type: 'Text', text: /passed on re-run/ }))?.text).toContain('re-run')
  await ui.unmount()
})

test('an error the store already counted as sent is not sent again after the state is lost', async ($, on) => {
  let now = 1_000
  const prompts: string[] = []
  const store = new Map<string, unknown>([['sent', { toolu_lost_1: 1 }]])
  on('store.get', (_, e) => ({ value: store.get(e.key) }))
  on('store.set', (_, e) => {
    store.set(e.key, e.value)
    return { value: undefined }
  })
  on('clock.now', () => ({ value: (now += 500) }))
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: { startedAt: 0, context: { window: 200_000, percent: 10 }, rateLimits: [], cost: { usd: 0 } } }))
  on('process.run', () => ({ value: { exitCode: 1, stdout: '', stderr: '', isStdoutTruncated: false, isStderrTruncated: false } }))
  on('ui.toast', () => ({ value: undefined }))
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))
  on('prompt.submit', (_, e) => {
    prompts.push(e.text)
    return { text: e.text }
  })
  on('tool.call', () => ({ result: {}, isError: true, text: 'make: *** [build] Error 2' }))

  // The state holds the error as never sent (fixAttempts 0); the store says it went out once.
  await $.turn.start({ text: 'build', turnId: 's1' })
  await $.tool.call({ tool: 'Bash', command: 'make build', description: 'Build', tool_use_id: 'toolu_lost_1' })
  await $.tool.call({ tool: 'Bash', command: 'make lint-docs', description: 'Docs', tool_use_id: 'toolu_new_2' })
  await $.turn.complete({ answer: '', durationMs: 10, isAborted: false, reason: 'answer', turnId: 's1', usage: USAGE })

  expect(prompts.length).toBe(1)
  expect(prompts[0]).toContain('id: toolu_new_2')
  expect(prompts[0]).not.toContain('toolu_lost_1')
  expect((store.get('sent') as Record<string, number>).toolu_new_2).toBe(1)
})
