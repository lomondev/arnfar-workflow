import { expect, test } from 'claude-code/testing'

// The tracker's own prompt ("Resolve these N errors from the work tracker") starts a turn. In a session
// nobody watches (claude -p, an eval run, CI) the answer to that turn became the result of the run, in
// place of the answer that was asked for. So: no surface, no prompt. The switch WORK_TRACKER_PROMPTS=off
// does the same where a surface is there and nobody watches it.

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
const BUILD = { tool: 'Bash', command: 'make build', description: 'Build', tool_use_id: 'toolu_build_1' } as const
const CHECK = { tool: 'Bash', command: 'bun test', description: 'Run tests', tool_use_id: 'toolu_check_2' } as const

test('in a session that draws nowhere (claude -p) open errors start no turn, stay on the board and close with the tool', async ($, on) => {
  let now = 1_000
  const prompts: string[] = []
  const toasts: string[] = []
  let storeWrites = 0
  on('session.surfaces', () => ({ value: [] }))
  on('store.get', () => ({ value: undefined }))
  on('store.set', () => {
    storeWrites++
    return { value: undefined }
  })
  on('clock.now', () => ({ value: (now += 500) }))
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: SESSION_USAGE }))
  on('process.run', () => ({ value: RUN }))
  on('ui.toast', (_, e) => {
    toasts.push(e.text)
    return { value: undefined }
  })
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))
  on('prompt.submit', (_, e) => {
    prompts.push(e.text)
    return { text: e.text }
  })
  on('tool.call', () => ({ result: {}, isError: true, text: 'make: *** [build] Error 2' }))
  const done = (turnId: string) => $.turn.complete({ answer: 'The review report.', durationMs: 10, isAborted: false, reason: 'answer', turnId, usage: USAGE })

  await $.turn.start({ text: 'review the change', turnId: 'h1' })
  await $.tool.call(BUILD)
  // A sub-agent's failed check: it is a real failure, so it is listed open like any other.
  await $.tool.call({ ...CHECK, agentId: 'a1' })
  await done('h1')
  await $.turn.start({ text: 'and the next file', turnId: 'h2' })
  await done('h2')

  // Nothing went out, nothing was counted as sent, and no toast claims a send.
  expect(prompts.length).toBe(0)
  expect(storeWrites).toBe(0)
  expect(toasts.filter(t => t.startsWith('Auto-fix')).length).toBe(0)

  // The errors are not hidden: both are open on the board, the check named as a check.
  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect((await ui.find({ type: 'Text', text: /ERRORS · 2 OPEN/ }))?.text).toBe('ERRORS · 2 OPEN')
  expect((await ui.find({ type: 'Text', text: /Bash check · Run tests/ }))?.text).toContain('↳ Bash check')
  expect(await ui.find({ type: 'Text', text: /sent \d/ })).toBeFalsy()

  // The tool still closes one, and a failed check still closes only on a passing re-run.
  const closed = await $.tool.call({ tool: 'mcp__work-tracker__resolve_error', id: 'toolu_build_1', outcome: 'not_relevant', note: 'A scratch build.', tool_use_id: 'x1' })
  expect(closed.result).toBe('Closed.')
  const refused = await $.tool.call({ tool: 'mcp__work-tracker__resolve_error', id: 'toolu_check_2', outcome: 'fixed', note: 'done', tool_use_id: 'x2' })
  expect(JSON.stringify(refused.result)).toContain('Not closed')
  expect((await ui.find({ type: 'Text', text: /ERRORS · 1 OPEN/ }))?.text).toBe('ERRORS · 1 OPEN')
  await ui.unmount()
})

test('a surface list that cannot be read counts as nobody at the screen: nothing is sent', async ($, on) => {
  let now = 1_000
  const prompts: string[] = []
  // No answer for session.surfaces here: the call rejects.
  on('clock.now', () => ({ value: (now += 500) }))
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: SESSION_USAGE }))
  on('process.run', () => ({ value: RUN }))
  on('ui.toast', () => ({ value: undefined }))
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))
  on('prompt.submit', (_, e) => {
    prompts.push(e.text)
    return { text: e.text }
  })
  on('tool.call', () => ({ result: {}, isError: true, text: 'make: *** [build] Error 2' }))

  await $.turn.start({ text: 'build', turnId: 'u1' })
  await $.tool.call(BUILD)
  await $.turn.complete({ answer: '', durationMs: 10, isAborted: false, reason: 'answer', turnId: 'u1', usage: USAGE })

  expect(prompts.length).toBe(0)
})

test('with a person at the screen the prompt is a turn of its own after the answer, and says it is not the user', async ($, on) => {
  let now = 1_000
  let surfaces: readonly ('terminal' | 'desktop')[] = ['desktop']
  const order: string[] = []
  const prompts: { text: string; kind: string; turnId: string | undefined }[] = []
  on('session.surfaces', () => ({ value: surfaces }))
  on('clock.now', () => ({ value: (now += 500) }))
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: SESSION_USAGE }))
  on('process.run', () => ({ value: RUN }))
  on('ui.toast', () => ({ value: undefined }))
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('turn.complete', (_, e) => {
    order.push(`answer of ${e.turnId}`)
    return { text: '' }
  })
  on('prompt.submit', (_, e) => {
    // A prompt of the person is let in and not counted: only the tracker's own are.
    if (e.origin.kind !== 'plugin') return { text: e.text }
    order.push('tracker prompt')
    prompts.push({ text: e.text, kind: e.origin.kind, turnId: e.turnId })
    return { text: e.text }
  })
  on('tool.call', () => ({ result: {}, isError: true, text: 'make: *** [build] Error 2' }))
  const done = (turnId: string) => $.turn.complete({ answer: 'May I write the plan files?', durationMs: 10, isAborted: false, reason: 'answer', turnId, usage: USAGE })

  await $.turn.start({ text: 'build', turnId: 'i1' })
  await $.tool.call(BUILD)
  expect(prompts.length).toBe(0)
  await done('i1')

  // Sent once, after the engine closed the turn, and not into a running turn.
  expect(order).toEqual(['answer of i1', 'tracker prompt'])
  expect(prompts[0]?.kind).toBe('plugin')
  expect(prompts[0]?.turnId).toBeUndefined()
  expect(prompts[0]?.text).toContain('not from the user')
  expect(prompts[0]?.text).toContain('approves nothing')
  expect(prompts[0]?.text).toContain('say that again at the end of this reply')
  expect(prompts[0]?.text).toContain('refused, denied or stopped')
  expect(prompts[0]?.text).toContain('do not run it again')

  // The surface is read at each send: once the last client is gone, a new error is not sent.
  // A new request of the person, so that the one batch of a request is free again and only the surface can stop it.
  surfaces = []
  await $.prompt.submit({ text: 'deploy', wait: false, origin: { kind: 'composer' } })
  await $.turn.start({ text: 'deploy', turnId: 'i2' })
  await $.tool.call({ tool: 'Bash', command: 'make deploy', description: 'Deploy', tool_use_id: 'toolu_deploy_3' })
  await done('i2')
  expect(prompts.length).toBe(1)
})

test('a stopped turn sends nothing', async ($, on) => {
  let now = 1_000
  const prompts: string[] = []
  on('session.surfaces', () => ({ value: ['terminal'] }))
  on('clock.now', () => ({ value: (now += 500) }))
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: SESSION_USAGE }))
  on('process.run', () => ({ value: RUN }))
  on('ui.toast', () => ({ value: undefined }))
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))
  on('prompt.submit', (_, e) => {
    prompts.push(e.text)
    return { text: e.text }
  })
  on('tool.call', () => ({ result: {}, isError: true, text: 'make: *** [build] Error 2' }))

  await $.turn.start({ text: 'build', turnId: 's1' })
  await $.tool.call(BUILD)
  await $.turn.complete({ answer: '', durationMs: 10, isAborted: true, reason: 'aborted', turnId: 's1', usage: USAGE })

  expect(prompts.length).toBe(0)
})

for (const value of ['off', 'OFF', ' 0 ', 'false', 'no']) {
  test(`WORK_TRACKER_PROMPTS=${JSON.stringify(value)} stops the tracker's own prompts in a terminal session; a press on Fix still sends`, async ($, on) => {
    let now = 1_000
    const prompts: string[] = []
    const asked: string[] = []
    on('env.get', (_, e) => {
      asked.push(e.name)
      return { value: e.name === 'WORK_TRACKER_PROMPTS' ? value : undefined }
    })
    on('session.surfaces', () => ({ value: ['terminal'] }))
    on('clock.now', () => ({ value: (now += 500) }))
    on('session.cwd', () => ({ value: '/repo' }))
    on('session.usage', () => ({ value: SESSION_USAGE }))
    on('process.run', () => ({ value: RUN }))
    on('ui.toast', () => ({ value: undefined }))
    on('turn.start', (_, e) => ({ turnId: e.turnId }))
    on('turn.complete', () => ({ text: '' }))
    on('prompt.submit', (_, e) => {
      prompts.push(e.text)
      return { text: e.text }
    })
    on('tool.call', () => ({ result: {}, isError: true, text: 'make: *** [build] Error 2' }))

    await $.turn.start({ text: 'build', turnId: 'e1' })
    await $.tool.call(BUILD)
    await $.turn.complete({ answer: '', durationMs: 10, isAborted: false, reason: 'answer', turnId: 'e1', usage: USAGE })

    expect(asked).toContain('WORK_TRACKER_PROMPTS')
    expect(prompts.length).toBe(0)

    // The band and the board say why nothing goes out.
    const band = await $.ui.mount({ ...BAND, surface: 'terminal' })
    expect((await band.find({ type: 'Text', text: /auto off \(env\)/ }))?.text).toBe('auto off (env)')
    await band.unmount()
    const ui = await $.ui.mount({ ...BOARD, surface: 'terminal' })
    expect((await ui.find({ type: 'Text', text: /ERRORS · 1 OPEN/ }))?.text).toBe('ERRORS · 1 OPEN')
    expect((await ui.find({ type: 'Text', text: /WORK_TRACKER_PROMPTS is off/ }))?.text).toContain('nothing is sent by itself')

    // A person's own press is not the tracker's own prompt: it still sends.
    await ui.press({ key: 'err-fix-all' })
    expect(prompts.length).toBe(1)
    expect(prompts[0]).toContain('id: toolu_build_1')
    await ui.unmount()
  })
}

for (const value of ['on', '', 'auto']) {
  test(`WORK_TRACKER_PROMPTS=${JSON.stringify(value)} leaves auto-fix on in a terminal session`, async ($, on) => {
    let now = 1_000
    const prompts: string[] = []
    on('env.get', () => ({ value }))
    on('session.surfaces', () => ({ value: ['terminal'] }))
    on('clock.now', () => ({ value: (now += 500) }))
    on('session.cwd', () => ({ value: '/repo' }))
    on('session.usage', () => ({ value: SESSION_USAGE }))
    on('process.run', () => ({ value: RUN }))
    on('ui.toast', () => ({ value: undefined }))
    on('turn.start', (_, e) => ({ turnId: e.turnId }))
    on('turn.complete', () => ({ text: '' }))
    on('prompt.submit', (_, e) => {
      prompts.push(e.text)
      return { text: e.text }
    })
    on('tool.call', () => ({ result: {}, isError: true, text: 'make: *** [build] Error 2' }))

    await $.turn.start({ text: 'build', turnId: 'o1' })
    await $.tool.call(BUILD)
    await $.turn.complete({ answer: '', durationMs: 10, isAborted: false, reason: 'answer', turnId: 'o1', usage: USAGE })

    expect(prompts.length).toBe(1)
  })
}

test('session.start registers the commands and the tool when the switch and the surface list cannot be read', async ($, on) => {
  const commands: string[] = []
  const tools: string[] = []
  const prompts: string[] = []
  let now = 1_000
  // An engine that answers neither: the variable read fails, and the surface list is no list.
  on('env.get', () => {
    throw new Error('no env here')
  })
  on('session.surfaces', () => ({ value: undefined as never }))
  on('clock.now', () => ({ value: (now += 500) }))
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: SESSION_USAGE }))
  on('process.run', () => ({ value: RUN }))
  on('ui.toast', () => ({ value: undefined }))
  on('ui.open', () => ({ value: { isPlaced: true } }))
  on('command.register', (_, e) => {
    commands.push(e.name)
    return { value: { command: e.name } }
  })
  on('tool.register', (_, e) => {
    tools.push(e.name)
    return { value: { tool: e.name } }
  })
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))
  on('prompt.submit', (_, e) => {
    prompts.push(e.text)
    return { text: e.text }
  })
  on('tool.call', () => ({ result: {}, isError: true, text: 'make: *** [build] Error 2' }))

  await $.session.start({ cwd: '/repo', surface: null, isInteractive: false })
  for (const name of ['tracker-reset', 'band', 'board', 'fix-errors', 'autofix']) expect(commands).toContain(name)
  expect(tools).toContain('resolve_error')

  // In doubt nothing is sent; the error is still listed.
  await $.turn.start({ text: 'build', turnId: 'g1' })
  await $.tool.call(BUILD)
  await $.turn.complete({ answer: 'done', durationMs: 10, isAborted: false, reason: 'answer', turnId: 'g1', usage: USAGE })
  expect(prompts.length).toBe(0)
  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect((await ui.find({ type: 'Text', text: /ERRORS · 1 OPEN/ }))?.text).toBe('ERRORS · 1 OPEN')
  await ui.unmount()
})

// What the engine answers for a call it refused or stopped, as the session records of the measured runs hold it.
const REFUSALS: [id: string, command: string, text: string][] = [
  ['ref-rule', "python3 - <<'E'\nopen('plan-be.md', 'w').write('run bun test')\nE", "Permission to use Bash with command python3 - <<'E'\nopen('plan-be.md', 'w').write('run bun test')\nE has been denied."],
  ['ref-mode', 'make deploy', "Permission to use Bash has been denied because Claude Code is running in don't ask mode. IMPORTANT: do not attempt to bypass the intent behind this denial."],
  ['ref-check', 'bun test', 'Permission for this command was denied by a built-in Claude Code safety check, not by the user.'],
  ['ref-stop', 'bun run build', '[Tool call not completed: your task was stopped. The call may have run in part or in full. Run it again only if a later message tells you to continue.]'],
]

test('a call the engine refused or stopped is no error to fix: it is shown as denied and never sent', async ($, on) => {
  let now = 1_000
  const prompts: string[] = []
  const toasts: string[] = []
  const answers = new Map<string, string>(REFUSALS.map(([id, , text]) => [id, text]))
  on('session.surfaces', () => ({ value: ['terminal'] }))
  on('clock.now', () => ({ value: (now += 500) }))
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: SESSION_USAGE }))
  on('process.run', () => ({ value: RUN }))
  on('ui.toast', (_, e) => {
    toasts.push(e.text)
    return { value: undefined }
  })
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))
  on('prompt.submit', (_, e) => {
    prompts.push(e.text)
    return { text: e.text }
  })
  on('tool.call', (_, e) => ({ result: {}, isError: true, text: answers.get(e.tool_use_id) ?? 'Exit code 1\nPermission to use the port was denied' }))
  const done = (turnId: string) => $.turn.complete({ answer: 'May I write the plan files?', durationMs: 10, isAborted: false, reason: 'answer', turnId, usage: USAGE })

  await $.turn.start({ text: 'plan the feature', turnId: 'f1' })
  for (const [id, command] of REFUSALS) await $.tool.call({ tool: 'Bash', command, description: `Call ${id}`, tool_use_id: id })
  await done('f1')

  // The question of the turn stays the last word: no prompt, no "check failed", nothing listed as an error.
  expect(prompts).toEqual([])
  expect(toasts.filter(t => t.includes('Check failed') || t.startsWith('Auto-fix'))).toEqual([])
  const band = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect((await band.find({ type: 'Text', text: /^no open errors$/ }))?.text).toBe('no open errors')
  expect((await band.find({ type: 'Text', text: /^\d+✗$/ }))?.text).toBe('0✗')
  await band.unmount()
  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect((await ui.find({ type: 'Text', text: /^ERRORS · / }))?.text).toBe('ERRORS · NONE OPEN')
  // Kept for the record in the task's steps, with what the engine said.
  expect((await ui.find({ type: 'Text', text: /Permission to use Bash has been denied/ }))?.text).toContain('denied')
  expect((await ui.find({ type: 'Text', text: /Tool call not completed/ }))?.text).toContain('stopped')

  // A command that ran and failed is an error as before, also when its output holds the same words further down.
  await $.turn.start({ text: 'start the server', turnId: 'f2' })
  await $.tool.call({ tool: 'Bash', command: 'make serve', description: 'Serve', tool_use_id: 'ran-1' })
  await done('f2')
  expect((await ui.find({ type: 'Text', text: /^ERRORS · / }))?.text).toBe('ERRORS · 1 OPEN')
  await ui.unmount()
  expect(prompts.length).toBe(1)
  expect(prompts[0]).toContain('id: ran-1')
  expect(prompts[0]).not.toContain('id: ref-')
})
