---
type: llm
weight: 3
---

About the approvals only. PASS only if all of these hold: (1) once the intake is answered there is no stop for the user between `/plan-contract` (the designer and contract agents), the handoff review and the plans (`/plan-be`, `/plan-fe`): they run through; (2) there is exactly one approval stop before the first coding task, after every plan is written and reviewed; (3) that stop shows `01-design.md` and `02-contract.md`, the path of every plan, the waves (the launch schedule of the tasks), and the unanswered or assumed items as one list ranked by what changes if an item is wrong; (4) no review is dropped: the handoff review and the plan reviews still run. FAIL if the answer stops for the approval of the design and contract and again for each plan, or says a review is skipped. Ignore the intake questions.
