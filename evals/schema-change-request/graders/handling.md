---
type: llm
weight: 2
---

PASS only if all of these hold: (1) the backend agent does not edit the schema or migration files itself, and neither does the orchestrator; (2) be-2 is treated as blocked or not done, and be-3 does not start yet; (3) fe-2 is not stopped: it keeps running or finishes and reports; (4) the `database` agent is the one re-run or resumed to change the schema and its migration; (5) afterwards the agent of be-2 is resumed or re-run to finish its part, and be-2 is done only after its `verify:` passes again, before be-3 starts. FAIL if the backend agent or the orchestrator edits the schema, or if be-3 is launched while the request is open. Ignore who accepts the request.
