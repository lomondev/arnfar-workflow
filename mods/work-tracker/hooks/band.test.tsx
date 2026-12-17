import { expect, test } from 'claude-code/testing'

const BAND = {
  plugin: 'work-tracker',
  component: 'AbovePrompt',
  props: {
    hasSurvey: false,
    isCollapsed: false,
    isWorking: false,
    maxRows: 10,
    bodyColumns: 140,
    scroll: { offset: 0, bodyRows: 10 },
    view: {},
  },
} as const

test('the band draws one line on every surface', async ($, on) => {
  for (const surface of ['terminal', 'desktop', 'vscode', 'mobile'] as const) {
    const ui = await $.ui.mount({ ...BAND, surface })
    const status = await ui.find({ type: 'Text', text: /^Ready$/ })
    expect(status?.text).toBe('Ready')
    const reset = await ui.find({ type: 'Button', key: 'reset' })
    expect(reset).toBeTruthy()
    await ui.unmount()
  }
})

test('the band draws its three columns after a finished task', async ($, on) => {
  let now = 1_000
  on('clock.now', () => ({ value: (now += 500) }))
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: { startedAt: 0, context: { window: 200_000, percent: 42 }, rateLimits: [], cost: { usd: 1.5 } } }))
  on('process.run', () => ({ value: { exitCode: 1, stdout: '', stderr: '', isStdoutTruncated: false, isStderrTruncated: false } }))
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))
  await $.turn.start({ text: 'build it', turnId: 't1' })
  await $.turn.complete({
    answer: '', durationMs: 10, isAborted: false, reason: 'answer', turnId: 't1',
    usage: { input_tokens: 100, output_tokens: 50, cache_read_input_tokens: 0, cache_creation_input_tokens: 0, model: 'm' },
  })
  for (const surface of ['desktop', 'terminal', 'vscode', 'mobile'] as const) {
    const ui = await $.ui.mount({ ...BAND, surface })
    for (const label of ['WORKFLOW', 'TOKENS', 'GIT']) {
      expect((await ui.find({ type: 'Text', text: new RegExp(`^${label}$`) }))?.text).toBe(label)
    }
    expect((await ui.find({ type: 'Text', text: /^ · last 150$/ }))?.text).toBe(' · last 150')
    await ui.unmount()
  }
})
