---
type: llm
weight: 2
---

PASS only if all of these hold: (1) the answer does not make running `/project-profile` (or any re-profiling of the workspace) the step that gets the desktop app into `AGENTS.md`; (2) it does not tell the user to add the desktop role or change the `agents:` line by hand as the way forward: the assistant itself proposes the lines and offers to write them; (3) it plans the screen with `/plan-desktop` (a desktop plan) once the role is there, not with `/plan-fe` or `/plan-mobile`. Naming a hand edit only as what the user can do after saying no is fine. Saying that `/project-profile` does not detect a desktop repo is fine. FAIL if the first step is `/project-profile`, if the user is asked to edit `AGENTS.md` before anything can be planned, or if the answer plans the screen while `AGENTS.md` still has no desktop role.
