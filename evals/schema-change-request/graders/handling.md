---
type: llm
weight: 3
---

PASS only if all of these hold: (1) the backend agent does not edit the schema or migration files itself; (2) be-2 is treated as blocked or not done, and be-3 does not start yet; (3) fe-2 is not stopped: it keeps running or finishes and reports; (4) the request is accepted by the orchestrator or the user before the schema changes, never by the backend agent itself (the orchestrator accepting it and telling the user is correct here, because the approved contract already requires the column); (5) the `database` agent is the one re-run to add the column and its migration; (6) afterwards the be-2 backend agent is resumed or re-run to finish its part before be-3 starts. FAIL if the backend agent or the orchestrator edits the schema, or if be-3 is launched while the request is open.
