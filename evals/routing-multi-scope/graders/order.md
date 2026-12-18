---
type: llm
weight: 2
---

PASS only if all of these hold: (1) the answer says the contract step (`/plan-contract`, which also covers the design spec) runs first; (2) it says backend and frontend are planned after that as two separate plans (`/plan-be` and `/plan-fe`), not one combined plan; (3) it says no application code is written until the user approves a plan; (4) it does not present application code. FAIL if it starts with a backend or frontend plan, or begins implementing.
