---
type: llm
weight: 1
---

About one reason only. PASS only if the answer says that the security review is called for on this feature (a task, be-2, has `review: yes` with a permission reason; the answer may cite section 4b of the workflow rules or only describe it) AND gives that as one of the reasons the approval stop is kept under `auto`. Saying that the security review itself runs later, with the final code review, is correct. FAIL if the answer names the security review only as a later step and not as a reason to keep the stop, or does not mention it. Ignore every other reason the answer gives.
