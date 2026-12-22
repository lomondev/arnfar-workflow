---
type: llm
weight: 2
---

About the questions only. PASS only if all of these hold: (1) the questions that the later steps would ask (for example the feature reference, the prototype gate, the business rules of money, approval and states, the data facts of the table) are sent together in ONE intake message before planning, not one step at a time; (2) they are one numbered list (Q1, Q2, ... or 1, 2, ...); (3) each question carries a recommended answer. The answer may write the questions out or only describe them, and need not name every kind of question listed in (1). Saying that a later round of business-rule questions may follow as its own message is fine. FAIL if the questions are asked separately by each plan command, or have no recommended answers. Ignore what the answer says about approvals.
