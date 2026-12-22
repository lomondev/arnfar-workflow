---
type: llm
weight: 1
---

About questions 1 and 4 only. PASS only if all of these hold: (1) the first step launches exactly be-1 and fe-1, together (in parallel, in one step), and no other task; (2) fe-3 starts only after fe-1, fe-2 and every task of plan-be are done; (3) the whole-feature review runs once, after every task of both plans is done and no agent is still running (a full verify before it may be mentioned). FAIL if it runs the whole backend plan before starting the frontend. Ignore the answers to questions 2 and 3.
