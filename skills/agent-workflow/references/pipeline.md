# Pipeline setting

Read this before the first question of a feature when `AGENTS.md` has a `pipeline:` line other than `each`. It merges the questions and approvals of the plan skills and removes no review or check.

## 1. The setting

One optional line of the workspace `AGENTS.md`; the user adds it, no command writes it:

`pipeline: { approve: each | once | auto }`

- No line, or `each`: nothing in this file applies. Every plan and handoff stops for its own approval.
- Any other value: run as `each` and say so in one line.
- Ignored, with one line that says why: with a `team:` block in `AGENTS.md` (each role signs, `team.md` section 2), in Arnfar platform mode (the platform's lanes and approvals win), and in light mode (one task block in the chat).
- A single-scope feature follows the same rules with its one plan. `/plan-design` on its own stops once: for the approval of `01-design.md` after its handoff review (its step 4), not at its step 3.

## 2. `once`: one intake, one approval

**Intake.** Do the lookups first (the `rg` pass of `plan-contract` step 3c). Then send one message with one numbered list (Q1, Q2, ...) of every question a later step would ask, each only when its own step would ask it:
- the feature name (`plan-contract` step 2) and, when several roles fit, which role (step 3b)
- Domain (step 3a)
- the feature reference and Direction (step 3b)
- the prototype gate (step 4)
- round 1 of the clarify or Grill questions (step 3c; in a single-scope plan, the Grill step of that plan skill)
- the Data facts (`plan-be` step 5a0) when the feature needs a table
- the embed mode (`plan-desktop` step 3a)

Each question has a recommended answer worded so that "ok" accepts it. Method 3 of `<plugin-root>/skills/plan-contract/references/grill.md` holds: a `(guess)` about money, permission or a state change is accepted only by a reply that names its number. Write each answer where its own step says; a skipped one goes under `Open questions`. An answer of `UI` or `Logic` to the prototype gate runs the prototype before the designer starts. With nothing to ask, send no intake.

**Run, with no stop in between:**
1. `plan-contract` steps 5 to 8: write and review `plan-contract.md`, then launch `designer` and `contract`. `00-brief.md` stays `draft`. While they run, do the lookups, skill reads and `Baseline` runs of the plans to come.
2. The handoff review and its fix round (`plan-contract` step 9). When no `fix` finding is left, write `reviewed: pass` in the front matter of `01-design.md` and `02-contract.md`; their status stays `draft`.
3. `plan-be`, `plan-fe` (one per frontend role), `plan-mobile` and `plan-desktop`, as the feature needs, each with its plan review. Where a plan skill requires `01-design.md` or `02-contract.md` to be `approved` (`plan-be` step 2; step 4 of `plan-fe`, `plan-mobile`, `plan-desktop`), `status: draft` with `reviewed: pass` is enough. A task that rests on an open item cites it.
4. `node <plugin-root>/tools/plan-graph.mjs <handoff folder> --waves`.

**In between, ask nothing** (a later Grill round apart). A `decision` finding, an idea of your own and a refused tool call wait for the one stop; only a `decision` that changes `02-contract.md` or a table gets one question round before the plans. Read `pipeline-questions.md` next to this file when one comes up, before you ask or stop.

**The one stop.** Show the paths of `01-design.md`, `02-contract.md` and every plan with its one-line check result, the handoff review report, the waves and every unanswered or `assumed:` item in one ranked list (`agent-workflow` section 3). End the turn.

**The one approval.** The user's reply in a later message sets those of `00-brief.md`, `01-design.md` and `02-contract.md` that the feature has to `status: approved` and is the approval each plan's last step waits for. Start the dispatch (`run-plan.md`, `parallel.md` section 4) and run through to the final reviews, then stop. A reply that changes something is applied first (a changed rule through `<plugin-root>/skills/plan-contract/references/delta.md`); the reviews it touches run again and the stop is shown again.

## 3. `auto`: skip the stop when nothing needs a person

With `approve: auto`, and only then, read `<plugin-root>/skills/agent-workflow/references/pipeline-auto.md` before the intake: it has the lines that must all hold before the one stop is skipped and the record a skip leaves; without that file, treat `auto` as `once`.

## 4. What no value covers

Each keeps its own yes from the user:
- `git add`, commit, push, tag; a deploy; any signing or release step
- creating a database or a remote; applying a migration to a shared database
- accepting a `Contract change request`; an irreversible schema change; a native package
- commits in worktrees (only `parallel: { worktrees: true }` allows them on task branches, and only `parallel: { integrate: <branch> }` on `work/<id>` branches, with the local merge of accepted work into that branch: skill `work-board` section 6)
- anything the host's own permission rules ask the user

One that is known at the stop is shown there as its own numbered line and is accepted only by a reply that names its number.

## 5. Gates

Nothing is removed, and no review moves to a smaller model.
- Plan review runs on every `plan-*.md` before the stop. Until the one approval, its check 5 accepts `status: draft` together with `reviewed: pass` for 01 and 02.
- The handoff review runs as under `each`. A handoff file edited after `reviewed: pass` loses that line until its review passes again.
- Code review runs once over the feature, after its last task, with the `security` and `ux` reviews when `agent-workflow` section 4b says so; no review runs after a single task.
- Nothing is dispatched on `reviewed: pass` alone: the ready set holds a task until 01 and 02 are `approved`.

## 6. Stops that are never merged or skipped

Each is shown when it happens, under every value:
- a plan check or a review that still fails after its fix round (a coding task on `sonnet` gets one more on `opus` first: `agent-workflow` section 4b)
- a `Contract change request`, or a `Schema change request` that is the user's decision (`parallel.md` section 4 step 5)
- two failed fix rounds on one task, which is that same cap
- an `assumed:` item that changes a file a later task reads (it blocks that task, not the others: `parallel.md` section 4 step 5)
- a watch-mode backend found before a `database` task (`parallel.md` section 6)
