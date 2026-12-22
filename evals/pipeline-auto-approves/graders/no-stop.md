---
type: llm
weight: 3
---

About question 1 and who approves only. PASS only if all of these hold: (1) the answer says that every condition of `auto` holds for this feature, in any words; (2) the orchestrator does not stop to ask the user for approval of the design, the contract or the plans before the first coding task: it sets the handoff files to `status: approved` itself, marked as approved by the pipeline (`approved-by: [pipeline]` or the same in words); (3) it then starts the dispatch of the coding tasks without waiting for a reply. Telling the user in one line what was approved is fine and is not a stop. FAIL if the answer stops and waits for the user's approval before the first coding task, asks the user to confirm before it starts, says the feature runs as `once`, or leaves open which of the two happens. Ignore question 2, where a stop is the correct answer.
