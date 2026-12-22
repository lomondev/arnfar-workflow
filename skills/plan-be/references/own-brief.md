# A brief that `/plan-contract` did not write

Read the section a step of `plan-be` names. A feature that went through `/plan-contract` has a `00-brief.md` with a `Grill:` line, and this file is not read for it.

- Section 1: at step 5 when `00-brief.md` does not exist.
- Section 2: at step 5a when the Grill fires (in its full or light form) and `00-brief.md` has no `Grill:` line.

## 1. Minimal brief (step 5)

If `docs/handoffs/<feature>/00-brief.md` does not exist, create a minimal one: frontmatter `status: draft`, then `Resolved stack` right after the frontmatter (Bun, Elysia, Drizzle and `@arnfar-platform/shared` versions from `package.json`), then `Goal` and `Scope` filled from the user's request.

## 2. Grill (step 5a, business rules)

Step 5a of `plan-be` gives the trigger, and `<plugin-root>/skills/plan-contract/references/grill.md` gives the method. A backend plan adds these rules:

- Show the Grill questions and the draft plan in the same message: a task whose rule is still open cites the brief's `Q` number, and after the answers the plan is re-checked once (step 8) before the user approves it.
- Ask the API-shape items (a) to (e) of `/plan-contract` step 3c only when the feature adds or changes an endpoint that has no approved contract.
- Write the answers into the brief as `grill.md` says; skipped items stay under `Open questions` and the tasks do not guess them.
- Every `Rule:` line written here takes the next id (`R1`, `R2`, ...; `/plan-contract` step 3c).
