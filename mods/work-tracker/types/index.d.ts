export type TaskStatus = 'idle' | 'running' | 'done' | 'failed' | 'aborted'

export type Stats = {
  branch: string | null
  dirty: number
  tokensIn: number
  tokensOut: number
  tokensCached: number
  contextPercent: number | null
  costUsd: number | null
  task: string
  status: TaskStatus
  turnTools: number
  turnErrors: number
  tasksDone: number
  tasksFailed: number
  testsPassed: number
  testsFailed: number
  toolErrors: number
  lastError: string | null
}

/** One tool call inside a task: what ran and how it ended. */
export type Step = {
  id: string
  tool: string
  summary: string
  status: 'running' | 'ok' | 'error' | 'denied'
  isCheck: boolean
  isSubagent: boolean
  ms: number | null
  error: string | null
}

/** One prompt you sent and everything Claude did for it. */
export type Task = {
  id: string
  prompt: string
  status: Exclude<TaskStatus, 'idle'>
  startedAt: number
  durationMs: number | null
  tokensIn: number
  tokensOut: number
  tokensCached: number
  model: string | null
  steps: Step[]
  stepCount: number
  errors: string[]
  checksPassed: number
  checksFailed: number
  paths: string[]
}

/**
 * What a failure is: a failed test / typecheck / lint run, a read-only look
 * that came back non-zero (closed by itself, never sent), or anything else.
 */
export type ErrorKind = 'check' | 'probe' | 'error'

/** One failed tool call, kept with enough detail to see the cause and fix it. */
export type ErrorItem = {
  id: string
  taskId: string | null
  /** Same key on a later call that passes means this error is resolved. */
  key: string
  tool: string
  summary: string
  command: string | null
  detail: string
  kind: ErrorKind
  isCheck: boolean
  isSubagent: boolean
  at: number
  /** stuck: sent as often as allowed, or Claude said it cannot fix it. It waits for you. */
  status: 'open' | 'resolved' | 'dismissed' | 'stuck'
  resolvedBy: 'rerun' | 'user' | 'claude' | 'probe' | null
  /** What Claude said when it closed the error or gave up on it. */
  note: string | null
  fixAttempts: number
}

/**
 * One line of Claude's own task list (the plan it keeps while it works), numbered
 * in order, with the time it started and ended: the timeline of the work.
 */
export type Checkpoint = {
  /** 1-based place in the list: shown as `Task <n>`. */
  n: number
  /** The task id of a host whose list has ids (TaskCreate), else ''. */
  key: string
  text: string
  status: 'pending' | 'running' | 'done'
  startedAt: number | null
  endedAt: number | null
  /** True when the host ticks the running line off by itself as the turn ends. */
  closesAtTurnEnd: boolean
}

/** Which open errors are sent back to Claude when a task ends. */
export type AutoFix = 'off' | 'checks' | 'all'

export type Pr = {
  number: number
  title: string
  state: string
  isDraft: boolean
  head: string
  url: string
}

export type BranchInfo = { name: string; age: string; isMerged: boolean; isCurrent: boolean }

export type RepoInfo = {
  root: string
  name: string
  branch: string | null
  dirty: number
  ahead: number | null
  behind: number | null
  base: string | null
  branches: BranchInfo[]
  prs: Pr[] | null
  prNote: string | null
  checkedAt: number
}

declare module 'claude-code' {
  interface PluginState {
    'work-tracker': {
      stats: Stats
      isHidden: boolean
      tasks: Shaped<Task[]>
      currentTask: string | null
      selected: string | null
      repos: Shaped<RepoInfo[]>
      isGitBusy: boolean
      errors: Shaped<ErrorItem[]>
      openError: string | null
      autoFix: AutoFix
      autoRuns: number
      /** True while the switch WORK_TRACKER_PROMPTS is off: said on the band and the board. */
      isMuted: boolean
      checkpoints: Shaped<Checkpoint[]>
    }
  }
}
