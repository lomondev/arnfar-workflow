# A brief that `/plan-contract` did not write

Read the section a step of `plan-fe` names. A feature with UI that went through `/plan-contract` has a `00-brief.md` with a `Project type` block and a `Grill:` line, and this file is not read for it.

- Section 1: at step 8 when `00-brief.md` does not exist, and at step 3b (full flow) when it has no `Project type` block.
- Section 2: at step 8a when `00-brief.md` has no `Grill:` line.

## 1. The brief and its Project type block (steps 3b and 8)

**Minimal brief (step 8).** If `docs/handoffs/<feature>/00-brief.md` does not exist, create a minimal one: frontmatter `status: draft`, then `Resolved stack` right after the frontmatter, then `Goal` and `Scope` filled from the user's request.

**Project type (step 3b).** Fill it as `/plan-contract` step 3b describes (the frontend role and its `note:` from `repos:`; `design system` and `prototype` from the role's `design:` key in `repos:`, else the top-level `Design:` line of `AGENTS.md`, absolute and checked with `test -d`; ask the user once for the feature reference) and write it right after `Resolved stack` (create the brief as step 8 describes if it does not exist).

## 2. Grill (step 8a, screen rules)

The trigger and the method are those of `/plan-be` step 5a (`<plugin-root>/skills/plan-contract/references/grill.md`). Ask only about what the screen itself decides: the states it must show (loading, pending, empty, error, locked), what it hides or disables by role or status, values it calculates or totals it shows, limits it enforces before calling the API, and what the user sees when a step of a flow fails. Take the rules of the API from `02-contract.md`, the existing backend or the code and never ask the user for them; skip the API-shape items (a) to (e). Write the answers into the brief as `grill.md` says; skipped items stay under `Open questions` and the tasks do not guess them. When the brief's languages include Lao, write `Rule: Lao body text 16 px or more with line height 160%, tables included; a visible focus ring; text contrast at least 4.5:1 (default from ux-heuristics)` under `Constraints` without asking, so screen tasks build to an approved theme rule instead of reporting the same `Accepted: no` deviation on every screen. Every `Rule:` line written here, that one included, takes the next id (`/plan-contract` step 3c). When it does not fire, write `Grill: skipped` as the last line of `Constraints`.
