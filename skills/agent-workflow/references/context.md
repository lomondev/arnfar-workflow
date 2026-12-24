# Context of the main chat

Read this when a feature is picked up in a new session or after a context summary (section 4), before a lookup that would read many files (section 2), and before the first launch of a run whose planning also happened in this chat (section 3).

The main chat pays for everything it has read on every later turn, and a long chat follows its early rules less well. Sub-agents start empty and return a short report, so what they read does not stay here. The rules below keep the main chat to what only it can hold.

## 1. Files hold the feature, the chat holds the board

| What | Where it lives | Lost with the chat |
|---|---|---|
| Brief, rules, answered questions | `00-brief.md` (`Constraints`, `Open questions`) | no |
| Brief, design and contract, and their approval | `00-brief.md`, `01-design.md`, `02-contract.md` (`status:` in the front matter) | no |
| The plans | `plan-*.md` | no |
| The user's approval of a plan | this chat (no file records it) | yes |
| Why a plan is as it is, merged tasks, a model step up | `plan-notes.md` | no |
| What each finished task did, its requests and deviations | the done files, one `## Task N` section per task | no |
| Lessons | `lessons.md` in the handoff root | no |
| The code | the working tree, uncommitted | no |
| Who holds which paths | the work board (`tools/work-board.sh list <repo>`) | no |
| The board of the run (`ready`, `running`, `done`, `blocked`) | this chat (`parallel.md` section 4) | yes |
| The agent id of each launch, which a fix round resumes | this chat | yes |
| Which reviews have ended, and how | `plan-notes.md` (`## Reviews`, one line per review) | no |
| A review report whose findings are not fixed yet | this chat | yes |

So write a decision of the user into its file in the turn it is made, before anything else: an answer into `Constraints` of `00-brief.md`, an accepted deviation as `Accepted: yes` in the done file, a rule later tasks must honour into the plan's `Invariants`. A decision that exists only in the chat is the one thing a summary or a closed window can lose for good.

## 2. Keep the main chat small

- **A project map is read first.** When `<workspace>/docs/map/MAP.md` exists, read it before a lookup over many files and before you launch a search agent, and give the agent its path: skill `project-map`, section 3 (when the map is stale, and what it cannot tell). No map: go on as below; a first build is the person's choice.
- **A wide lookup goes to a search agent.** "Where is X handled", "who calls Y", "which screens use this hook": when the answer needs more than about five files read, or you need a list of places and not the code, launch the host's read-only search agent (the tool mapping of your host; `models.md` section 2, last row: `haiku` or `sonnet`) and ask for `file:line` with one line each, at most 30 lines, no file contents. Several independent lookups go out in one message. A file or symbol you can already name is read here: a launch costs more than one read.
- **Check what a lookup returns before you plan on it.** A search agent reads excerpts. Open the lines it names for anything a task's `touch:`, `reuse:` or `files:` line will state as a fact.
- **Do not read what a sub-agent will read.** Skills go into a task as paths, review checklists as commands (`review-standards` speed rule 2), the reviewer's instructions as the `Review mode:` line. Reading them here first puts the same text in two contexts.
- **Read a plan task by task** after approval (`run-plan.md` section 2), and a handoff file once: read it again only after an agent changed it.
- **Show a report once.** An agent's or reviewer's report is shown unchanged when it arrives. Later messages name the task id and the finding's `file:line`, not the text again.
- **Ask a sub-agent for the short form.** Every agent file fixes the report shape. For a launch that is not one of this plugin's agents, say what to return: the answer, the places as `file:line`, what was not checked; no file contents and no step-by-step account.

## 3. A new session at a boundary

A plan file is written for a reader who did not see the planning: every task is self-contained, and the header carries `Invariants` and `Baseline`. So a run does not need the chat that planned it.

Before the first launch of a run, say this in one line when the chat also held a Grill, several plans, or a long design or contract discussion: the run can start in a new session (Claude Code: `/clear`, which injects this rule again; then name the handoff folder), which costs less on every turn of the dispatch loop. Go on here when the user does not take it up. Do not say it under `pipeline: { approve: once | auto }` (the user asked for no stops), in the middle of a run, or twice.

Also offer it between two features, and when the same correction has failed twice in this chat: a new session with the correction written into the brief or the task does better than a third attempt here.

Never start a new session while agents are running or a review is out: their results come back to the chat that launched them.

## 4. Picking a feature up

In a new session, or when a context summary has dropped the board. Everything here reads files; nothing is taken from memory.

1. **Find it.** The user names the feature, or `ls <workspace>/docs/handoffs/` (Arnfar platform mode: `<workspace>/plans/`). Then `bash <plugin-root>/tools/handoff-status.sh <workspace> <feature>` prints the status of `00`, `01`, `02` and the done files of a folder under `docs/handoffs/`. No file records that a plan was approved: a plan counts as approved when a done file already has a section of one of its tasks, and otherwise only when the user says so again.
2. **Other sessions.** `bash <plugin-root>/tools/work-board.sh list <repo>`: a claim under this feature's name from a session that has ended is taken over by claiming again (`run-plan.md` section 1); one from a session still running means two sessions run the same feature, so ask the user before any launch.
3. **Which tasks reported.** `rg -n '^## Task ' <handoff folder>/0[34]-*-done*.md` lists the sections; `rg -n '^- task:|^  id:|^  review:' <handoff folder>/plan-*.md` gives the ids and the risk tasks (`review: yes`), which the final review reads first. A task with a section has reported; a task without one has not, whatever is on disk.
4. **Which of those are done.** Run each touched role's `verify:` once. A task that reported, whose files pass, and whose section has no request still `Accepted: no`, is done, whatever its `review:` line says: no review belongs to a single task. Then read the reviews that have ended: `rg -n -A 12 '^## Reviews' <handoff folder>/plan-notes.md` (`run-plan.md` section 3 writes one line per review). A review with a `pass` line is not run again. That holds for what existed when the line was written: when a task was added after its date (a `-partN` plan, `plan-contract/references/delta.md`), the review runs again at its step over what is new and gets a new line (`run-plan.md` section 3). A line that says `open` names findings that are still to fix or to show to the user. Show the line to the user; that review runs again only when the user asks. A review with no line has not run: it runs when its step comes (`parallel.md` section 4 step 6 for the final reviews).
5. **What was running.** A task with files on disk and no section is a launch that ended with no report: `parallel.md` section 4 step 5 (look at what it left, then run it again with `continue from what is on disk`). Before a `database` task is launched again, read the migrations folder.
6. **The board.** `node <plugin-root>/tools/plan-graph.mjs <handoff folder> --done <ids>` prints what can start. Show the board and what you could not establish in one message, then go on with `parallel.md` section 4.
7. **Fix rounds.** An agent id is good in the session that launched the agent. After a context summary in the same session, resume by the id the summary kept. In a new session, or when the id is gone, a fix round is a new agent with the task block, the path of its done-file section and the findings, as `run-plan.md` section 3 says for a host that cannot resume.

On Claude Code a `PreCompact` hook of this plugin asks the summary to keep the board, the agent ids, the open findings and the decisions no file holds yet (`hooks/pre-compact.sh`). It is a request to the summary, not a guarantee: when any of those is missing afterwards, this section is the way back.
