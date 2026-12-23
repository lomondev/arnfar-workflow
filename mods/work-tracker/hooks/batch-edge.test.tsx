import type { AgentInfo } from 'claude-code'
import { expect, test } from 'claude-code/testing'
import type { TestBody } from 'claude-code/testing'

// What a second review found after the first round of fixes: the shapes the engine's types give for a
// Workflow answer, text of a model inside a task notification, a line of the task list that an agent ticks
// off, the bound of every hold, and the tracker's own commands. Each case fails on the change it names.

const SCREEN = { isFullscreen: false, columns: 80 } as const
const SESSION_USAGE = { startedAt: 0, context: { window: 200_000, percent: 10 }, rateLimits: [], cost: { usd: 0 } }
const RUN = { exitCode: 1, stdout: '', stderr: '', isStdoutTruncated: false, isStderrTruncated: false }
const USAGE = { input_tokens: 1, output_tokens: 1, cache_read_input_tokens: 0, cache_creation_input_tokens: 0, model: 'm' }
const HOUR = 60 * 60 * 1000

type Kit = Parameters<TestBody>[0]
type On = Parameters<TestBody>[1]
type Answer = { result: Record<string, unknown>; text: string }

const LAUNCH: Answer = { result: { status: 'async_launched', taskId: 'taska' }, text: 'Workflow launched in background. Task ID: taska' }
const LAUNCH_B: Answer = { result: { status: 'async_launched', taskId: 'taskb' }, text: 'Workflow launched in background. Task ID: taskb' }

function engine(on: On, clock: { now: number }, workflow: Answer | (() => Answer) = LAUNCH, isUpdateApplied = true): { prompts: string[]; toasts: string[] } {
  const prompts: string[] = []
  const toasts: string[] = []
  let created = 0
  on('session.surfaces', () => ({ value: ['desktop'] }))
  on('store.get', () => ({ value: undefined }))
  on('store.set', () => ({ value: undefined }))
  on('clock.now', () => ({ value: (clock.now += 500) }))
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
    if (tool === 'Workflow') return typeof workflow === 'function' ? workflow() : workflow
    // A look that finds nothing: exit 1 of a command that only reads. The tracker keeps it as a closed row.
    if (e.tool === 'Bash' && e.command.startsWith('grep ')) return { result: {}, isError: true, text: 'Exit code 1' }
    if (tool === 'TaskCreate') return { result: { task: { id: String(++created), subject: 's' } } }
    if (tool === 'TaskUpdate') {
      return isUpdateApplied
        ? { result: { success: true, taskId: '1', updatedFields: ['status'] } }
        : { result: { success: false, taskId: '1', updatedFields: [], error: 'Task 1 cannot be completed: a hook blocked it' } }
    }
    return { result: {}, isError: true, text: 'make: *** [build] Error 2' }
  })
  return { prompts, toasts }
}

const fail = ($: Kit, n: number) => $.tool.call({ tool: 'Bash', command: `make part-${n}`, description: `Build part ${n}`, tool_use_id: `toolu_part_${n}` })
const done = ($: Kit, turnId: string, agentId?: string) =>
  $.turn.complete({ answer: 'Done.', durationMs: 10, isAborted: false, reason: 'answer', turnId, usage: USAGE, ...(agentId !== undefined ? { agentId } : {}) })
const person = ($: Kit, text: string) => $.prompt.submit({ text, wait: false, origin: { kind: 'sdk' } })
const agent = (id: string, status: string): AgentInfo => ({ id, status }) as unknown as AgentInfo

// The task list.

test('a line of an older request that this request takes up again with TaskUpdate holds the batch', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000 })
  await person($, 'redesign the page')
  await $.turn.start({ text: 'redesign the page', turnId: 'u1' })
  await $.tool.call({ tool: 'TaskCreate', subject: 'Reorder it', description: 'x', tool_use_id: 'tc1' })
  await done($, 'u1')
  await person($, 'go on with it')
  await $.turn.start({ text: 'go on with it', turnId: 'u2' })
  await $.tool.call({ tool: 'TaskUpdate', taskId: '1', status: 'in_progress', tool_use_id: 'tu1' })
  await fail($, 1)
  await done($, 'u2')
  expect(prompts.length).toBe(0)
  await $.turn.start({ text: '', turnId: 'u3' })
  await $.tool.call({ tool: 'TaskUpdate', taskId: '1', status: 'completed', tool_use_id: 'tu2' })
  await done($, 'u3')
  expect(prompts.length).toBe(1)
})

test('a line of this request that an agent marks completed no longer holds the batch', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000 })
  await person($, 'fix the footer')
  await $.turn.start({ text: 'fix the footer', turnId: 'j1' })
  await $.tool.call({ tool: 'TaskCreate', subject: 'Fix the footer', description: 'x', tool_use_id: 'tc1' })
  await $.turn.start({ text: 'do it', turnId: 'a1-t', agentId: 'a1' })
  await $.tool.call({ tool: 'TaskUpdate', taskId: '1', status: 'in_progress', tool_use_id: 'tu1', agentId: 'a1' })
  await $.tool.call({ tool: 'TaskUpdate', taskId: '1', status: 'completed', tool_use_id: 'tu2', agentId: 'a1' })
  await done($, 'a1-t', 'a1')
  await fail($, 1)
  await done($, 'j1')
  expect(prompts.length).toBe(1)
})

test('a line an agent adds or takes up is not the plan of this request', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000 })
  // Request 1 leaves line 1 open.
  await person($, 'redesign the page')
  await $.turn.start({ text: 'redesign the page', turnId: 'p1' })
  await $.tool.call({ tool: 'TaskCreate', subject: 'Reorder it', description: 'x', tool_use_id: 'tc1' })
  await done($, 'p1')
  // In request 2 an agent takes up that old line and leaves it open, and adds one of its own.
  await person($, 'fix the footer')
  await $.turn.start({ text: 'fix the footer', turnId: 'p2' })
  await $.turn.start({ text: 'do it', turnId: 'a1-t', agentId: 'a1' })
  await $.tool.call({ tool: 'TaskUpdate', taskId: '1', status: 'in_progress', tool_use_id: 'tu1', agentId: 'a1' })
  await $.tool.call({ tool: 'TaskCreate', subject: 'A note of the agent', description: 'x', tool_use_id: 'tc2', agentId: 'a1' })
  await done($, 'a1-t', 'a1')
  await fail($, 1)
  await done($, 'p2')
  expect(prompts.length).toBe(1)
})

test('a line that nobody the tracker hears ticks off holds for three hours after the last write of the list, and no longer', async ($, on) => {
  const clock = { now: 1_000 }
  const { prompts } = engine(on, clock)
  // A teammate in a pane of its own does the line: this session hears none of its calls.
  await person($, 'build with the team')
  await $.turn.start({ text: 'build with the team', turnId: 'h1' })
  await $.tool.call({ tool: 'TaskCreate', subject: 'Build the API', description: 'x', tool_use_id: 'tc1' })
  await fail($, 1)
  await done($, 'h1')
  expect(prompts.length).toBe(0)
  clock.now += 3 * HOUR - 5 * 60 * 1000
  await $.turn.start({ text: '', turnId: 'h2' })
  await done($, 'h2')
  expect(prompts.length).toBe(0)
  clock.now += 6 * 60 * 1000
  await $.turn.start({ text: '', turnId: 'h3' })
  await done($, 'h3')
  expect(prompts.length).toBe(1)
})

test('a write of the list starts its three hours again', async ($, on) => {
  const clock = { now: 1_000 }
  const { prompts } = engine(on, clock)
  await person($, 'a long piece of work')
  await $.turn.start({ text: 'a long piece of work', turnId: 'w1' })
  await $.tool.call({ tool: 'TaskCreate', subject: 'Step one', description: 'x', tool_use_id: 'tc1' })
  await $.tool.call({ tool: 'TaskCreate', subject: 'Step two', description: 'x', tool_use_id: 'tc2' })
  await fail($, 1)
  await done($, 'w1')
  clock.now += 2 * HOUR
  await $.turn.start({ text: '', turnId: 'w2' })
  await $.tool.call({ tool: 'TaskUpdate', taskId: '1', status: 'completed', tool_use_id: 'tu1' })
  await done($, 'w2')
  // Four hours after the first write, two after the last: step two still holds.
  clock.now += 2 * HOUR
  await $.turn.start({ text: '', turnId: 'w3' })
  await done($, 'w3')
  expect(prompts.length).toBe(0)
})

// The Workflow answer, in the shape the engine's types give.

test('a Workflow answer with error set is no launch, though it names a task id', async ($, on) => {
  const { prompts } = engine(
    on,
    { now: 1_000 },
    {
      result: { status: 'async_launched', taskId: 'wsyntax1', error: 'SyntaxError: Unexpected token' },
      text: 'Workflow script has a syntax error and was not launched: Unexpected token',
    },
  )
  await person($, 'review')
  await $.turn.start({ text: 'review', turnId: 'd1' })
  await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_bad' })
  await fail($, 1)
  await done($, 'd1')
  expect(prompts.length).toBe(1)
})

test('a Workflow answer with no task id and no error is no launch', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000 }, { result: {}, text: 'Workflow accepted.' })
  await person($, 'review')
  await $.turn.start({ text: 'review', turnId: 'd1' })
  await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_none' })
  await fail($, 1)
  await done($, 'd1')
  expect(prompts.length).toBe(1)
})

test('a launch whose task id is in the result alone holds, and its notification by task id ends it', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000 }, { result: { status: 'async_launched', taskId: 'wres1' }, text: 'Workflow launched in background.' })
  await person($, 'review')
  await $.turn.start({ text: 'review', turnId: 'd1' })
  await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_res' })
  await fail($, 1)
  await done($, 'd1')
  expect(prompts.length).toBe(0)
  await $.prompt.submit({ text: '<task-notification>\n<task-id>wres1</task-id>\n<status>completed</status>\n<summary>x</summary>\n</task-notification>', wait: false, origin: { kind: 'task-notification' } })
  await $.turn.start({ text: '', turnId: 'd2' })
  await done($, 'd2')
  expect(prompts.length).toBe(1)
})

// Text of a model inside a task notification.

async function twoFlows($: Kit, on: On, first: string): Promise<string[]> {
  let n = 0
  const e = engine(on, { now: 1_000 }, () => (++n === 1 ? LAUNCH : LAUNCH_B))
  await person($, 'review')
  await $.turn.start({ text: 'review', turnId: 'q1' })
  await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_a' })
  await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_b' })
  await fail($, 1)
  await done($, 'q1')
  await $.prompt.submit({ text: first, wait: false, origin: { kind: 'task-notification' } })
  await $.turn.start({ text: '', turnId: 'q2' })
  await done($, 'q2')
  return e.prompts
}

test('ids quoted in the result of a block that has no summary end nothing', async ($, on) => {
  const prompts = await twoFlows($, on, '<task-notification>\n<task-id>taska</task-id>\n<status>completed</status>\n<result>Run <task-id>taskb</task-id> still goes.</result>\n</task-notification>')
  expect(prompts.length).toBe(0)
})

test('ids quoted in the summary end nothing', async ($, on) => {
  const prompts = await twoFlows($, on, '<task-notification>\n<task-id>taska</task-id>\n<status>completed</status>\n<summary>Run <task-id>taskb</task-id> still goes.</summary>\n</task-notification>')
  expect(prompts.length).toBe(0)
})

test('a status quoted in the result of a block is not the status of the block', async ($, on) => {
  const prompts = await twoFlows($, on, '<task-notification>\n<task-id>taska</task-id>\n<task-id>taskb</task-id>\n<status>completed</status>\n<summary>x</summary>\n<result>It said <status>running</status> before.</result>\n</task-notification>')
  expect(prompts.length).toBe(1)
})

test('a notification quoted whole in the result of another report ends nothing', async ($, on) => {
  const quoted = 'Seen earlier:\n<task-notification>\n<task-id>taskb</task-id>\n<tool-use-id>toolu_wf_b</tool-use-id>\n<status>completed</status>\n<summary>old</summary>\n</task-notification>\nbut that was another session.'
  const prompts = await twoFlows($, on, `<task-notification>\n<task-id>taska</task-id>\n<tool-use-id>toolu_wf_a</tool-use-id>\n<status>completed</status>\n<summary>x</summary>\n<result>${quoted}</result>\n</task-notification>`)
  // Run B was launched and never reported its end: the batch still waits.
  expect(prompts.length).toBe(0)
})

test('two notifications in one prompt end the two runs they name', async ($, on) => {
  const one = (id: string): string => `<task-notification>\n<task-id>${id}</task-id>\n<status>completed</status>\n<summary>x</summary>\n</task-notification>`
  const prompts = await twoFlows($, on, `${one('taska')}\n${one('taskb')}`)
  expect(prompts.length).toBe(1)
})

// Agents the engine lists.

test('an agent woken again while the list is read (the list still says completed) keeps its hold', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000 })
  let wake = false
  on('agent.list', async () => {
    const snap = [agent('a1', 'completed')]
    if (wake) {
      wake = false
      await $.turn.start({ text: 'more', turnId: 'a1-t2', agentId: 'a1' })
    }
    return { value: snap }
  })
  await person($, 'build')
  await $.turn.start({ text: 'build', turnId: 'm1' })
  await $.turn.start({ text: 'a', turnId: 'a1-t', agentId: 'a1' })
  await done($, 'a1-t', 'a1')
  await fail($, 1)
  wake = true
  await done($, 'm1')
  expect(prompts.length).toBe(0)
})

test('more agents listed as running for ever than the tracker notes still hold three hours and no longer', async ($, on) => {
  const clock = { now: 1_000 }
  const { prompts } = engine(on, clock)
  on('agent.list', () => ({ value: Array.from({ length: 61 }, (_, i) => agent(`g${i}`, 'running')) }))
  await person($, 'build')
  await $.turn.start({ text: 'build', turnId: 'l1' })
  await fail($, 1)
  await done($, 'l1')
  expect(prompts.length).toBe(0)
  clock.now += 3 * HOUR + 60_000
  await $.turn.start({ text: '', turnId: 'l2' })
  await done($, 'l2')
  expect(prompts.length).toBe(1)
})

// The tracker's own commands.

test('a typed command of the tracker is no request: it frees no second batch', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000 })
  await person($, 'build')
  await $.turn.start({ text: 'build', turnId: 'z1' })
  await fail($, 1)
  await done($, 'z1')
  expect(prompts.length).toBe(1)
  // The engine raises the command, and (as its types say) the submission that runs it, with the origin of the person's Enter.
  await $.command.run({ command: 'autofix', args: 'all', origin: { kind: 'composer' }, presentation: SCREEN })
  await $.prompt.submit({ text: '/autofix all', command: { name: 'autofix', args: 'all' }, wait: false, origin: { kind: 'composer' } })
  await $.turn.start({ text: '', turnId: 'z2' })
  await fail($, 2)
  await done($, 'z2')
  expect(prompts.length).toBe(1)
})

test('a typed command that is not the tracker\'s is a request', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000 })
  await person($, 'build')
  await $.turn.start({ text: 'build', turnId: 'y1' })
  await fail($, 1)
  await done($, 'y1')
  expect(prompts.length).toBe(1)
  await $.prompt.submit({ text: '/review', command: { name: 'review', args: '' }, wait: false, origin: { kind: 'composer' } })
  await $.turn.start({ text: '/review', turnId: 'y2' })
  await fail($, 2)
  await done($, 'y2')
  expect(prompts.length).toBe(2)
})

// A check never closes on a word.

for (const command of [
  'bun test',
  'pnpm --filter web exec tsc --noEmit',
  '.venv/bin/python -m pytest -q',
  'docker compose exec api pytest',
  "bash <<'EOF'\ncd apps/web\nbun test\nEOF",
  "cat > a.test.ts <<'EOF'\nrun('bun test')\nEOF\nmake types",
]) {
  test(`a failed check is not closed as fixed on a word: ${command.split('\n')[0] ?? ''}`, async ($, on) => {
    const { prompts } = engine(on, { now: 1_000 })
    await person($, 'test')
    await $.turn.start({ text: 'test', turnId: 'c1' })
    await $.tool.call({ tool: 'Bash', command, description: 'Run the check', tool_use_id: 'toolu_check_1' })
    await done($, 'c1')
    expect(prompts.length).toBe(1)
    expect(prompts[0]).toContain('1. Bash (check) · Run the check')
    await $.turn.start({ text: prompts[0] ?? '', turnId: 'c2' })
    const refused = await $.tool.call({ tool: 'mcp__work-tracker__resolve_error', id: 'toolu_check_1', outcome: 'fixed', note: 'done', tool_use_id: 'x1' })
    expect(String(refused.result)).toContain('Not closed: this is a failed check')
    // A row whose line ran no check still has a way out: Claude says so, with a note.
    const closed = await $.tool.call({ tool: 'mcp__work-tracker__resolve_error', id: 'toolu_check_1', outcome: 'not_relevant', note: 'The line only names a check.', tool_use_id: 'x2' })
    expect(closed.result).toBe('Closed.')
  })
}

// What a third review found, before the release.

test('a prompt typed over the running turn does not drop the hold of the lines that turn wrote', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000 })
  await person($, 'redesign the page')
  await $.turn.start({ text: 'redesign the page', turnId: 'p1' })
  await $.tool.call({ tool: 'TaskCreate', subject: 'Step one', description: 'x', tool_use_id: 'tc1' })
  await $.tool.call({ tool: 'TaskCreate', subject: 'Step two', description: 'x', tool_use_id: 'tc2' })
  await $.prompt.submit({ text: 'use the blue one', wait: false, turnId: 'p1', origin: { kind: 'composer' } })
  await fail($, 1)
  await done($, 'p1')
  expect(prompts.length).toBe(0)
})

test('a prompt typed over the running turn still starts a round: its batch is free again', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000 })
  await person($, 'build')
  await $.turn.start({ text: 'build', turnId: 'o1' })
  await fail($, 1)
  await done($, 'o1')
  expect(prompts.length).toBe(1)
  // The fix turn runs; the person types over it.
  await $.turn.start({ text: prompts[0] ?? '', turnId: 'o2' })
  await $.prompt.submit({ text: 'and the footer too', wait: false, turnId: 'o2', origin: { kind: 'composer' } })
  await fail($, 2)
  await done($, 'o2')
  expect(prompts.length).toBe(2)
})

for (const who of ['an agent', 'the main loop'] as const) {
  test(`a TaskUpdate of ${who} that the engine did not apply leaves the line open`, async ($, on) => {
    const { prompts } = engine(on, { now: 1_000 }, LAUNCH, false)
    await person($, 'fix the footer')
    await $.turn.start({ text: 'fix the footer', turnId: 'j1' })
    await $.tool.call({ tool: 'TaskCreate', subject: 'Fix the footer', description: 'x', tool_use_id: 'tc1' })
    if (who === 'an agent') {
      await $.turn.start({ text: 'do it', turnId: 'a1-t', agentId: 'a1' })
      await $.tool.call({ tool: 'TaskUpdate', taskId: '1', status: 'completed', tool_use_id: 'tu2', agentId: 'a1' })
      await done($, 'a1-t', 'a1')
    } else {
      await $.tool.call({ tool: 'TaskUpdate', taskId: '1', status: 'completed', tool_use_id: 'tu2' })
    }
    await fail($, 1)
    await done($, 'j1')
    expect(prompts.length).toBe(0)
  })
}

const block = (id: string, result: string): string => `<task-notification>\n<task-id>${id}</task-id>\n<status>completed</status>\n<summary>x</summary>\n<result>${result}</result>\n</task-notification>`

test('a result that names the tag once does not drop the notification that follows it', async ($, on) => {
  const prompts = await twoFlows($, on, `${block('taska', 'The end of a run arrives as a <task-notification> block.')}\n${block('taskb', 'ok')}`)
  expect(prompts.length).toBe(1)
})

test('a result cut off inside a quoted notification does not drop the notification that follows it', async ($, on) => {
  const cut = 'Seen earlier:\n<task-notification>\n<task-id>other</task-id>\n<status>completed</status>\n<summary>old'
  const prompts = await twoFlows($, on, `${block('taska', cut)}\n${block('taskb', 'ok')}`)
  expect(prompts.length).toBe(1)
})

test('text before the first notification that names the tag does not drop it', async ($, on) => {
  const both = '<task-notification>\n<task-id>taska</task-id>\n<task-id>taskb</task-id>\n<status>completed</status>\n<summary>x</summary>\n</task-notification>'
  const prompts = await twoFlows($, on, `A background task ended (a <task-notification> follows).\n${both}`)
  expect(prompts.length).toBe(1)
})

test('60 agents listed as running for ever and one agent turn in between: the hold still ends after three hours', async ($, on) => {
  const clock = { now: 1_000 }
  const { prompts } = engine(on, clock)
  on('agent.list', () => ({ value: Array.from({ length: 60 }, (_, i) => agent(`g${i}`, 'running')) }))
  await person($, 'build')
  await $.turn.start({ text: 'build', turnId: 'l1' })
  await fail($, 1)
  await done($, 'l1')
  expect(prompts.length).toBe(0)
  clock.now += 2 * HOUR
  await $.turn.start({ text: 'x', turnId: 'w1-t', agentId: 'w1' })
  await done($, 'w1-t', 'w1')
  await $.turn.start({ text: '', turnId: 'l2' })
  await done($, 'l2')
  expect(prompts.length).toBe(0)
  clock.now += HOUR + 60_000
  await $.turn.start({ text: '', turnId: 'l3' })
  await done($, 'l3')
  expect(prompts.length).toBe(1)
})

test('an open error is not pushed off the list by the failed look-ups made while it waits', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000 })
  await person($, 'review the change')
  await $.session.state({ status: 'busy' })
  await $.turn.start({ text: 'review the change', turnId: 'm1' })
  await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_a' })
  await fail($, 1)
  await done($, 'm1')
  // The workflow's agent looks for something 70 times and finds nothing: 70 closed rows.
  await $.turn.start({ text: 'look', turnId: 'a1-t', agentId: 'a1' })
  for (let i = 0; i < 70; i++) await $.tool.call({ tool: 'Bash', command: `grep -n needle src/f${i}.ts`, description: `Look ${i}`, tool_use_id: `toolu_look_${i}`, agentId: 'a1' })
  await done($, 'a1-t', 'a1')
  await $.prompt.submit({ text: block('taska', 'ok'), wait: false, origin: { kind: 'task-notification' } })
  await $.turn.start({ text: '', turnId: 'm2' })
  await done($, 'm2')
  await $.session.state({ status: 'idle' })
  expect(prompts.length).toBe(1)
  expect(prompts[0]).toContain('make part-1')
})

test('a prompt typed over a running turn starts the round whole: what was said and held for the old one is dropped', async ($, on) => {
  const { prompts, toasts } = engine(on, { now: 1_000 })
  const kept = (): number => toasts.filter(t => t.includes('kept for the end of your next request')).length
  await person($, 'build')
  await $.turn.start({ text: 'build', turnId: 'q1' })
  await fail($, 1)
  await done($, 'q1')
  expect(prompts.length).toBe(1)
  // The fix turn makes a new error: it is kept, and that is said once.
  await $.turn.start({ text: prompts[0] ?? '', turnId: 'q2' })
  await fail($, 2)
  await done($, 'q2')
  expect(kept()).toBe(1)
  // A turn runs; the person types over it. That is a new request, with a batch of its own.
  await $.turn.start({ text: '', turnId: 'q3' })
  await $.prompt.submit({ text: 'and the footer too', wait: false, turnId: 'q3', origin: { kind: 'composer' } })
  await done($, 'q3')
  expect(prompts.length).toBe(2)
  // Its fix turn makes one more: kept again, and said again, because it is said once for each request.
  await $.turn.start({ text: prompts[1] ?? '', turnId: 'q4' })
  await fail($, 3)
  await done($, 'q4')
  expect(prompts.length).toBe(2)
  expect(kept()).toBe(2)
})

test('the list of errors still ends at 60 rows: of 70 open ones the newest 60 are kept', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000 })
  await person($, 'build everything')
  await $.turn.start({ text: 'build everything', turnId: 'z1' })
  for (let i = 1; i <= 70; i++) await fail($, i)
  await done($, 'z1')
  expect(prompts.length).toBe(1)
  expect((prompts[0] ?? '').split('\n').pop()).toBe('40 more open errors are on the work board and not in this prompt.')
})

// What the last check before the release found in the reading of task notifications.

const quote = (id: string): string => `<task-notification>\n<task-id>${id}</task-id>\n<status>completed</status>\n<summary>old</summary>\n</task-notification>`

test('two notifications quoted one after the other in a result end nothing', async ($, on) => {
  const prompts = await twoFlows($, on, block('taska', `My inbox held:\n${quote('other')}\n${quote('taskb')}\nboth of another session.`))
  expect(prompts.length).toBe(0)
})

test('a quoted notification that has a result of its own ends nothing, and the block around it still ends', async ($, on) => {
  const prompts = await twoFlows($, on, `${block('taska', `Seen:\n${block('other', 'fine')}\nthat was all.`)}\n${block('taskb', 'ok')}`)
  expect(prompts.length).toBe(1)
})

test('text between two notifications does not drop the second', async ($, on) => {
  const prompts = await twoFlows($, on, `${block('taska', 'ok')}\nRead the output file to retrieve the result.\n${block('taskb', 'ok')}`)
  expect(prompts.length).toBe(1)
})

for (const [what, body] of [
  ['a task that was resumed', '<summary>Workflow "x" was resumed by the user</summary>'],
  ['an event of a monitor', '<summary>Monitor event: "x"</summary>\n<event>[x]</event>'],
] as const) {
  test(`a notification with no status (${what}) ends nothing`, async ($, on) => {
    const prompts = await twoFlows($, on, `${block('taska', 'ok')}\n<task-notification>\n<task-id>taskb</task-id>\n${body}\n</task-notification>`)
    expect(prompts.length).toBe(0)
  })
}

test('text between two notifications that names a tag of a block does not drop the second', async ($, on) => {
  const prompts = await twoFlows($, on, `${block('taska', 'ok')}\nThe <result> of the first run is above.\n${block('taskb', 'ok')}`)
  expect(prompts.length).toBe(1)
})

test('text before the first notification that names the tags of a block does not drop it', async ($, on) => {
  const both = '<task-notification>\n<task-id>taska</task-id>\n<task-id>taskb</task-id>\n<status>completed</status>\n<summary>x</summary>\n</task-notification>'
  const prompts = await twoFlows($, on, `A <task-notification> has a <summary> and a <result>.\n${both}`)
  expect(prompts.length).toBe(1)
})

test('a notification quoted whole in the summary of another report ends nothing', async ($, on) => {
  const prompts = await twoFlows($, on, `<task-notification>\n<task-id>taska</task-id>\n<status>completed</status>\n<summary>Seen: ${quote('taskb')}</summary>\n</task-notification>`)
  expect(prompts.length).toBe(0)
})

// The engine's whole block: more fields in the head, and elements of its own after the result.
const real = (id: string, parts: { status?: string; summary?: string; result?: string; tail?: string } = {}): string =>
  `<task-notification>\n<task-id>${id}</task-id>\n<task-type>local_workflow</task-type>\n<output-file>/x/tasks/${id}.output</output-file>\n<status>${parts.status ?? 'completed'}</status>\n<summary>${parts.summary ?? 'Dynamic workflow "x" completed'}</summary>\n<result>${parts.result ?? 'ok'}</result>\n${parts.tail ?? '<usage><agent_count>1</agent_count></usage>'}\n</task-notification>`

for (const [what, first] of [
  ['a summary that names the tag of a result', real('taska', { summary: 'Agent "Fix the <result> tag parser" completed' })],
  ['a summary that names its own tag once more', real('taska', { summary: 'Dynamic workflow "x" failed: Unexpected token, "<summary>The"... is not valid JSON' })],
  ['what the engine writes after the result, naming a tag', real('taska', { tail: '<diagnostics>agent 2 returned no <result> element</diagnostics>' })],
] as const) {
  test(`${what} does not drop the notification that follows`, async ($, on) => {
    const prompts = await twoFlows($, on, `${first}\n${real('taskb')}`)
    expect(prompts.length).toBe(1)
  })
}

for (const [what, text] of [
  ['in a summary after the end tag of a summary', real('taska', { summary: `Dynamic workflow "strip </summary> from ${quote('taskb')}" completed` })],
  ['in what the engine writes after the result', real('taska', { tail: `<diagnostics>last text of agent 2: ${quote('taskb')}</diagnostics>` })],
  ['in a result after the end tag of a block', real('taska', { result: `A block ends with </task-notification>. Seen: ${quote('taskb')}` })],
] as const) {
  test(`a notification quoted ${what} ends nothing`, async ($, on) => {
    const prompts = await twoFlows($, on, text)
    expect(prompts.length).toBe(0)
  })
}

for (const status of ['in-progress', 'In Progress', 'queued', 'started', 'waiting']) {
  test(`a notification whose status says the task still runs (${status}) ends nothing`, async ($, on) => {
    const prompts = await twoFlows($, on, `${real('taska')}\n${real('taskb', { status })}`)
    expect(prompts.length).toBe(0)
  })
}

for (const status of ['timed out', 'completed (exit code 0)', 'exit_1', ' Completed ']) {
  test(`a notification with a status the tracker does not know ("${status}") ends the task`, async ($, on) => {
    const prompts = await twoFlows($, on, `${real('taska')}\n${real('taskb', { status })}`)
    expect(prompts.length).toBe(1)
  })
}

test('a task id with other characters is taken from the result of the launch, and its notification ends the workflow', async ($, on) => {
  const { prompts } = engine(on, { now: 1_000 }, { result: { status: 'async_launched', taskId: 'wf.1' }, text: 'Workflow launched in background. Task ID: wf.1' })
  await person($, 'review')
  await $.turn.start({ text: 'review', turnId: 'd1' })
  await $.tool.call({ tool: 'Workflow', script: 'x', tool_use_id: 'toolu_wf_dot' })
  await fail($, 1)
  await done($, 'd1')
  expect(prompts.length).toBe(0)
  await $.prompt.submit({ text: real('wf.1'), wait: false, origin: { kind: 'task-notification' } })
  await $.turn.start({ text: '', turnId: 'd2' })
  await done($, 'd2')
  expect(prompts.length).toBe(1)
})

test('a prompt of 3,000 notifications is read in one pass', async ($, on) => {
  const many = Array.from({ length: 3_000 }, (_, i) => real(`t${i}`)).join('\n')
  const prompts = await twoFlows($, on, `${many}\n${real('taska')}\n${real('taskb')}`)
  expect(prompts.length).toBe(1)
})

test('a notification with an empty status ends nothing', async ($, on) => {
  const prompts = await twoFlows($, on, `${real('taska')}\n${real('taskb', { status: ' ' })}`)
  expect(prompts.length).toBe(0)
})

test('two blocks that were cut off after their heads still end the runs they name', async ($, on) => {
  const head = (id: string): string => `<task-notification>\n<task-id>${id}</task-id>\n<status>completed</status>\n`
  const prompts = await twoFlows($, on, `${head('taska')}${head('taskb')}`)
  expect(prompts.length).toBe(1)
})

test('after a quoted notification with a result of its own, the next quoted one still ends nothing', async ($, on) => {
  const prompts = await twoFlows($, on, block('taska', `My inbox held:\n${block('other', 'fine')}\n${quote('taskb')}\nboth of another session.`))
  expect(prompts.length).toBe(0)
})

