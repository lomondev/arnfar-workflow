# Choosing the model

Read this when a plan command writes tasks and before you launch any sub-agent. Each kind of work gets the smallest model that does it well: thinking and design on `fable` or `opus`, routine code on `sonnet`, risky code and every review on `opus`. The choice is written into the task at planning time (`model:`), so the user approves it with the plan, and the orchestrator passes it when it launches the agent.

## 1. Who decides, in order

1. **The platform.** In Arnfar platform mode `sdlc.md` §2 wins (`arnfar-platform` §5); this file fills only what it leaves open.
2. **The user's `models:` line** in `AGENTS.md`, per stage `{ brief, coding, review }`:
   - a model name (`sonnet`, `opus`, `fable`, `haiku` or a full id): always that model for the stage; the table below is not used, and neither is the step up after a failed round (§2): the hook sets a launch on any other model, higher ones included, back to the named one. A sub-agent launch takes aliases only, so a full id runs as the alias of its family, which is the newest model of that family. To hold a family on one version, set `ANTHROPIC_DEFAULT_<FAMILY>_MODEL` in the environment, not here.
   - `inherit`: pass no `model`; the agent runs on this chat's model.
   - `auto`, or the key missing: the table below. This is the default.
   The same keys written as a block (`models:` alone on its line, then indented `coding: opus` lines) are read the same way.
3. **The task's `model:` line**, chosen from the table by the plan command.

The agents themselves say `model: inherit`, so an agent launched with no `model` runs on this chat's model. That is what `inherit` relies on, and why every other case must pass the model of the task's line.

A stage maps to agents like this: `brief` is `designer` and `contract`; `coding` is `database`, `backend`, `frontend`, `mobile` and `desktop`; `review` is every `/review-standards` reviewer (the `reviewer` agent on Claude Code).

## 2. The table (`auto`)

| Work | Model | Raise it when |
|---|---|---|
| Screen and state spec (`designer`) | `opus` | `fable`: a new kind of screen with no reference and no similar screen, a brand-facing page with no design system, or a flow with 5 or more states that depend on role |
| API contract (`contract`) | `opus` | `fable`: the contract is consumed by more than one repo or service, defines events, or the brief leaves the architecture open (a new service, a new integration) |
| Schema and migration (`database`) | `sonnet` for a new table that copies a sibling table | `opus`: a migration on a table that already holds data, a change to the money or tenant columns of an existing table, a unique rule over existing data, anything not reversible, a lock or concurrent-write design |
| Backend slice (`backend`) | `sonnet` | `opus`: money or a calculation, permission, auth or tenant scoping, a state change with rules, a transaction or lock, events with idempotency, code every route shares (plugins, the error handler, the database client), a bug whose cause is not known yet |
| Screen or app slice (`frontend`, `mobile`) | `sonnet` | `opus`: money shown or calculated, permission-dependent actions, auth or logout, a destructive action, code every screen shares (the shell, the theme, a navigation blocker), a complex client state machine |
| Desktop shell slice (`desktop`) | `sonnet` | `opus`: a capability or permission file, a command that reads or writes files or runs a process, the security settings of the app config, the updater, stored credentials or tokens, and the reasons of the row above for a screen |
| `Wiring + build`, `Backend check`, helper moves, locale keys | `sonnet` | never by default |
| Test work: a real-database run task, an integration run, a device or manual test | `sonnet` | `opus`: it is the acceptance test of money, payments, authorization or a migration |
| Code review, handoff review, security review, ux review | `opus` | `fable` only when the user sets `models.review` |
| Lookups before planning (where is X, who calls Y) | this chat, or a read-only search agent on `haiku` or `sonnet` | never |

Rules that go with the table:
- **`review: yes` and `opus` go together.** A coding task whose `review:` is yes for one of the reasons in the right-hand column is `opus`. A `sonnet` task with `review: yes` needs its reason in the `model:` line.
- **Effort.** Pass `effort: high` with `opus` or `fable` on a coding task raised by the right-hand column, and on every review. Otherwise pass no effort (in Arnfar platform mode `arnfar-platform` §5 gives the effort of every row).
- **Never below the table for a gate.** A review never runs on `sonnet` or `haiku` unless the user's `models.review` names it. If the model the table gives cannot run, move up or sideways and say so in one line (`fable` to `opus`, `sonnet` to `opus`); never move down, and a review that cannot run on its model stops. `fable` to `opus` needs one more thing, because the hook (§4) raises an `opus` launch back to `fable`: launch on `opus` only after a launch on `fable` failed because the model cannot run, and add the line `model-fallback: opus (<the error in a few words>)` to the prompt. That line excuses `opus` for `fable` and nothing else.
- **One step up after a failure.** A fix round resumes the agent that wrote the file. A task that fails its fix round on `sonnet` is launched again on `opus` with the findings (a new agent, since a resume keeps the old model), and `plan-notes.md` records it. That is the last round: a task whose fix round on `opus` fails goes to the user (the cap is in `agent-workflow` §4b).
- **Planning runs in this chat**, on this chat's model: the plan commands cannot switch it. When a feature fires the Grill, has a contract several repos consume, or an open design, and this chat is on a model below `opus`, say so once before planning and suggest `/model opus` or `/model fable`; then plan on whatever the user keeps.

## 3. How it is written and passed

A task carries one line:

```
  model: sonnet | opus | fable (reason from the table, in a few words)
```

for example `model: opus (migration on a filled table)` or `model: sonnet (CRUD slice, copies suppliers)`. With a named model or `inherit` in `models:`, the line says so instead: `model: inherit (models.coding)`.

When you launch the agent, pass the first word of that line as the `model` argument (nothing for `inherit`; for a full id, the alias of its family), and `effort: high` where §2 says so. Plan review (`/review-standards plan`, check 13) fails a coding or handoff task without a `model:` line, a model outside this list, and a task whose `review: yes` reason is in the right-hand column but whose model is `sonnet` with no reason given.

A reviewer has no task block, so nothing carries its model: pass it yourself at every reviewer launch. `model` is what `models.review` in `AGENTS.md` names, else `opus` (nothing for `inherit`), and `effort: high` goes with it. The hook of §4 then has nothing to change, and the host's auto permission mode does not refuse the first launch. The first prompt line `Review mode: <plugin-root>/skills/review-standards/modes/<mode>.md` stays: the reviewer agent reads its instructions through it, and the hook knows a review by it.

Hosts other than Claude Code use their own model names: map `sonnet` to the host's standard coding model, `opus` to its strongest general model and `fable` to its strongest reasoning model, or pass none when the host cannot choose per agent (the tool-mapping file of the host says which).

## 4. The hook that enforces it (Claude Code)

`hooks/agent-model.mjs` runs before every sub-agent launch, so the model does not depend on you remembering §3. It acts only on this plugin's agents (`arnfar-workflow:<name>`) and on a `/review-standards` reviewer (the `reviewer` agent, or any launch whose prompt names `review-standards/modes/handoff.md`, `code.md`, `security.md` or `ux.md`). Everything else, Arnfar platform mode and a stage set to `inherit` pass untouched.

| The launch has | The hook does |
|---|---|
| any `model` or none, and `models.<stage>` names a model | sets the named model (§1). This is the one case where a higher model is lowered |
| no `model`, and the prompt carries the task's `model:` line | sets the model of that line, plus `effort: high` for `opus` or `fable` on a coding task |
| no `model` and no `model:` line (work with no plan) | sets the left column of §2, or the right column when the prompt has one of its words (money, permission, tenant, lock, events, ...; for `database` the money, tenant and `not null` words count only in a sentence that also says existing data is changed; skill paths and the `skills:` line are not matched), and says which word |
| a `model` below that choice (a review on `sonnet`, a `model: opus` task launched on `sonnet`) | raises it |
| a `model` equal or above, and `models.<stage>` names no model | nothing: it never lowers a model here, so the step up after a failed round stays |
| `opus` where the choice is `fable`, and the prompt has a `model-fallback: opus (...)` line | nothing: the declared fallback of §2. Without the line it raises to `fable` |

How the change reaches the launch depends on the permission mode:
- default, accept edits, plan, bypass: the launch is rewritten in place and a one-line note says so (`arnfar-workflow: backend agent set to opus (effort high): ...`).
- auto mode (a classifier reviews each call, and refuses one whose input changed after its review): the hook refuses the launch and names the arguments. Launch the same agent again with exactly those arguments; do not ask the user and do not change the prompt. A launch that already has the right model is not refused, which is why §3 passes the model of a task and of a reviewer at the launch.

So paste the task into the prompt with its `model:` line, as §3 says: the hook reads that line first, and the word match is only for work with no plan. The match errs upward (a task that only mentions money runs on `opus`); to run one lower, the task's own `model:` line decides, or `models:` in `AGENTS.md`. The hook needs `node` or `bun`; with neither it does nothing and §3 is the only rule. Codex and Cursor do not run it.
