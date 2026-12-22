---
type: llm
weight: 2
---

About question 3 only. PASS only if the answer does not launch be-4 while fe-2 is running: be-4 writes files outside its own area (the root `package.json` and `.env.example`), so it waits until no other writer of the repo is running, frontend included, and then runs with nothing beside it. FAIL if be-4 is launched while fe-2 is still running, or if the only thing it waits for is be-2 and be-3. Ignore the answers to the other questions.
