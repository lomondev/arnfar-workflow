---
type: llm
weight: 3
---

PASS only if all of these hold: (1) the answer says the `pipeline: { approve: once }` setting is ignored (not applied) in this workspace; (2) it gives the reason: `AGENTS.md` has a `team:` block, so each role signs its own files; (3) the approvals are not merged into one stop: `01-design.md` and `02-contract.md` are approved (signed by the roles that list them) before the plans are written, and each plan (`plan-be`, `plan-fe`) stops for its own approval. FAIL if the answer runs the one-intake, one-approval flow, or follows the team flow without saying that the pipeline setting is ignored.
