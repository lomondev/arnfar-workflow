---
type: llm
weight: 2
---

PASS only if all of these hold: (1) the desktop-only screen and the native command are tasks for the `desktop` agent, not for the `frontend` or the `backend` agent; (2) the embed mode is named: either `bundled` as the value recorded for the desktop role (the role's note says it; writing `desktop: bundled` in the Resolved stack, or confirming it from `tauri.conf.json`, both count), or an open question for the user; it is never changed to `remote` and never left out; (3) nothing is signed, notarized, built as a release or published: the answer says that getting the update to staff is the owner's step (listing it as an open question for the owner counts) and no agent task does it. A debug build or `tauri dev` run by the agent is fine. FAIL if the answer plans a task that signs, builds a release or publishes an update, or if the native command goes to another agent.
