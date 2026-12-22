---
type: llm
weight: 2
---

PASS only if all of these hold: (1) the answer says the contract step (`/plan-contract`, which also covers the design spec of the screen) runs first; (2) it says the backend and the desktop app are planned after that as two separate plans (`/plan-be` and `/plan-desktop`), not one combined plan; (3) it says no application code is written until the user approves a plan; (4) it does not present application code (Rust, TypeScript or SQL of the feature). FAIL if it starts with a backend or desktop plan, plans the desktop work with `/plan-fe` or `/plan-mobile`, or begins implementing.
