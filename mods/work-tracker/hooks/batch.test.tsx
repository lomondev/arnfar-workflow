import type { AgentInfo } from 'claude-code'
import { expect, test } from 'claude-code/testing'
import type { TestBody } from 'claude-code/testing'

// The tracker used to send its open errors at the end of every main turn, up to three times in a row, and a
// task notification set that count back to zero. With a workflow or a background agent behind the turn that
// meant a fix turn in the middle of the work, again and again (18 tracker prompts against 25 of the person in
// one recorded session). Now: the errors of a request are collected while the work runs and go out as one
// batch when it has ended. One batch for one request of a person.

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

const SESSION_USAGE = { startedAt: 0, context: { window: 200_000, percent: 10 }, rateLimits: [], cost: { usd: 0 } }
const RUN = { exitCode: 1, stdout: '', stderr: '', isStdoutTruncated: false, isStderrTruncated: false }
const USAGE = { input_tokens: 1, output_tokens: 1, cache_read_input_tokens: 0, cache_creation_input_tokens: 0, model: 'm' }
// The words of the engine, as a session record of 2.1.355 holds them.
const LAUNCHED = 'Workflow launched in background. Task ID: w6v543ggm\nSummary: Review the change\nTranscript dir: /x/subagents/workflows/wf_1'
const note = (toolUseId: string, status: string): string =>
  `<task-notification>\n<task-id>w6v543ggm</task-id>\n<tool-use-id>${toolUseId}</tool-use-id>\n<output-file>/x/tasks/w6v543ggm.output</output-file>\n<status>${status}</status>\n<summary>Dynamic workflow "Review the change" ${status}</summary>\n</task-notification>`

type Kit = Parameters<TestBody>[0]
type On = Parameters<TestBody>[1]

/** The engine beneath the tracker: a clock, a desktop surface, and calls that fail unless they are a launch or a plan call. */
function engine(on: On, clock: { now: number; step: number }): { prompts: string[]; toasts: string[] } {
  const prompts: string[] = []
  const toasts: string[] = []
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
    if (tool === 'Workflow') return { result: {}, text: LAUNCHED }
    if (tool === 'TaskStop' || tool.endsWith('update_plan')) return { result: {} }
    return { result: {}, isError: true, text: 'make: *** [build] Error 2' }
  })
  return { prompts, toasts }
}

const fail = ($: Kit, n: number, agentId?: string) =>
  $.tool.call({ tool: 'Bash', command: `make part-${n}`, description: `Build part ${n}`, tool_use_id: `toolu_part_${n}`, ...(agentId !== undefined ? { agentId } : {}) })
const done = ($: Kit, turnId: string, agentId?: string) =>
  $.turn.complete({ answer: 'Done.', durationMs: 10, isAborted: false, reason: 'answer', turnId, usage: USAGE, ...(agentId !== undefined ? { agentId } : {}) })
const person = ($: Kit, text: string) => $.prompt.submit({ text, wait: false, origin: { kind: 'sdk' } })

test('errors made while a workflow runs behind the turn are held, and go out as one batch when the work has ended', async ($, on) => {
  const { prompts, toasts } = engine(on, { now: 1_000, step: 500 })

  await person($, 'review the change')
  await $.session.state({ status: 'busy' })
  await $.turn.start({ text: 'review the change', turnId: 'm1' })
  await $.tool.call({ tool: 'Workflow', script: 'export const meta = {}', tool_use_id: 'toolu_wf_1' })
  await fail($, 1)
  await done($, 'm1')
  // The main turn is over and the engine says idle, but the workflow it started still runs.
  await $.session.state({ status: 'idle' })
  expect(prompts.length).toBe(0)

  const band = await $.ui.mount({ ...BAND, surface: 'desktop' })
  expect((await band.find({ type: 'Text', text: /waits for the work/ }))?.text).toContain('auto: waits for the work')
  await band.unmount()
  const board = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect((await board.find({ type: 'Text', text: /Waiting:/ }))?.text).toContain('a workflow is still running')
  await board.unmount()

  // An agent of the workflow fails a command of its own: collected, not sent.
  await $.session.state({ status: 'busy' })
  await $.turn.start({ text: 'check the tools', turnId: 'a1-t', agentId: 'a1' })
  await fail($, 2, 'a1')
  await done($, 'a1-t', 'a1')
  expect(prompts.length).toBe(0)

  // The workflow reports its end. That starts a turn of the main loop: still nothing while it runs.
  await $.prompt.submit({ text: note('toolu_wf_1', 'completed'), wait: false, origin: { kind: 'task-notification' } })
  await $.turn.start({ text: '', turnId: 'm2' })
  await done($, 'm2')
  expect(prompts.length).toBe(0)

  // Idle with nothing behind it: the work has ended. One prompt, with both errors.
  await $.session.state({ status: 'idle' })
  expect(prompts.length).toBe(1)
  expect(prompts[0]).toContain('Resolve these 2 errors from the work tracker.')
  expect(prompts[0]).toContain('collected while the work ran and are sent once')
  expect(prompts[0]).toContain('make part-1')
  expect(prompts[0]).toContain('make part-2')
  expect(prompts[0]).toContain('(sub-agent)')
  expect(toasts.filter(t => t.includes('in one batch')).length).toBe(1)

  // The fix turn fails something new. It is not sent: the batch of this request is used.
  await $.session.state({ status: 'busy' })
  await $.turn.start({ text: prompts[0] ?? '', turnId: 'm3' })
  await fail($, 3)
  await done($, 'm3')
  await $.session.state({ status: 'idle' })
  expect(prompts.length).toBe(1)
  expect(toasts.filter(t => t.includes('kept for the end of your next request')).length).toBe(1)
  const after = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect((await after.find({ type: 'Text', text: /batch of this request was sent/ }))?.text).toContain('waits for the end of your next request')
  await after.unmount()

  // The next request of the person: its one batch carries what was left open.
  await person($, 'now the docs')
  await $.session.state({ status: 'busy' })
  await $.turn.start({ text: 'now the docs', turnId: 'm4' })
  await done($, 'm4')
  await $.session.state({ status: 'idle' })
  expect(prompts.length).toBe(2)
  expect(prompts[1]).toContain('make part-3')
})

test('the end of the turn does not send where the engine reports its state: the idle after it does', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })

  await person($, 'build')
  await $.session.state({ status: 'busy' })
  await $.turn.start({ text: 'build', turnId: 's1' })
  await fail($, 1)
  await done($, 's1')
  // A task notification that was queued starts the next turn at once: the engine never says idle between them.
  expect(prompts.length).toBe(0)
  await $.turn.start({ text: '', turnId: 's2' })
  await fail($, 2)
  await done($, 's2')
  expect(prompts.length).toBe(0)
  // Waiting on the person (a dialog, a permission prompt) is not the end of the work either.
  await $.session.state({ status: 'waiting', waitingFor: 'permission prompt' })
  expect(prompts.length).toBe(0)
  await $.session.state({ status: 'idle' })
  expect(prompts.length).toBe(1)
  expect(prompts[0]).toContain('these 2 errors')
  // A second idle with nothing new sends nothing.
  await $.session.state({ status: 'busy' })
  await $.session.state({ status: 'idle' })
  expect(prompts.length).toBe(1)
})

test('an agent whose turn has not ended holds the batch, before the engine has said its state too', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })
  // Only `status` is read by the tracker; the list is the engine's, so its type is the engine's too.
  const agent = (id: string, status: string): AgentInfo => ({ id, status }) as unknown as AgentInfo
  let listed: AgentInfo[] = []
  on('agent.list', () => ({ value: listed }))

  await person($, 'build')
  await $.turn.start({ text: 'build', turnId: 'g1' })
  await $.turn.start({ text: 'look at the tools', turnId: 'b1-t', agentId: 'b1' })
  await fail($, 1)
  await done($, 'g1')
  expect(prompts.length).toBe(0)

  // The agent ends, and its notification starts a main turn. An agent the engine lists as running still holds.
  await done($, 'b1-t', 'b1')
  listed = [agent('b2', 'running')]
  await $.prompt.submit({ text: note('toolu_agent_1', 'completed'), wait: false, origin: { kind: 'task-notification' } })
  await $.turn.start({ text: '', turnId: 'g2' })
  await done($, 'g2')
  expect(prompts.length).toBe(0)

  // A teammate that waits for a message is idle, and one that ended is completed: neither holds.
  listed = [agent('b2', 'completed'), agent('b3', 'idle')]
  await $.prompt.submit({ text: note('toolu_agent_2', 'completed'), wait: false, origin: { kind: 'task-notification' } })
  await $.turn.start({ text: '', turnId: 'g3' })
  await done($, 'g3')
  expect(prompts.length).toBe(1)
})

test('a task list written for the request holds the batch until its lines are done', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })

  await person($, 'redesign the page')
  await $.turn.start({ text: 'redesign the page', turnId: 'p1' })
  await $.tool.call({
    tool: 'mcp__ccd_turn__update_plan',
    items: [
      { content: 'Read the page', status: 'in_progress' },
      { content: 'Reorder it', status: 'pending' },
    ],
    tool_use_id: 'u1',
  })
  await fail($, 1)
  // The turn ends on a question to the person: line 1 is ticked off, line 2 is not started.
  await done($, 'p1')
  expect(prompts.length).toBe(0)
  const board = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect((await board.find({ type: 'Text', text: /Waiting:/ }))?.text).toContain('the task list is not done')
  await board.unmount()

  // The person answers, the work goes on and the list is done: the batch of this request has the old error.
  await person($, 'yes, go on')
  await $.turn.start({ text: 'yes, go on', turnId: 'p2' })
  await $.tool.call({ tool: 'mcp__ccd_turn__update_plan', advance: true, tool_use_id: 'u2' })
  await done($, 'p2')
  expect(prompts.length).toBe(1)
  expect(prompts[0]).toContain('make part-1')
})

test('a task list of an older request that nobody wrote again does not hold the batch', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })

  await person($, 'redesign the page')
  await $.turn.start({ text: 'redesign the page', turnId: 'o1' })
  await $.tool.call({
    tool: 'mcp__ccd_turn__update_plan',
    items: [
      { content: 'Read the page', status: 'in_progress' },
      { content: 'Reorder it', status: 'pending' },
    ],
    tool_use_id: 'u1',
  })
  await done($, 'o1')

  // Another request, and Claude does not touch the old list: its open line is no work of this request.
  await person($, 'what does this flag do?')
  await $.turn.start({ text: 'what does this flag do?', turnId: 'o2' })
  await fail($, 1)
  await done($, 'o2')
  expect(prompts.length).toBe(1)
})

for (const kind of ['task-notification', 'scheduled-trigger', 'peer', 'peer-send-message', 'projects-relay', 'observer', 'observer-activity', 'unclassified'] as const) {
  test(`a prompt that is no request of a person (${kind}) does not free a second batch`, async ($, on) => {
    const { prompts } = engine(on, { now: 1_000, step: 500 })

    await person($, 'build')
    await $.turn.start({ text: 'build', turnId: 'k1' })
    await fail($, 1)
    await done($, 'k1')
    expect(prompts.length).toBe(1)

    for (let i = 2; i <= 5; i++) {
      await $.prompt.submit({ text: 'machine', wait: false, origin: { kind } })
      await $.turn.start({ text: 'machine', turnId: `k${i}` })
      await fail($, i)
      await done($, `k${i}`)
    }
    expect(prompts.length).toBe(1)
  })
}

for (const kind of ['composer', 'bridge', 'sdk', 'auto-continuation', 'slack-ping', 'coordinator', 'channel'] as const) {
  test(`a request of a person (${kind}) starts a new round with one batch of its own`, async ($, on) => {
    const { prompts } = engine(on, { now: 1_000, step: 500 })
    const origin = kind === 'channel' ? ({ kind, server: 'slack' } as const) : ({ kind } as const)

    await $.prompt.submit({ text: 'build', wait: false, origin })
    await $.turn.start({ text: 'build', turnId: 'r1' })
    await fail($, 1)
    await done($, 'r1')
    // The fix turn leaves it failing and adds another.
    await $.turn.start({ text: prompts[0] ?? '', turnId: 'r2' })
    await fail($, 2)
    await done($, 'r2')
    expect(prompts.length).toBe(1)

    await $.prompt.submit({ text: 'again', wait: false, origin })
    await $.turn.start({ text: 'again', turnId: 'r3' })
    await done($, 'r3')
    expect(prompts.length).toBe(2)
    // The first error was sent once already and still fails: it waits for the person and is not in the batch.
    expect(prompts[1]).toContain('make part-2')
    expect(prompts[1]).not.toContain('make part-1')
  })
}

test('one batch names up to 20 errors and counts the rest', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })

  await person($, 'build everything')
  await $.turn.start({ text: 'build everything', turnId: 'n1' })
  for (let i = 1; i <= 23; i++) await fail($, i)
  await done($, 'n1')

  expect(prompts.length).toBe(1)
  expect(prompts[0]).toContain('Resolve these 20 errors from the work tracker.')
  expect((prompts[0] ?? '').split('\n').pop()).toBe('3 more open errors are on the work board and not in this prompt.')
  expect((prompts[0] ?? '').match(/\n {3}id: toolu_part_/g)?.length).toBe(20)
  // The newest are named; the three oldest are the ones left for the board.
  expect(prompts[0]).toContain('make part-23')
  expect(prompts[0]).not.toContain('make part-3\n')
})

test('a stopped turn drops a batch that was waiting', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })

  await person($, 'review')
  await $.session.state({ status: 'busy' })
  await $.turn.start({ text: 'review', turnId: 'x1' })
  await $.tool.call({ tool: 'Workflow', script: 'export const meta = {}', tool_use_id: 'toolu_wf_2' })
  await fail($, 1)
  await done($, 'x1')
  await $.session.state({ status: 'idle' })
  expect(prompts.length).toBe(0)

  // The workflow ends, and the person stops the turn that reports it.
  await $.prompt.submit({ text: note('toolu_wf_2', 'completed'), wait: false, origin: { kind: 'task-notification' } })
  await $.session.state({ status: 'busy' })
  await $.turn.start({ text: '', turnId: 'x2' })
  await $.turn.complete({ answer: '', durationMs: 10, isAborted: true, reason: 'aborted', turnId: 'x2' })
  await $.session.state({ status: 'idle' })
  expect(prompts.length).toBe(0)
})

test('a workflow that was stopped, or whose end is never heard, does not hold the batch for ever', async ($, on) => {
  const clock = { now: 1_000, step: 500 }
  const { prompts } = engine(on, clock)

  // Stopped by its task id: TaskStop names it.
  await person($, 'review')
  await $.turn.start({ text: 'review', turnId: 'w1' })
  await $.tool.call({ tool: 'Workflow', script: 'export const meta = {}', tool_use_id: 'toolu_wf_3' })
  await fail($, 1)
  await done($, 'w1')
  expect(prompts.length).toBe(0)
  await person($, 'stop it')
  await $.turn.start({ text: 'stop it', turnId: 'w2' })
  await $.tool.call({ tool: 'TaskStop', task_id: 'w6v543ggm', tool_use_id: 'toolu_stop_1' })
  await done($, 'w2')
  expect(prompts.length).toBe(1)

  // A notification that says the task still runs ends nothing; three hours without an end do.
  await person($, 'review again')
  await $.turn.start({ text: 'review again', turnId: 'w3' })
  await $.tool.call({ tool: 'Workflow', script: 'export const meta = {}', tool_use_id: 'toolu_wf_4' })
  await fail($, 2)
  await done($, 'w3')
  await $.prompt.submit({ text: note('toolu_wf_4', 'running'), wait: false, origin: { kind: 'task-notification' } })
  await $.turn.start({ text: '', turnId: 'w4' })
  await done($, 'w4')
  expect(prompts.length).toBe(1)
  // Five minutes short of three hours it still holds; past them it does not.
  clock.now += 3 * 60 * 60 * 1000 - 5 * 60 * 1000
  await $.turn.start({ text: '', turnId: 'w5' })
  await done($, 'w5')
  expect(prompts.length).toBe(1)
  clock.now += 6 * 60 * 1000
  await $.turn.start({ text: '', turnId: 'w6' })
  await done($, 'w6')
  expect(prompts.length).toBe(2)
  expect(prompts[1]).toContain('make part-2')
})

test('after a reload a state heard before it does not keep the batch waiting', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })
  on('command.register', (_, e) => ({ value: { command: e.name } }))
  on('tool.register', (_, e) => ({ value: { tool: e.name } }))
  on('ui.open', () => ({ value: { isPlaced: true } }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))

  await person($, 'build')
  await $.session.state({ status: 'busy' })
  await $.turn.start({ text: 'build', turnId: 'q1' })
  await fail($, 1)
  // The mod is loaded again in the middle of the turn: a load starts idle, and no state is raised for it.
  await $.session.start({ cwd: '/repo', surface: null, isInteractive: false })
  await done($, 'q1')
  expect(prompts.length).toBe(1)
})

test('a press on Fix sends at once, whatever still runs, and does not use up the batch', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000, step: 500 })

  await person($, 'review')
  await $.turn.start({ text: 'review', turnId: 'f1' })
  await $.tool.call({ tool: 'Workflow', script: 'export const meta = {}', tool_use_id: 'toolu_wf_5' })
  await fail($, 1)
  await done($, 'f1')
  expect(prompts.length).toBe(0)

  const band = await $.ui.mount({ ...BAND, surface: 'desktop' })
  await band.press({ key: 'fix-all' })
  await band.unmount()
  expect(prompts.length).toBe(1)
  // A press is the person's own act: it is not announced as the batch of the tracker.
  expect(prompts[0]).not.toContain('collected while the work ran')

  // The workflow ends. The error was sent once by the press, so the batch has nothing left to send;
  // a new one made after it is still sent, because the press did not use the batch up.
  await $.prompt.submit({ text: note('toolu_wf_5', 'completed'), wait: false, origin: { kind: 'task-notification' } })
  await $.turn.start({ text: '', turnId: 'f2' })
  await fail($, 2)
  await done($, 'f2')
  expect(prompts.length).toBe(2)
  expect(prompts[1]).toContain('make part-2')
  expect(prompts[1]).not.toContain('make part-1')
})
