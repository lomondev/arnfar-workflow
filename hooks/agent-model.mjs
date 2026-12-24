#!/usr/bin/env node
// PreToolUse hook on the sub-agent launch tool (Claude Code): puts the model of
// skills/agent-workflow/references/models.md on every arnfar agent launch, so the
// choice does not depend on the orchestrator remembering to pass it.
//
// It acts only on this plugin's agents (designer, contract, database, backend,
// frontend, mobile, desktop), on its reviewer agent and on any other launch that is a
// /review-standards reviewer (handoff, code, ux, security: the prompt names the mode
// file), and only when the launch has no model or one below what the task needs.
// It never lowers a model, except to the one a `models:` line names for the stage.
// Any doubt (unknown agent, unreadable input, platform mode, `inherit`) exits 0
// with no output: the launch goes on exactly as it was written.
//
// Runs on node or bun, no dependencies. `--explain` prints the decision as JSON
// instead of the hook answer (used by tools/check-plugin.sh and by hand).
import { existsSync, readFileSync } from 'node:fs'
import { dirname, join } from 'node:path'

/** @typedef {'haiku' | 'sonnet' | 'opus' | 'fable'} Model */
/** @typedef {'brief' | 'coding' | 'review'} Stage */
/** @typedef {{ model: Model, effort: 'high' | null, reason: string }} Choice */
/** @typedef {{ action: 'keep' | 'set' | 'raise', agent: string, stage: Stage, given: string | null, model: Model | null, effort: 'high' | null, reason: string }} Decision */

// Permission modes with no per-call classifier: the hook may rewrite the launch in place.
const REWRITE_MODES = new Set(['default', 'acceptEdits', 'plan', 'bypassPermissions', 'dontAsk'])

/** @type {Record<Model, number>} */
const RANK = { haiku: 0, sonnet: 1, opus: 2, fable: 3 }

/** @type {Record<string, Stage>} */
const STAGE = { designer: 'brief', contract: 'brief', database: 'coding', backend: 'coding', frontend: 'coding', mobile: 'coding', desktop: 'coding' }

// The right-hand column of the table in models.md, as words a task is written with.
// Used only when the launch carries no `model:` line of a plan task, on the text `workText` leaves.
// Database row: the words for money, tenant and `not null` columns raise only in a sentence that also
// says existing data is changed; a new table that copies a sibling carries those columns and stays on `base`.
const CHANGES = 'existing|filled|add(?:s|ed|ing)?\\b(?!\\s+(?:an?\\s+|the\\s+)?(?:new\\s+)?table\\b)|alter\\w*|chang(?:e[sd]?|ing)|backfill\\w*|drop\\w*|renam(?:e[sd]?|ing)'
const COLUMNS = 'money|amount|tenant|hof_id|com_id|not null'
// The rest of one sentence: up to a line end or a `.`, `!`, `?`, `;` that a space or the end follows.
const SAME_SENTENCE = '(?:(?![.!?;](?:\\s|$))[^\\n])*?'
/** @type {Record<string, { base: Model, up: Model, when: RegExp, why: string }>} */
const TABLE = {
  designer: {
    base: 'opus',
    up: 'fable',
    when: /\bno (reference|similar screen|design system)\b|\bbrand[- ]facing\b|\bnew kind of screen\b/i,
    why: 'open design',
  },
  contract: {
    base: 'opus',
    up: 'fable',
    when: /\b(rabbitmq|amqp|publish(es|ing)? (an? )?event|domain event|more than one (repo|service)|(two|three|several|multiple) (other )?(repos|services)|new service|new integration|architecture (is )?open)\b/i,
    why: 'shared contract or events',
  },
  database: {
    base: 'sonnet',
    up: 'opus',
    when: new RegExp(
      `\\b(?:already holds data|existing (?:data|rows|table)|filled table|backfill|unique (?:rule|index|constraint)|not reversible|irreversible|drop (?:column|table)|rename (?:column|table)|lock|concurrent)\\b` +
        `|\\b(?:${CHANGES})\\b${SAME_SENTENCE}\\b(?:${COLUMNS})\\b|\\b(?:${COLUMNS})\\b${SAME_SENTENCE}\\b(?:${CHANGES})\\b`,
      'i',
    ),
    why: 'migration risk',
  },
  backend: {
    base: 'sonnet',
    up: 'opus',
    when: /\b(money|amount|balance|payment|refund|price|calculat\w+|permission|authoriz\w+|auth|tenant|transaction|row lock|lock|idempoten\w+|state (change|machine|transition)|approv\w+|error handler|database client|shared plugin|cause (is )?(not known|unknown)|root cause)\b/i,
    why: 'risky backend code',
  },
  frontend: {
    base: 'sonnet',
    up: 'opus',
    when: /\b(money|amount|balance|payment|price|permission|auth|log ?out|destructive|delete|void|app shell|theme|navigation blocker|state machine)\b/i,
    why: 'risky screen code',
  },
  mobile: {
    base: 'sonnet',
    up: 'opus',
    when: /\b(money|amount|balance|payment|price|permission|auth|log ?out|destructive|delete|void|app shell|theme|navigation blocker|state machine)\b/i,
    why: 'risky app code',
  },
  desktop: {
    base: 'sonnet',
    up: 'opus',
    when: /\b(money|amount|balance|payment|price|permissions?|auth|log ?out|destructive|delete|void|app shell|theme|navigation blocker|state machine|ipc|tauri(::| )commands?|capabilit\w+|csp|content security policy|updater|auto[- ]?updat\w+|keychain|keyring|credential\w*|(access|refresh|stored|saved|session|auth) (token|secret|password)s?|stronghold|(read|writ|sav)\w* (\w+ ){0,4}(files?|disk|folders?)|file ?system|(run|spawn|start|launch|execut)\w* (\w+ ){0,4}(process(es)?|binar(y|ies)|executables?)|shell (plugin|commands?)|asset protocol|remote domains?|dangerous\w+|security settings?|sidecar|child process)\b/i,
    why: 'risky desktop code',
  },
}

/**
 * The launch text without what names a skill and not the work: the `skills:` line of a task block and
 * every path that ends in `/SKILL.md` (`.../backend-auth/SKILL.md` is not auth work).
 * @param {string} text
 */
function workText(text) {
  return text.replace(/^[ \t]*skills:.*$/gm, ' ').replace(/\S*\/SKILL\.md/g, ' ')
}

/** @param {unknown} v @returns {Model | null} */
function toModel(v) {
  if (typeof v !== 'string') return null
  const s = v.trim().toLowerCase()
  for (const m of /** @type {Model[]} */ (['fable', 'opus', 'sonnet', 'haiku'])) if (s === m || s.includes(m)) return m
  return null
}

/** Walks up from `start` and returns the first folder for which `test` is true. @param {string} start @param {(dir: string) => boolean} test */
function findUp(start, test) {
  let d = start
  for (let i = 0; i < 40; i++) {
    if (test(d)) return d
    const up = dirname(d)
    if (up === d) return null
    d = up
  }
  return null
}

/** @param {string} p */
function readText(p) {
  try {
    return readFileSync(p, 'utf8')
  } catch {
    return ''
  }
}

/** The workspace profile: the nearest AGENTS.md or CLAUDE.md with `repos:`. @param {string} ws */
function profileOf(ws) {
  const dir = findUp(ws, d => /^repos:/m.test(readText(join(d, 'AGENTS.md'))) || /^repos:/m.test(readText(join(d, 'CLAUDE.md'))))
  if (dir === null) return ''
  const agents = readText(join(dir, 'AGENTS.md'))
  return /^repos:/m.test(agents) ? agents : readText(join(dir, 'CLAUDE.md'))
}

/** Arnfar platform mode: sdlc.md §2 decides the model, not this hook. @param {string} ws */
function isPlatform(ws) {
  if (findUp(ws, d => existsSync(join(d, 'docs/platform/sdlc.md'))) !== null) return true
  return /^## Agent workflow \(SDLC\)/m.test(readText(join(ws, 'AGENTS.md')))
}

/**
 * `models: { brief: auto, coding: opus, review: auto }` of the profile; a missing key is `auto`.
 * The same keys written as a block (`models:` alone, then indented `key: value` lines) are read too:
 * a hand-edited profile in that form used to be ignored without a word.
 * @param {string} profile @param {Stage} stage
 */
function stageSetting(profile, stage) {
  const inline = /^models:[ \t]*\{([^}\n]*)\}/m.exec(profile)
  const block = inline === null ? /^models:[ \t]*(?:#[^\n]*)?\r?\n((?:[ \t]+[^\n]*(?:\r?\n|$))+)/m.exec(profile) : null
  const body = inline?.[1] ?? block?.[1] ?? ''
  // [ \t]* and not \s*: in the block form a key with no value (`coding:` then `review: opus` on the
  // next line) used to read the next key's name as its model, and the hook then did nothing for that stage.
  const m = new RegExp(`\\b${stage}[ \\t]*:[ \\t]*([\\w.\\-\\[\\]]+)`).exec(body)
  return (m?.[1] ?? 'auto').toLowerCase()
}

/**
 * The value of a task's `model:` line: `inherit`, an alias, or a full id such as `claude-opus-<version>`.
 * The launch tool takes aliases only, so a full id counts as its family. Any other word (a task that
 * says `model: Supplier`) is not a model line.
 * @param {string} word @returns {Model | 'inherit' | null}
 */
function plannedModel(word) {
  const s = word.toLowerCase()
  if (s === 'inherit') return 'inherit'
  if (Object.prototype.hasOwnProperty.call(RANK, s)) return /** @type {Model} */ (s)
  return /(^|[.:/])claude-/.test(s) ? toModel(s) : null
}

/**
 * models.md §2: when `fable` cannot run, the launch moves to `opus` and says so with a
 * `model-fallback: opus (<why>)` line in its prompt. Without that line a launch on `opus` is raised
 * back to `fable`, which made the documented fallback impossible. Only this one step is accepted.
 * @param {string} text @param {Model | null} given @param {Model} want
 */
function isDeclaredFallback(text, given, want) {
  if (want !== 'fable' || given !== 'opus') return false
  const line = /^\s*model-fallback:\s*([\w.\-\[\]]+)/m.exec(text)
  return line !== null && plannedModel(line[1] ?? '') === 'opus'
}

/** Which agent of this plugin a launch is, or `review`, or null for anything else. @param {string} type @param {string} text */
function agentOf(type, text) {
  const name = type.replace(/^arnfar-workflow:/, '')
  if (type.startsWith('arnfar-workflow:') && STAGE[name] !== undefined) return name
  // The reviewer agent is a review whatever its prompt says: a launch that lost its `Review mode:` line still gets the review model.
  if (type === 'arnfar-workflow:reviewer') return 'review'
  if (/review-standards\/modes\/(handoff|code|ux|security)\.md|\/(arnfar-workflow:)?review-standards (handoff|code|ux|security)\b/.test(text)) return 'review'
  return null
}

/** @param {{ tool_input?: Record<string, unknown>, cwd?: string }} input @returns {Decision | null} */
function decide(input) {
  const ti = input.tool_input ?? {}
  const type = typeof ti.subagent_type === 'string' ? ti.subagent_type : ''
  const text = `${typeof ti.description === 'string' ? ti.description : ''}\n${typeof ti.prompt === 'string' ? ti.prompt : ''}`
  const agent = agentOf(type, text)
  if (agent === null) return null
  /** @type {Stage} */
  const stage = agent === 'review' ? 'review' : (STAGE[agent] ?? 'coding')
  const ws = process.env.CLAUDE_PROJECT_DIR || input.cwd || process.cwd()
  const givenRaw = typeof ti.model === 'string' && ti.model !== '' ? ti.model : null
  const given = toModel(givenRaw)
  /** @param {Decision['action']} action @param {Choice | null} c @param {string} reason @returns {Decision} */
  const out = (action, c, reason) => ({ action, agent, stage, given: givenRaw, model: c?.model ?? null, effort: c?.effort ?? null, reason })

  if (isPlatform(ws)) return out('keep', null, 'Arnfar platform mode: sdlc.md decides')

  // 2. The user's `models:` line: a named model always, `inherit` never touched.
  const setting = stageSetting(profileOf(ws), stage)
  if (setting === 'inherit') return out('keep', null, `models.${stage} is inherit`)
  if (setting !== 'auto') {
    const named = toModel(setting)
    if (named === null) return out('keep', null, `models.${stage} names a model this tool cannot pass`)
    if (given === named) return out('keep', null, `already models.${stage}`)
    if (isDeclaredFallback(text, given, named)) return out('keep', null, `declared fallback: ${named} could not run`)
    // models.md §2: every review runs with effort high, also on a model the user named.
    return out('set', { model: named, effort: stage === 'review' ? 'high' : null, reason: '' }, `models.${stage} in AGENTS.md`)
  }

  // 3. The task's own `model:` line, else the table.
  /** @type {Choice} */
  let want
  const line = /^\s*model:\s*([\w.\-\[\]]+)[ \t]*(?:\(([^)\n]*)\))?/m.exec(text)
  const planned = line === null ? null : plannedModel(line[1] ?? '')
  if (agent === 'review') {
    want = { model: 'opus', effort: 'high', reason: 'every review runs on opus' }
  } else if (planned !== null) {
    if (planned === 'inherit') return out('keep', null, 'the task says model: inherit')
    const m = planned
    want = { model: m, effort: stage === 'coding' && RANK[m] >= RANK.opus ? 'high' : null, reason: `the task's model: line${line?.[2] ? ` (${line[2].trim()})` : ''}` }
  } else {
    const row = TABLE[agent]
    if (row === undefined) return null
    const hit = row.when.exec(workText(text))
    want = hit
      ? { model: row.up, effort: stage === 'coding' ? 'high' : null, reason: `${row.why}: "${hit[0].toLowerCase().slice(0, 60)}"` }
      : { model: row.base, effort: null, reason: `routine ${agent} work` }
  }

  if (given === null && givenRaw !== null) return out('keep', null, 'the launch names a model this hook does not know')
  if (given === null) return out('set', want, want.reason)
  // Never lower: a model above the choice is the orchestrator's step up after a failed round.
  if (RANK[given] >= RANK[want.model]) return out('keep', null, `already ${given}`)
  if (isDeclaredFallback(text, given, want.model)) return out('keep', null, `declared fallback: ${want.model} could not run`)
  return out('raise', want, want.reason)
}

/** @returns {Promise<string>} */
async function readStdin() {
  /** @type {Buffer[]} */
  const chunks = []
  for await (const c of process.stdin) chunks.push(/** @type {Buffer} */ (c))
  return Buffer.concat(chunks).toString('utf8')
}

async function main() {
  const explain = process.argv.includes('--explain')
  /** @type {{ tool_input?: Record<string, unknown>, cwd?: string, permission_mode?: string }} */
  let input
  try {
    input = JSON.parse(await readStdin())
  } catch {
    return
  }
  const d = decide(input)
  if (explain) {
    process.stdout.write(`${JSON.stringify(d)}\n`)
    return
  }
  if (d === null || d.action === 'keep' || d.model === null) return
  const effort = d.effort !== null && (input.tool_input ?? {}).effort === undefined ? d.effort : null
  const what = `${d.agent} agent ${d.action === 'raise' ? `raised from ${d.given} to` : 'set to'} ${d.model}${effort !== null ? ' (effort high)' : ''}: ${d.reason}`
  // Where a classifier reviews each call (auto mode), an input changed after its review is
  // refused anyway, with a less clear message. There the hook refuses the launch itself and
  // says what to pass; the same launch with that model then goes through untouched.
  const mode = typeof input.permission_mode === 'string' ? input.permission_mode : ''
  if (!REWRITE_MODES.has(mode)) {
    const args = `model: "${d.model}"${effort !== null ? `, effort: "${effort}"` : ''}`
    // Without this the only way out of a `fable` that cannot run was a launch this hook refuses again.
    const fallback = d.model === 'fable' ? ' Only if that launch then fails because fable cannot run: launch on model: "opus" with the line `model-fallback: opus (<the error>)` added to the prompt.' : ''
    process.stdout.write(
      `${JSON.stringify({
        hookSpecificOutput: {
          hookEventName: 'PreToolUse',
          permissionDecision: 'deny',
          permissionDecisionReason: `arnfar-workflow model rule (references/models.md): launch this ${d.agent} agent again with ${args} and everything else unchanged. Reason: ${d.reason}. This is the plugin's own rule, not a failure: do not ask the user, re-issue the call.${fallback}`,
        },
      })}\n`,
    )
    return
  }
  /** @type {Record<string, unknown>} */
  const updatedInput = { ...(input.tool_input ?? {}), model: d.model }
  if (effort !== null) updatedInput.effort = effort
  const note = `arnfar-workflow: ${what}.`
  process.stdout.write(
    `${JSON.stringify({
      systemMessage: note,
      hookSpecificOutput: { hookEventName: 'PreToolUse', updatedInput, additionalContext: note },
    })}\n`,
  )
}

main().catch(() => undefined)
