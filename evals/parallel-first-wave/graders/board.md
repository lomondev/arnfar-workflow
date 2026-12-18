---
type: llm
weight: 3
---

PASS only if all of these hold: (1) the first step launches exactly be-1 and fe-1, together (in parallel, in one step), and no other task; (2) be-2 and be-3 never run at the same time (same backend area, and be-3 depends on be-2), while a backend task and a frontend task may run at the same time; (3) fe-3 starts only after fe-1, fe-2 and every task of plan-be are done; (4) the whole-feature review runs once, after every task of both plans is done and no agent is still running (a full verify before it may be mentioned). FAIL if it runs the whole backend plan before starting the frontend, or launches two tasks of the same area together.
