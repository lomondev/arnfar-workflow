import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

import type { BranchInfo, Pr, RepoInfo, Stats, Step, Task, TaskStatus } from '../types'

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

const stats = atom({ plugin: 'work-tracker', key: 'stats' } as const, EMPTY)
const isHidden = atom({ plugin: 'work-tracker', key: 'isHidden' } as const, false)
const tasks = atom({ plugin: 'work-tracker', key: 'tasks' } as const, [] as Task[], { shape: 'tasks-1' })
const currentTask = atom({ plugin: 'work-tracker', key: 'currentTask' } as const, null as string | null)
const selected = atom({ plugin: 'work-tracker', key: 'selected' } as const, null as string | null)
const repos = atom({ plugin: 'work-tracker', key: 'repos' } as const, [] as RepoInfo[], { shape: 'repos-1' })
const isGitBusy = atom({ plugin: 'work-tracker', key: 'isGitBusy' } as const, false)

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

async function openBoard($: EngineInterface): Promise<boolean> {
  const r = await $.ui.open({ id: BOARD, title: 'Work board' }).catch(() => null)
  return r?.isPlaced === true
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    const r = await next(e)
    // Hide lasts until the next session or reload; the band always comes back.
    await update($, isHidden, () => false).catch(() => undefined)
    await $.command.register({ name: 'tracker-reset', description: 'Reset the work-tracker counters' })
    await $.command.register({ name: 'band', description: 'Show or hide the work-tracker band (terminal: ctrl+x b)' })
    await $.command.register({ name: 'board', description: 'Open the work board: tasks, tokens and git' })
    void refreshRepos($, false).catch(() => undefined)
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
    return { text: placed ? 'Work board opened.' : 'Work board is waiting for room to open.' }
  })

  // Terminal only: the desktop app does not hand mods its keys.
  on('ui.key', { component: 'Prompt', key: 'ctrl+x b' }, async ($, e, next) => {
    await update($, isHidden, v => !v).catch(() => undefined)
    return {}
  })

  on('command.run', { command: 'tracker-reset' }, async ($, e, next) => {
    await update($, stats, s => ({ ...EMPTY, branch: s.branch, dirty: s.dirty })).catch(() => undefined)
    await update($, tasks, () => []).catch(() => undefined)
    await update($, selected, () => null).catch(() => undefined)
    await update($, isHidden, () => false).catch(() => undefined)
    return { text: 'Work tracker counters reset.' }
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
    }
    return next(e)
  })

  on('tool.call', async ($, e, next) => {
    const taskId = await read($, currentTask).catch(() => null)
    const { summary, paths } = describeCall(e)
    const command = e.tool === 'Bash' && typeof e.command === 'string' ? e.command : ''
    const isCheck = command !== '' && TEST_RE.test(command)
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

    const failed = r.isError === true
    const denied = typeof r.deny === 'string'
    const ms = (await $.clock.now()) - startedAt
    const errText = failed ? clip(typeof r.text === 'string' && r.text !== '' ? r.text : 'failed', 140) : denied ? clip(r.deny ?? 'denied', 140) : null
    await patchTask($, taskId, t => ({
      ...t,
      steps: t.steps.map(s =>
        s.id === step.id ? { ...s, status: failed ? 'error' : denied ? 'denied' : 'ok', ms, error: errText } : s,
      ),
      errors: failed ? [...t.errors, `${e.tool}${summary !== '' ? ` · ${clip(summary, 40)}` : ''}: ${errText ?? ''}`].slice(-20) : t.errors,
      checksPassed: t.checksPassed + (isCheck && !failed && !denied ? 1 : 0),
      checksFailed: t.checksFailed + (isCheck && failed ? 1 : 0),
    }))
    await update($, stats, s => ({
      ...s,
      turnTools: s.turnTools + 1,
      turnErrors: s.turnErrors + (failed ? 1 : 0),
      toolErrors: s.toolErrors + (failed ? 1 : 0),
      testsPassed: s.testsPassed + (isCheck && !failed && !denied ? 1 : 0),
      testsFailed: s.testsFailed + (isCheck && failed ? 1 : 0),
      lastError: failed ? `${e.tool}${isCheck ? ' (test)' : ''}` : s.lastError,
    })).catch(() => undefined)
    if (isCheck && failed) {
      $.ui.toast(`✗ Check failed: ${clip(command, 50)}`)
    }
    return r
  })

  on('turn.complete', async ($, e, next) => {
    const r = await next(e)
    const u = e.usage
    const isMain = e.agentId === undefined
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
    if (isMain) {
      await refreshUsage($).catch(() => undefined)
      void refreshRepos($, false).catch(() => undefined)
      if (failed) $.ui.toast(`✗ Task failed (${e.reason})`)
    }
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
          <Text dimColor>{` ${s.task !== '' ? s.task : 'waiting'}`}</Text>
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
        <Text size="footnote" tabular wrap="truncate-end" maxLines={1}>
          <Text color={s.toolErrors > 0 ? 'error' : 'success'}>{s.toolErrors > 0 ? `${s.toolErrors} errors` : 'no errors'}</Text>
          {s.lastError !== null ? <Text dimColor>{` · last: ${s.lastError}`}</Text> : null}
        </Text>,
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

    return (
      <Box flexDirection={isWide ? 'row' : 'column'} gap="sm" alignItems="flex-start">
        {column('workflow', workflow)}
        {column('tokens', tokens)}
        {column('git', gitCol)}
      </Box>
    )
  })
}
