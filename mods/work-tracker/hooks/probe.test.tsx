import { expect, test } from 'claude-code/testing'

// A command that only reads and exits non-zero is an answer, not a fault: grep with no match, a diff that
// finds a difference, ls of a missing folder, a glob that matches nothing. It is kept on the board, closed,
// and never sent. The first lists are commands of real runs (paths shortened) that were sent as "errors to
// resolve" before 0.4.3, most of them from sub-agents. The second lists must stay errors: the old test let
// some of them pass as probes.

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

/** Read-only: every one of these must be closed at once as a probe. */
const LOOKS: string[] = [
  // From the runs: a quoted `\|`, a quoted `|`, a glob with no match, a loop over repos, a command substitution.
  'cd desktop; ls node_modules/react-router/dist/development | head -30; grep -rn "flushSync\\|NavigationType" node_modules/react-router/dist/development/index.d.ts | head; which playwright chromium google-chrome; ls -d /Applications/*Chrome* 2>/dev/null',
  `cd desktop; cat src-tauri/tauri.conf.json; rg -n "titles|format|dateTime|toLocale|Intl" src --glob '*.ts*' | head -40; cat src/app/*outer*.tsx src/core/native/*.ts`,
  'cd be-ws; ls -la; cat AGENTS.md; ls -R docs 2>/dev/null; for d in */; do echo "== $d"; git -C $d rev-parse --is-inside-work-tree 2>/dev/null && { git -C $d status --porcelain -uall; git -C $d diff --stat; }; done',
  'cd be-ws; ls -la . *; for r in */; do [ -d $r/.git ] && { echo "== $r"; git -C $r status --porcelain -uall; git -C $r log --oneline | head -3; }; done',
  `cd desktop; grep -rn 'queryClient' src --include='*.ts'; f=$(grep -rlE 'function useBlocker' node_modules/react-router/dist/development --include='*.mjs' | head -1); echo "$f"; grep -n 'function useBlocker' -A 6 "$f"`,
  'cd backend; ls; cat package.json; find src -type f | grep -v node_modules; cat -n src/index.ts src/app.ts 2>/dev/null; cat -n src/domain/errors/*.ts',
  // The same shapes, one at a time.
  'grep -rn "=>" src',
  'diff a.txt b.txt',
  'ls missing 2>/dev/null || echo none',
  "sed -n '1,40p' src/a.ts",
  "sed -n -e '/export/p' -e '$p' src/a.ts",
  'command -v psql',
  'git diff --stat &>/dev/null',
  'ls a | xargs -n1 cat',
  "awk '{print $1}' f.txt",
  '# look first\nls -la',
  'while read f; do cat -n $f; done < list.txt',
  'if [ -f a ]; then cat a; else echo none; fi',
  'git -c color.ui=false status',
  'git stash list',
  'bun --version',
  'test -f a && echo "a > b"',
  // A line that only reads runs no check, whatever it names: before, each of these was a "failed check".
  'cat vitest.config.ts',
  'cat jest.config.js | head -20',
  'ls node_modules/.bin/tsc',
  'command -v pytest',
  'grep -n vitest package.json',
]

/** Writes a file, runs another program, or cannot be read safely: every one of these must stay an open error. */
const ACTS: string[] = [
  'echo hi > out.txt',
  'grep x f >> log.txt',
  'ls 2> err.txt',
  'ls >/dev/null.txt',
  'ls &> all.txt',
  'cat $(rm -rf build)',
  'echo "$(rm x)"',
  'echo `rm x`',
  'ls; rm -rf build',
  '(cd x && rm y)',
  "find . -name '*.tmp' -delete",
  "find . -name '*.tmp' -exec rm {} \\;",
  "sed -i '' 's/a/b/' f",
  "sed 's/a/b/w out' f",
  "sed -n '1,5p;w out.txt' f",
  'env FOO=1 rm x',
  'ls | xargs rm',
  'cat f | sh',
  "cat f | xargs -I{} sh -c '{}'",
  `awk '{print > "o.txt"}' f`,
  `awk 'BEGIN{system("rm x")}'`,
  'sort -o f f',
  'uniq in.txt out.txt',
  'tree -o out.txt',
  'rg --pre ./x.sh pat',
  'awk -fprog.awk f',
  'awk --file=prog.awk f',
  'git remote -v remove origin',
  "cat <<'E' | bash\nrm x\nE",
  'python3 -c "import playwright"',
  'bun run build',
  'git commit -m "x"',
  'git branch newname',
  'git stash',
  'git diff --output=patch.diff',
  'X=1 make',
  '$CMD status',
  "grep x 'unclosed",
  'case x in a) ls;; esac',
  'S=scratch; cd $S/probe; export LC_ALL=en_US.UTF-8; psql -q -h 127.0.0.1 -p 55439 -U probe probe_test -c "select 1"',
]

for (const who of ['the main session', 'a sub-agent'] as const) {
  test(`a read-only command of ${who} that fails is closed at once and never sent`, async ($, on) => {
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
    on('tool.call', () => ({ result: {}, isError: true, text: 'Exit code 1' }))

    await $.turn.start({ text: 'look around', turnId: 'p1' })
    for (const [i, command] of LOOKS.entries()) {
      await $.tool.call({ tool: 'Bash', command, description: `Look ${i}`, tool_use_id: `look-${i}`, ...(who === 'a sub-agent' ? { agentId: 'a1' } : {}) })
    }
    await $.turn.complete({ answer: '', durationMs: 10, isAborted: false, reason: 'answer', turnId: 'p1', usage: USAGE })

    expect(prompts).toEqual([])
    const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
    expect((await ui.find({ type: 'Text', text: /^ERRORS · / }))?.text).toBe('ERRORS · NONE OPEN')
    expect((await ui.find({ type: 'Text', text: /probe, not sent/ }))?.text).toContain('probe')
    await ui.unmount()
  })

  test(`a command of ${who} that writes, runs a program or cannot be read stays an open error and is sent`, async ($, on) => {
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
    on('tool.call', () => ({ result: {}, isError: true, text: 'Exit code 1' }))

    await $.turn.start({ text: 'do the work', turnId: 'w1' })
    for (const [i, command] of ACTS.entries()) {
      await $.tool.call({ tool: 'Bash', command, description: `Act ${i}`, tool_use_id: `act-${i}`, ...(who === 'a sub-agent' ? { agentId: 'a1' } : {}) })
    }
    await $.turn.complete({ answer: '', durationMs: 10, isAborted: false, reason: 'answer', turnId: 'w1', usage: USAGE })

    const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
    expect((await ui.find({ type: 'Text', text: /^ERRORS · / }))?.text).toBe(`ERRORS · ${ACTS.length} OPEN`)
    await ui.unmount()
    // One prompt, with the newest eight.
    expect(prompts.length).toBe(1)
    expect(prompts[0]).toContain(`id: act-${ACTS.length - 1}`)
  })
}

test('a failed check of a sub-agent is never a probe: it is counted, listed open and sent', async ($, on) => {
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
  on('tool.call', () => ({ result: {}, text: 'src/a.ts(3,1): error TS2322: Type string is not assignable to number.\ntsc 2\n 12 pass\n 0 fail' }))

  await $.turn.start({ text: 'review', turnId: 'c1' })
  // Only reading commands around the check, and the exit code hidden by `; echo`: still a failed check.
  await $.tool.call({ tool: 'Bash', command: 'cd frontend; bunx tsc --noEmit; echo "tsc $?"; bun test 2>&1 | tail -30', description: 'Run type check and tests', tool_use_id: 'toolu_tsc_1', agentId: 'a1' })
  await $.turn.complete({ answer: '', durationMs: 10, isAborted: false, reason: 'answer', turnId: 'c1', usage: USAGE })

  expect(prompts.length).toBe(1)
  expect(prompts[0]).toContain('Bash (check)')
  expect(prompts[0]).toContain('TS2322')
  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect((await ui.find({ type: 'Text', text: /^ERRORS · / }))?.text).toBe('ERRORS · 1 OPEN')
  expect((await ui.find({ type: 'Text', text: /Bash check · Run type check and tests/ }))?.text).toContain('↳ Bash check')
  await ui.unmount()
})

test('what the engine itself held read-only is a probe, for any tool of its own; a failed check never is', async ($, on) => {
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
  // The engine marks every one of these calls as held read-only by its own check.
  on('tool.call', () => ({ result: {}, isError: true, text: 'Exit code 1', isReadOnly: true as const }))

  await $.turn.start({ text: 'look around', turnId: 'h1' })
  // Not in the mod's own list, and not Bash: the engine's word is enough.
  await $.tool.call({ tool: 'Bash', command: "git tag -l 'v*'", description: 'List tags', tool_use_id: 'ro-1', agentId: 'a1' })
  await $.tool.call({ tool: 'Read', file_path: '/repo/missing.md', tool_use_id: 'ro-2', agentId: 'a1' })
  // A check stays a check, and an MCP server's own word is not taken.
  await $.tool.call({ tool: 'Bash', command: 'bun test', description: 'Run tests', tool_use_id: 'ro-3', agentId: 'a1' })
  await $.tool.call({ tool: 'mcp__notes__search', query: 'x', tool_use_id: 'ro-4' })
  await $.turn.complete({ answer: '', durationMs: 10, isAborted: false, reason: 'answer', turnId: 'h1', usage: USAGE })

  const ui = await $.ui.mount({ ...BOARD, surface: 'desktop' })
  expect((await ui.find({ type: 'Text', text: /^ERRORS · / }))?.text).toBe('ERRORS · 2 OPEN')
  expect((await ui.find({ type: 'Text', text: /probe, not sent/ }))?.text).toContain('probe')
  await ui.unmount()
  expect(prompts.length).toBe(1)
  expect(prompts[0]).toContain('id: ro-3')
  expect(prompts[0]).toContain('id: ro-4')
  expect(prompts[0]).not.toContain('id: ro-1')
  expect(prompts[0]).not.toContain('id: ro-2')
})

test('a failed check is not closed by a passing command that only names it', async ($, on) => {
  let now = 1_000
  let pass = false
  on('session.surfaces', () => ({ value: [] }))
  on('clock.now', () => ({ value: (now += 500) }))
  on('session.cwd', () => ({ value: '/repo' }))
  on('session.usage', () => ({ value: SESSION_USAGE }))
  on('process.run', () => ({ value: RUN }))
  on('ui.toast', () => ({ value: undefined }))
  on('turn.start', (_, e) => ({ turnId: e.turnId }))
  on('turn.complete', () => ({ text: '' }))
  on('tool.call', () => (pass ? { result: {}, text: 'ok' } : { result: {}, isError: true, text: 'Exit code 1\n 3 fail' }))
  const bash = (id: string, command: string) => $.tool.call({ tool: 'Bash', command, description: id, tool_use_id: id })
  const band = async (re: RegExp) => {
    const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
    const text = (await ui.find({ type: 'Text', text: re }))?.text
    await ui.unmount()
    return text
  }

  await $.turn.start({ text: 'test', turnId: 'n1' })
  await bash('n-bun', 'bun test')
  await bash('n-vitest', 'npx vitest run')
  // A failing command that only names a check is listed as one more failed check; it does not take the row of a real one.
  await bash('n-add', 'bun add -d vitest')
  expect(await band(/✗ 3 open errors/)).toBe('✗ 3 open errors')
  pass = true
  // Each of these exits 0 and names a check; none of them runs one.
  await bash('n-commit', 'git commit -m "bun test and vitest are green"')
  await bash('n-notes', "cat > notes.md <<'E'\nrun bun test and vitest\nE")
  await bash('n-grep', 'grep -rn "bun test" docs')
  await bash('n-cat', 'cat vitest.config.ts')
  await bash('n-git-add', 'git add vitest.config.ts')
  await bash('n-py', 'python3 -c "import pytest; print(1)" && pip install vitest')
  await bash('n-echo', 'make build && echo next: bun test, then vitest')
  expect(await band(/✗ 3 open errors/)).toBe('✗ 3 open errors')
  expect(await band(/^\d+✓$/)).toBe('0✓')
  expect(await band(/^\d+✗$/)).toBe('3✗')
  // The very same command passing closes its own row, and only that one.
  await bash('n-add-2', 'bun add -d vitest')
  expect(await band(/✗ 2 open errors/)).toBe('✗ 2 open errors')
  expect(await band(/^\d+✓$/)).toBe('0✓')

  // A command that runs the check closes it: also through `sh -c`, where the quoted text is what runs.
  await bash('n-rerun', 'bash -lc "cd fe && bun test"')
  expect(await band(/✗ 1 open error/)).toBe('✗ 1 open error')
  await bash('n-rerun-2', 'cd fe && npx vitest run 2>&1 | tail -3')
  expect(await band(/^no open errors$/)).toBe('no open errors')
  expect(await band(/^\d+✓$/)).toBe('2✓')
})
