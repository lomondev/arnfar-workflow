# Contract delta: a rule changes after the plans exist

Read this only when a business rule, endpoint or screen changes after `02-contract.md` was approved. Do not reopen the whole handoff.

With `pipeline: { approve: auto }` in `AGENTS.md`, read `<plugin-root>/skills/agent-workflow/references/pipeline-auto.md` section 3 before step 2: it says who gives the approvals of steps 3 and 5 after a later change.

1. Write the change under `Constraints` in `00-brief.md` as `Rule:` lines with the reason. When the brief's rules carry ids, each new line takes the next free id (`Rule: R<n> <text>`, as `grill.md` writes them; an id is never reused or renumbered), a rule it replaces keeps its line and id with `(replaced by R<n>)` added, and the tasks added in step 4 name the new ids in `covers:`. For money, permission or state the user confirms it in their own words (see `grill.md`).
2. Re-run `contract` with the change, then `designer` if a screen is affected, in that order and with the new text quoted in both prompts. Each edits only the endpoints or screens the change touches. Both files go back to `status: draft`.
3. Run `/review-standards handoff <feature>` and tell the reviewer which sections changed, so it checks those and their cross-checks only. The user approves both files again.
4. The existing `plan-be*.md` and `plan-fe*.md` keep their tasks and numbers. Add new tasks at the end, in the next parts if needed. A finished task the change re-opens becomes a new task; its `review:` value follows the list of its plan skill. Record each added task and its reason in `plan-notes.md`.
5. Run `/review-standards plan` on the added tasks only. The user approves the addition in a later message; agents run only after that. When the feature's final review already has a `pass` line, the added tasks get it again over the files they change (`agent-workflow/references/run-plan.md` section 3).
