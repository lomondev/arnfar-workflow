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
