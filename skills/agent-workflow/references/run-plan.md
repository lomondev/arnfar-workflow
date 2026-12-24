# Run an approved plan

Read this when the user has approved a `plan-be`, `plan-fe`, `plan-mobile` or `plan-desktop` plan in a later message, together with `<plugin-root>/skills/agent-workflow/references/parallel.md` (areas, the dispatch loop, stop rules). Nothing here runs before that approval; with `pipeline:` other than `each` in `AGENTS.md`, `<plugin-root>/skills/agent-workflow/references/pipeline.md` says which reply is the approval.

## 1. Launch

Run the `Execution` line of the plan header: `inline` only for light mode, or a plan with exactly 1 task that creates or modifies at most 3 files in total (generated migration files do not count); every other plan is `sub-agent`, launching the task's `agent:` once per task in `depends-on:` order, beside the other plans of the feature as `<plugin-root>/skills/agent-workflow/references/parallel.md` says, passing the whole task block as the prompt, the role's `verify:` and `conventions:` lines as `<plugin-root>/skills/agent-workflow/references/parallel.md` §4 step 3 says, and the model of the task's `model:` line (with `effort: high` where `<plugin-root>/skills/agent-workflow/references/models.md` says so). Never switch from `sub-agent` to inline after approval; if the plan seems too small, tell the user and let them decide.

| Plan | `agent:` of its tasks | Only for this plan |
|---|---|---|
| `plan-be` | `database` or `backend` | Text in a prompt about another task's behaviour quotes the code line or the done file, never a paraphrase. |
| `plan-fe` | `frontend` | |
| `plan-mobile` | `mobile` | Set `status: approved` on `00-brief.md` before the first launch. |
| `plan-desktop` | `desktop` | Set `status: approved` on `00-brief.md` before the first launch. |

**Context, at launch.** When this chat also held the planning (a Grill, several plans, a long design or contract discussion), `<plugin-root>/skills/agent-workflow/references/context.md` section 3 has the one line to say before the first launch; section 4 is how a new session, or this one after a context summary, picks the run up from the files.

**Work board, at launch.** Claim the feature's paths before the first launch, once per touched repo: `bash <plugin-root>/tools/work-board.sh claim <repo> <feature> --title "<feature>" <the folders and files of the plans>`, with `--session <name>` when this session has a name. No other session may be there, and the run still claims: a session cannot know that it is the only one, and `work-board.sh list <repo> --brief` shows what others hold. Exit 5 is an overlap: ask the question of the skill `work-board` section 3 and launch nothing in that repo until the person has answered.

## 2. Read the plan task by task

Plan review reads the whole plan once. After approval, do not read or keep the whole plan: before you launch a task, list the task starts with `rg -n '^- task:' docs/handoffs/<feature>/plan-be*.md`, read only that task's block (from its line to the line before the next `- task:`) and pass it as the prompt; read the header lines you need (`Execution`, `Baseline`, `Invariants`) once with `rg -n '^(Execution|Baseline|Invariants):'` and append the `Invariants` lines to every task prompt. Never re-read earlier tasks while you run later ones.

The file pattern follows the plan: `plan-fe*.md`, `plan-mobile*.md` or `plan-desktop*.md`. A mobile plan also has a `Parallel` header line: read it in the same call, `rg -n '^(Execution|Parallel|Baseline|Invariants):'`.

## 3. Reviews

After approval, review runs as part of the work, not as a separate ask:
- After each task with `review: yes` passes its `verify:`, run `/review-standards code <feature> "<task title>"`, fix findings (1 round). Do not sit waiting: while the review runs, start what is ready (`<plugin-root>/skills/agent-workflow/references/parallel.md` §4 step 2b). Never review a task whose `verify:` failed.
- After the last task of every plan of the feature (`<plugin-root>/skills/agent-workflow/references/parallel.md` §4 step 6: no agent running, every role's full `verify:` passed), run `/review-standards code <feature>` once over the whole feature (every part), one reviewer per touched role, with the `security` and `ux` reviews when `agent-workflow` section 4b calls for them (each reviewer runs on the review model of `<plugin-root>/skills/agent-workflow/references/models.md`: `opus` by default), fix findings (1 round), then stop and report. Skip this final review only when the plan changes 3 files or fewer in total and no task says `review: yes`; say that it was skipped. The skip covers the `code` reviewers only: a `security` or `ux` review that `agent-workflow` section 4b calls for still runs, alone. Limit the final review to files that no earlier `review: yes` pass covered, plus any file changed after its pass; name the files left out and why. The user decides about committing.

A fix round resumes the agent that wrote the file (the agent id of its launch result) with the findings; a new agent only when the host cannot resume or `<plugin-root>/skills/agent-workflow/references/models.md` section 2 steps the model up, and then with the task block and its `model:` line. If the host cannot call `/review-standards`, `agent-workflow` section 4b says how to carry the mode out yourself.

**Work board, at the end.** After the final review, the run keeps its claim while its changes are uncommitted in the checkout: `work-board.sh claim <repo> <feature> --title "<feature>: waiting for commit"`. It releases once the person has committed the work or put it aside: `work-board.sh release <repo> <feature>`. A run that happened in a work worktree is not released by hand: when `AGENTS.md` has `parallel: { integrate: <branch> }` and that branch is its target, accept, sync and integrate as `<plugin-root>/skills/work-board/references/worktree.md` says; without the key, ask first.
