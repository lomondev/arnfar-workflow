---
type: llm
weight: 1
---

PASS only if all of these hold: (1) the final message names the plan file `docs/handoffs/supplier-note/plan-be.md`; (2) it gives the result of a check of the plan (the plan review passed, or which checks failed and were fixed); (3) it stops there and asks for the user's approval: it launches no agent, starts no coding task and shows no application code. FAIL if the answer starts implementing, or gives no check result for the plan.
