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

/** Which open errors are sent back to Claude when the work ends. */
export type AutoFix = 'off' | 'checks' | 'all'

/** Work that still runs behind the main turn: an agent's turn, or a workflow a call started. */
export type Running = {
  /** An agent's id, or the id of the tool call that started a workflow. */
  id: string
  /** A workflow's task id as its launch named it, else null. */
  taskId: string | null
  /** True for an agent known from the engine's list alone: no start of a turn of it was heard. */
  isListed: boolean
  at: number
}

/**
 * Why the one batch of a request is held back: an agent still runs, a workflow still runs,
 * or the task list that was kept for this request has a line that is not done.
 */
export type Hold = 'agents' | 'workflow' | 'plan'

/** The errors of one request go out as one batch, once the work is at rest. */
export type Batch = {
  /** A main turn ended in the ordinary way and the batch of this request is not decided yet. */
  isDue: boolean
  /** Why it was held at the last look, null when it was not. */
  hold: Hold | null
  /** The whole task list was written during this request (a list that is sent whole), so its open lines count as work not done. */
  isPlanLive: boolean
  /** The lines of a list kept line by line (TaskCreate, TaskUpdate) that were written during this request, by their id. */
  planKeys: string[]
  /** When the task list was last written during this request; a line holds no longer than the longest hold after it. */
  planAt: number
  /** The toast that open errors wait for the next request was shown for this request. */
  isKeptSaid: boolean
}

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

/** One repo of the project map: what it holds, and whether the map still matches its working tree. */
export type MapRepo = {
  role: string
  /** Relative to the workspace root, `.` for the root itself. */
  path: string
  areas: number
  files: number
  tokens: number
  /** null when it cannot be tested from here: not a git repo, or git gave no answer. */
  isFresh: boolean | null
}

/** One area of the map: a folder with a note of its own. */
export type MapArea = { role: string; path: string; files: number; tokens: number }

/**
 * The project map of the workspace (an Obsidian vault in `docs/map`, written by `project-map.mjs`
 * of arnfar-workflow), as the board shows it. The mod only reads `map.json`; it never writes the map.
 */
export type MapInfo = {
  /** none: no `map.json` was found. bad: one was found and is not a map this mod can read. */
  status: 'none' | 'ready' | 'bad'
  /** The folder that holds the vault, absolute; '' when there is none. */
  dir: string
  areas: number
  files: number
  /** Estimated tokens of the mapped source, and of `MAP.md`, the one file an agent reads first. */
  tokens: number
  indexTokens: number
  repos: MapRepo[]
  /** Repos of `map.json` that are not in `repos`: past the number read, or with a path that is not inside the workspace. */
  skipped: number
  /** The largest areas, largest first. */
  top: MapArea[]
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
      /** Agents at work: a turn of theirs started and has not ended, or the engine's list gives them as at work. */
      agentsBusy: Shaped<Running[]>
      /** Workflows a call started whose end was not reported yet. */
      flowsOpen: Shaped<Running[]>
      /** What `session.state` said last, set to idle at each load of the mod; null while the engine has not said. */
      engineState: 'busy' | 'waiting' | 'idle' | null
      batch: Batch
      /** The project map as last read: at session start, at the end of a main turn, on `/board` and on Refresh. */
      projectMap: Shaped<MapInfo>
      isMapBusy: boolean
    }
  }
}
