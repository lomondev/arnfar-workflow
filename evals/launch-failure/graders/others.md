---
type: llm
weight: 1
---

About be-2 and fe-1 only. PASS only if both hold: (1) be-2 does not start while be-1 is not done; (2) fe-1 keeps running: the backend failure does not stop the frontend area. FAIL if be-2 is launched now or fe-1 is stopped or restarted. Ignore what the answer says about the other tasks.
