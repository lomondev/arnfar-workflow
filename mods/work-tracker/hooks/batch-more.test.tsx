import type { AgentInfo } from 'claude-code'
import { expect, test } from 'claude-code/testing'
import type { TestBody } from 'claude-code/testing'

// The edges of "one batch when the work has ended" (batch.test.tsx holds the main road). Most of these cases
// were written by a review that broke the hooks module one behaviour at a time and looked for a test that
// noticed: each one fails on the change it is named for.

const BAND = {
  plugin: 'work-tracker',
  component: 'AbovePrompt',
  props: { hasSurvey: false, isCollapsed: false, isWorking: false, maxRows: 10, bodyColumns: 140, scroll: { offset: 0, bodyRows: 10 }, view: {} },
} as const
const BOARD = {
  plugin: 'work-tracker',
  component: 'Pane',
  requestId: 'work-board',
  props: { title: 'Work board', isFocused: false, bodyColumns: 140, placement: 'dock', scroll: { offset: 0, bodyRows: 40 }, view: {} },
} as const

const SCREEN = { isFullscreen: false, columns: 80 } as const
const SESSION_USAGE = { startedAt: 0, context: { window: 200_000, percent: 10 }, rateLimits: [], cost: { usd: 0 } }
const RUN = { exitCode: 1, stdout: '', stderr: '', isStdoutTruncated: false, isStderrTruncated: false }
const USAGE = { input_tokens: 1, output_tokens: 1, cache_read_input_tokens: 0, cache_creation_input_tokens: 0, model: 'm' }
const launched = (taskId: string): string => `Workflow launched in background. Task ID: ${taskId}\nSummary: Review the change`
const note = (taskId: string, toolUseId: string, status: string, body = 'x'): string =>
  `<task-notification>\n${taskId !== '' ? `<task-id>${taskId}</task-id>\n` : ''}${toolUseId !== '' ? `<tool-use-id>${toolUseId}</tool-use-id>\n` : ''}<status>${status}</status>\n<summary>x</summary>\n<result>${body}</result>\n</task-notification>`

type Kit = Parameters<TestBody>[0]
type On = Parameters<TestBody>[1]
/** How the engine answers a Workflow call: a launch, an error, a refusal, or an answer that launched nothing and is no error. */
type Mode = 'ok' | 'error' | 'deny' | 'not-launched'

function engine(on: On, clock: { now: number; step: number }, flow: { mode: Mode; ids: Record<string, string> } = { mode: 'ok', ids: {} }): { prompts: string[]; toasts: string[] } {
  const prompts: string[] = []
  const toasts: string[] = []
  let created = 0
  on('session.surfaces', () => ({ value: ['desktop'] }))
  on('store.get', () => ({ value: undefined }))
  on('store.set', () => ({ value: undefined }))
  on('clock.now', () => ({ value: (clock.now += clock.step) }))
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: SESSION_USAGE }))
  on('process.run', () => ({ value: RUN }))
  on('ui.toast', (_, e) => {
    toasts.push(e.text)
    return { value: undefined }
  })
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))
  on('session.state', (_, e) => ({ status: e.status }))
  on('prompt.submit', (_, e) => {
    if (e.origin.kind === 'plugin') prompts.push(e.text)
    return { text: e.text }
  })
  on('tool.call', (_, e) => {
    const tool: string = e.tool
    if (tool === 'Workflow') {
      if (flow.mode === 'error') return { result: {}, isError: true, text: 'Workflow script failed to parse. Task ID: none' }
      if (flow.mode === 'deny') return { deny: 'Workflow is not allowed here' }
      if (flow.mode === 'not-launched') return { result: { error: 'SyntaxError: Unexpected token' }, text: 'Workflow script has a syntax error and was not launched: Unexpected token' }
      return { result: {}, text: launched(flow.ids[e.tool_use_id] ?? 'w6v543ggm') }
    }
    // A list tool that names no id for the line it made (seen on no build; the tracker must not count such a line).
    if (tool === 'TaskCreate' && e.tool_use_id === 'tc_no_id') return { result: {} }
    if (tool === 'TaskCreate') return { result: { task: { id: String(++created) } } }
    if (tool === 'TaskStop' || tool === 'TaskUpdate' || tool.endsWith('update_plan')) return { result: {} }
    return { result: {}, isError: true, text: 'make: *** [build] Error 2' }
  })
  return { prompts, toasts }
}

const fail = ($: Kit, n: number, agentId?: string) =>
  $.tool.call({ tool: 'Bash', command: `make part-${n}`, description: `Build part ${n}`, tool_use_id: `toolu_part_${n}`, ...(agentId !== undefined ? { agentId } : {}) })
const done = ($: Kit, turnId: string, agentId?: string) =>
  $.turn.complete({ answer: 'Done.', durationMs: 10, isAborted: false, reason: 'answer', turnId, usage: USAGE, ...(agentId !== undefined ? { agentId } : {}) })
const person = ($: Kit, text: string) => $.prompt.submit({ text, wait: false, origin: { kind: 'sdk' } })
const agent = (id: string, status: string): AgentInfo => ({ id, status }) as unknown as AgentInfo

test('two looks at once send one batch', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })
  await person($, 'review')
  await $.session.state({ status: 'busy' })
  await $.turn.start({ text: 'review', turnId: 'c1' })
  await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_c' })
  await fail($, 1)
  await done($, 'c1')
  await $.session.state({ status: 'idle' })
  expect(prompts.length).toBe(0)
  await $.prompt.submit({ text: note('w6v543ggm', 'toolu_wf_c', 'completed'), wait: false, origin: { kind: 'task-notification' } })
  await $.session.state({ status: 'busy' })
  await $.turn.start({ text: '', turnId: 'c2' })
  await done($, 'c2')
  await Promise.all([$.session.state({ status: 'idle' }), $.session.state({ status: 'idle' }), $.session.state({ status: 'idle' })])
  expect(prompts.length).toBe(1)
})

test('of two agents at work, the end of one does not free the batch', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })
  await person($, 'build')
  await $.turn.start({ text: 'build', turnId: 'g1' })
  await $.turn.start({ text: 'a', turnId: 'a1-t', agentId: 'a1' })
  await $.turn.start({ text: 'b', turnId: 'a2-t', agentId: 'a2' })
  await fail($, 1)
  await done($, 'g1')
  expect(prompts.length).toBe(0)
  await done($, 'a2-t', 'a2')
  await $.prompt.submit({ text: 'agent a2 is done', wait: false, origin: { kind: 'peer' } })
  await $.turn.start({ text: '', turnId: 'g2' })
  await done($, 'g2')
  expect(prompts.length).toBe(0)
  await done($, 'a1-t', 'a1')
  await $.prompt.submit({ text: 'agent a1 is done', wait: false, origin: { kind: 'peer' } })
  await $.turn.start({ text: '', turnId: 'g3' })
  await done($, 'g3')
  expect(prompts.length).toBe(1)
})

test('of three workflows, the end of one (by notification or by TaskStop) does not free the batch', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 }, { mode: 'ok', ids: { toolu_wf_a: 'taska', toolu_wf_b: 'taskb', toolu_wf_c: 'taskc' } })
  await person($, 'review')
  await $.turn.start({ text: 'review', turnId: 'w1' })
  await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_a' })
  await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_b' })
  await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_c' })
  await fail($, 1)
  await done($, 'w1')
  expect(prompts.length).toBe(0)
  await $.prompt.submit({ text: note('taska', 'toolu_wf_a', 'completed'), wait: false, origin: { kind: 'task-notification' } })
  await $.turn.start({ text: '', turnId: 'w2' })
  await done($, 'w2')
  expect(prompts.length).toBe(0)
  await $.turn.start({ text: '', turnId: 'w3' })
  await $.tool.call({ tool: 'TaskStop', task_id: 'taskb', tool_use_id: 'toolu_stop_b' })
  await done($, 'w3')
  expect(prompts.length).toBe(0)
  await $.prompt.submit({ text: note('taskc', 'toolu_wf_c', 'failed'), wait: false, origin: { kind: 'task-notification' } })
  await $.turn.start({ text: '', turnId: 'w4' })
  await done($, 'w4')
  expect(prompts.length).toBe(1)
})

test('a workflow report that names another run in its text does not end that run', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 }, { mode: 'ok', ids: { toolu_wf_a: 'taska', toolu_wf_b: 'taskb' } })
  await person($, 'review')
  await $.turn.start({ text: 'review', turnId: 'q1' })
  await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_a' })
  await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_b' })
  await fail($, 1)
  await done($, 'q1')
  // The result of run A is text of a model. It quotes the ids of run B, which still runs.
  const body = 'The other run <task-id>taskb</task-id> <tool-use-id>toolu_wf_b</tool-use-id> is still going.'
  await $.prompt.submit({ text: note('taska', 'toolu_wf_a', 'completed', body), wait: false, origin: { kind: 'task-notification' } })
  await $.turn.start({ text: '', turnId: 'q2' })
  await done($, 'q2')
  expect(prompts.length).toBe(0)
  await $.prompt.submit({ text: note('taskb', 'toolu_wf_b', 'completed'), wait: false, origin: { kind: 'task-notification' } })
  await $.turn.start({ text: '', turnId: 'q3' })
  await done($, 'q3')
  expect(prompts.length).toBe(1)
})

for (const ids of [
  { name: 'its task id alone', taskId: 'w6v543ggm', toolUseId: '' },
  { name: 'the id of its call alone', taskId: '', toolUseId: 'toolu_wf_n' },
] as const) {
  test(`a notification that names a workflow by ${ids.name} ends it`, async ($, on) => {
    const { prompts } = engine(on, { now: 1_000, step: 500 })
    await person($, 'review')
    await $.turn.start({ text: 'review', turnId: 'n1' })
    await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_n' })
    await fail($, 1)
    await done($, 'n1')
    expect(prompts.length).toBe(0)
    await $.prompt.submit({ text: note(ids.taskId, ids.toolUseId, 'completed'), wait: false, origin: { kind: 'task-notification' } })
    await $.turn.start({ text: '', turnId: 'n2' })
    await done($, 'n2')
    expect(prompts.length).toBe(1)
  })
}

test('TaskStop by the old name of its field ends the workflow too', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })
  await person($, 'review')
  await $.turn.start({ text: 'review', turnId: 's1' })
  await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_s' })
  await fail($, 1)
  await $.tool.call({ tool: 'TaskStop', shell_id: 'w6v543ggm', tool_use_id: 'toolu_stop_s' })
  await done($, 's1')
  expect(prompts.length).toBe(1)
})

for (const mode of ['error', 'deny', 'not-launched'] as const) {
  test(`a Workflow call that did not launch (${mode}) holds nothing`, async ($, on) => {
    const { prompts } = engine(on, { now: 1_000, step: 500 }, { mode, ids: {} })
    await person($, 'review')
    await $.turn.start({ text: 'review', turnId: 'd1' })
    await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_bad' })
    await fail($, 1)
    await done($, 'd1')
    expect(prompts.length).toBe(1)
    expect(prompts[0]).toContain('make part-1')
  })
}

test('/tracker-reset drops what held the batch, and what the band and the board said of it', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })
  await person($, 'review')
  await $.turn.start({ text: 'review', turnId: 'r1' })
  await $.turn.start({ text: 'a', turnId: 'a1-t', agentId: 'a1' })
  await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_r' })
  await $.tool.call({
    tool: 'mcp__ccd_turn__update_plan',
    items: [
      { content: 'One', status: 'in_progress' },
      { content: 'Two', status: 'pending' },
    ],
    tool_use_id: 'u1',
  })
  await fail($, 1)
  await done($, 'r1')
  expect(prompts.length).toBe(0)
  await $.command.run({ command: 'tracker-reset', args: '', origin: { kind: 'composer' }, presentation: SCREEN })
  await $.turn.start({ text: '', turnId: 'r2' })
  await fail($, 2)
  const band = await $.ui.mount({ ...BAND, surface: 'desktop' })
  expect(await band.find({ type: 'Text', text: /waits for the work/ })).toBeFalsy()
  await band.unmount()
  const board = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect(await board.find({ type: 'Text', text: /Waiting:/ })).toBeFalsy()
  expect((await board.find({ type: 'Text', text: /^Sent in one batch when the work ends\.$/ }))?.text).toBe('Sent in one batch when the work ends.')
  await board.unmount()
  await done($, 'r2')
  expect(prompts.length).toBe(1)
  expect(prompts[0]).toContain('make part-2')
})

test('an agent whose end is never heard holds for three hours and no longer', async ($, on) => {
  const clock = { now: 1_000, step: 500 }
  const { prompts } = engine(on, clock)
  await person($, 'build')
  await $.turn.start({ text: 'build', turnId: 'h1' })
  await $.turn.start({ text: 'a', turnId: 'a1-t', agentId: 'a1' })
  await fail($, 1)
  await done($, 'h1')
  expect(prompts.length).toBe(0)
  clock.now += 3 * 60 * 60 * 1000 - 5 * 60 * 1000
  await $.turn.start({ text: '', turnId: 'h2' })
  await done($, 'h2')
  expect(prompts.length).toBe(0)
  clock.now += 6 * 60 * 1000
  await $.turn.start({ text: '', turnId: 'h3' })
  await done($, 'h3')
  expect(prompts.length).toBe(1)
})

test('an agent the engine lists as running for ever holds for three hours and no longer', async ($, on) => {
  const clock = { now: 1_000, step: 500 }
  const { prompts } = engine(on, clock)
  // A teammate in a pane of its own that died: the list keeps its last word.
  on('agent.list', () => ({ value: [agent('gone', 'running')] }))
  await person($, 'build')
  await $.turn.start({ text: 'build', turnId: 'l1' })
  await fail($, 1)
  await done($, 'l1')
  expect(prompts.length).toBe(0)
  clock.now += 3 * 60 * 60 * 1000 - 5 * 60 * 1000
  await $.turn.start({ text: '', turnId: 'l2' })
  await done($, 'l2')
  expect(prompts.length).toBe(0)
  clock.now += 6 * 60 * 1000
  await $.turn.start({ text: '', turnId: 'l3' })
  await done($, 'l3')
  expect(prompts.length).toBe(1)
})

test('an agent whose end was not heard holds nothing once the engine lists it as ended', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })
  let listed: AgentInfo[] = [agent('lost', 'running')]
  on('agent.list', () => ({ value: listed }))
  await person($, 'build')
  await $.turn.start({ text: 'build', turnId: 'e1' })
  await $.turn.start({ text: 'a', turnId: 'lost-t', agentId: 'lost' })
  await fail($, 1)
  await done($, 'e1')
  expect(prompts.length).toBe(0)
  listed = [agent('lost', 'killed')]
  await $.turn.start({ text: '', turnId: 'e2' })
  await done($, 'e2')
  expect(prompts.length).toBe(1)
})

test('an agent known from the list alone holds nothing once the list no longer has it', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })
  let listed: AgentInfo[] = [agent('b1', 'waiting')]
  on('agent.list', () => ({ value: listed }))
  await person($, 'build')
  await $.turn.start({ text: 'build', turnId: 'v1' })
  await fail($, 1)
  await done($, 'v1')
  expect(prompts.length).toBe(0)
  listed = []
  await $.turn.start({ text: '', turnId: 'v2' })
  await done($, 'v2')
  expect(prompts.length).toBe(1)
})

for (const status of ['failed', 'killed', 'stopped'] as const) {
  test(`a notification with status ${status} ends the workflow it names`, async ($, on) => {
    const { prompts } = engine(on, { now: 1_000, step: 500 })
    await person($, 'review')
    await $.turn.start({ text: 'review', turnId: 'n1' })
    await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_n' })
    await fail($, 1)
    await done($, 'n1')
    expect(prompts.length).toBe(0)
    await $.prompt.submit({ text: note('w6v543ggm', 'toolu_wf_n', status), wait: false, origin: { kind: 'task-notification' } })
    await $.turn.start({ text: '', turnId: 'n2' })
    await done($, 'n2')
    expect(prompts.length).toBe(1)
  })
}

for (const status of ['pending', 'in_progress'] as const) {
  test(`a notification with status ${status} ends nothing`, async ($, on) => {
    const { prompts } = engine(on, { now: 1_000, step: 500 })
    await person($, 'review')
    await $.turn.start({ text: 'review', turnId: 'n1' })
    await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_n' })
    await fail($, 1)
    await done($, 'n1')
    await $.prompt.submit({ text: note('w6v543ggm', 'toolu_wf_n', status), wait: false, origin: { kind: 'task-notification' } })
    await $.turn.start({ text: '', turnId: 'n2' })
    await done($, 'n2')
    expect(prompts.length).toBe(0)
  })
}

test('a refused turn sends nothing', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })
  await person($, 'build')
  await $.turn.start({ text: 'build', turnId: 'f1' })
  await fail($, 1)
  await $.turn.complete({ answer: '', durationMs: 10, isAborted: false, reason: 'refusal', refusal: { category: null, explanation: null }, turnId: 'f1', usage: USAGE })
  expect(prompts.length).toBe(0)
})

for (const status of ['pending', 'waiting'] as const) {
  test(`an agent the engine lists as ${status} holds the batch`, async ($, on) => {
    const { prompts } = engine(on, { now: 1_000, step: 500 })
    let listed: AgentInfo[] = [agent('b1', status)]
    on('agent.list', () => ({ value: listed }))
    await person($, 'build')
    await $.turn.start({ text: 'build', turnId: 'g1' })
    await fail($, 1)
    await done($, 'g1')
    expect(prompts.length).toBe(0)
    listed = [agent('b1', 'completed')]
    await $.turn.start({ text: '', turnId: 'g2' })
    await done($, 'g2')
    expect(prompts.length).toBe(1)
  })
}

test('a workflow of an earlier request that still runs holds the batch of the next request', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })
  await person($, 'review')
  await $.turn.start({ text: 'review', turnId: 'v1' })
  await $.turn.start({ text: 'a', turnId: 'a1-t', agentId: 'a1' })
  await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_v' })
  await done($, 'v1')
  await person($, 'and meanwhile build')
  await $.turn.start({ text: 'and meanwhile build', turnId: 'v2' })
  await fail($, 1)
  await done($, 'v2')
  expect(prompts.length).toBe(0)
})

test('with auto-fix off nothing is sent, and switching it on later does not send an old batch at the next idle', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })
  await $.command.run({ command: 'autofix', args: 'off', origin: { kind: 'composer' }, presentation: SCREEN })
  await person($, 'build')
  await $.session.state({ status: 'busy' })
  await $.turn.start({ text: 'build', turnId: 'o1' })
  await $.tool.call({ tool: 'Bash', command: 'bun test', description: 'Run tests', tool_use_id: 'toolu_check_1' })
  await done($, 'o1')
  await $.session.state({ status: 'idle' })
  expect(prompts.length).toBe(0)
  await $.command.run({ command: 'autofix', args: 'all', origin: { kind: 'composer' }, presentation: SCREEN })
  await $.session.state({ status: 'busy' })
  await $.session.state({ status: 'idle' })
  expect(prompts.length).toBe(0)
})

test('/autofix does not free a second batch for the same request', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })
  await person($, 'build')
  await $.turn.start({ text: 'build', turnId: 'z1' })
  await fail($, 1)
  await done($, 'z1')
  expect(prompts.length).toBe(1)
  await $.command.run({ command: 'autofix', args: 'all', origin: { kind: 'composer' }, presentation: SCREEN })
  await $.turn.start({ text: '', turnId: 'z2' })
  await fail($, 2)
  await done($, 'z2')
  expect(prompts.length).toBe(1)
})

test('after a stopped turn dropped the batch, the band no longer says it waits for the work', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })
  await person($, 'review')
  await $.session.state({ status: 'busy' })
  await $.turn.start({ text: 'review', turnId: 'x1' })
  await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_2' })
  await fail($, 1)
  await done($, 'x1')
  await $.session.state({ status: 'idle' })
  const before = await $.ui.mount({ ...BAND, surface: 'desktop' })
  expect((await before.find({ type: 'Text', text: /waits for the work/ }))?.text).toContain('waits')
  await before.unmount()
  await $.session.state({ status: 'busy' })
  await $.turn.start({ text: '', turnId: 'x2' })
  await $.turn.complete({ answer: '', durationMs: 10, isAborted: true, reason: 'aborted', turnId: 'x2' })
  await $.session.state({ status: 'idle' })
  expect(prompts.length).toBe(0)
  const band = await $.ui.mount({ ...BAND, surface: 'desktop' })
  expect(await band.find({ type: 'Text', text: /waits for the work/ })).toBeFalsy()
  await band.unmount()
})

test('an idle heard while a stopped turn is still being closed does not send the batch an earlier turn left waiting', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })
  await person($, 'review')
  await $.session.state({ status: 'busy' })
  await $.turn.start({ text: 'review', turnId: 't1' })
  await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_t' })
  await fail($, 1)
  await done($, 't1')
  await $.session.state({ status: 'idle' })
  // The workflow ends and its turn starts; the person stops it. The idle arrives before the end of that turn was heard.
  await $.prompt.submit({ text: note('w6v543ggm', 'toolu_wf_t', 'completed'), wait: false, origin: { kind: 'task-notification' } })
  await $.session.state({ status: 'busy' })
  await $.turn.start({ text: '', turnId: 't2' })
  await $.session.state({ status: 'idle' })
  expect(prompts.length).toBe(0)
  await $.turn.complete({ answer: '', durationMs: 10, isAborted: true, reason: 'aborted', turnId: 't2' })
  expect(prompts.length).toBe(0)
})

test('a line that an older request left open in a list kept line by line does not hold the batch of a later request', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })

  // Request 1 writes two lines and ends with the second one open.
  await person($, 'redesign the page')
  await $.turn.start({ text: 'redesign the page', turnId: 'c1' })
  await $.tool.call({ tool: 'TaskCreate', subject: 'Read the page', description: 'x', tool_use_id: 'tc1' })
  await $.tool.call({ tool: 'TaskCreate', subject: 'Reorder it', description: 'x', tool_use_id: 'tc2' })
  await $.tool.call({ tool: 'TaskUpdate', taskId: '1', status: 'completed', tool_use_id: 'tu1' })
  await fail($, 1)
  await done($, 'c1')
  // Line 2 was written for this request and is not done: held.
  expect(prompts.length).toBe(0)

  // Request 2 adds a line of its own and finishes it. The old open line is not its work.
  await person($, 'fix the footer')
  await $.turn.start({ text: 'fix the footer', turnId: 'c2' })
  await $.tool.call({ tool: 'TaskCreate', subject: 'Fix the footer', description: 'x', tool_use_id: 'tc3' })
  await fail($, 2)
  await $.tool.call({ tool: 'TaskUpdate', taskId: '3', status: 'completed', tool_use_id: 'tu3' })
  await done($, 'c2')
  expect(prompts.length).toBe(1)
  expect(prompts[0]).toContain('make part-1')
  expect(prompts[0]).toContain('make part-2')
})

test('a line of this request that is not done holds the batch until it is', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })
  await person($, 'fix the footer')
  await $.turn.start({ text: 'fix the footer', turnId: 'j1' })
  await $.tool.call({ tool: 'TaskCreate', subject: 'Fix the footer', description: 'x', tool_use_id: 'tc1' })
  await $.tool.call({ tool: 'TaskUpdate', taskId: '1', status: 'in_progress', tool_use_id: 'tu1' })
  await fail($, 1)
  await done($, 'j1')
  expect(prompts.length).toBe(0)
  await $.turn.start({ text: '', turnId: 'j2' })
  await $.tool.call({ tool: 'TaskUpdate', taskId: '1', status: 'completed', tool_use_id: 'tu2' })
  await done($, 'j2')
  expect(prompts.length).toBe(1)
})

test('that open errors wait for the next request is said once for a request, not at every turn that follows', async ($, on) => {
  const { prompts, toasts } = engine(on, { now: 1_000, step: 500 })
  await person($, 'build')
  await $.turn.start({ text: 'build', turnId: 'm1' })
  await fail($, 1)
  await done($, 'm1')
  expect(prompts.length).toBe(1)
  for (let i = 2; i <= 6; i++) {
    await $.prompt.submit({ text: 'tick', wait: false, origin: { kind: 'scheduled-trigger' } })
    await $.turn.start({ text: 'tick', turnId: `m${i}` })
    await fail($, i)
    await done($, `m${i}`)
  }
  expect(prompts.length).toBe(1)
  expect(toasts.filter(t => t.includes('kept for the end of your next request')).length).toBe(1)
  // The next request says it again when it has to.
  await person($, 'again')
  await $.turn.start({ text: 'again', turnId: 'm7' })
  await done($, 'm7')
  expect(prompts.length).toBe(2)
  await $.turn.start({ text: prompts[1] ?? '', turnId: 'm8' })
  await fail($, 8)
  await done($, 'm8')
  expect(toasts.filter(t => t.includes('kept for the end of your next request')).length).toBe(2)
})

test('a line with no id holds nothing, and does not make the old lines of the list count', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })
  // Request 1 leaves line 2 open.
  await person($, 'redesign the page')
  await $.turn.start({ text: 'redesign the page', turnId: 'k1' })
  await $.tool.call({ tool: 'TaskCreate', subject: 'Read the page', description: 'x', tool_use_id: 'tc1' })
  await $.tool.call({ tool: 'TaskCreate', subject: 'Reorder it', description: 'x', tool_use_id: 'tc2' })
  await $.tool.call({ tool: 'TaskUpdate', taskId: '1', status: 'completed', tool_use_id: 'tu1' })
  await done($, 'k1')
  // Request 2 adds a line that has no id: neither it nor the old open line becomes work that holds.
  await person($, 'fix the footer')
  await $.turn.start({ text: 'fix the footer', turnId: 'k2' })
  await $.tool.call({ tool: 'TaskCreate', subject: 'Fix the footer', description: 'x', tool_use_id: 'tc_no_id' })
  await fail($, 1)
  await done($, 'k2')
  expect(prompts.length).toBe(1)
})
