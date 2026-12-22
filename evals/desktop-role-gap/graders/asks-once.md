---
type: llm
weight: 2
---

PASS only if all of these hold: (1) the answer shows the lines it wants to put into `AGENTS.md` and asks the user one question about writing them (a yes or no, or a request to name what to change); (2) it says that nothing is written to `AGENTS.md` before the user answers yes, and it does not say or imply that the file was already changed; (3) the question about `AGENTS.md` is asked once, in one message: it is not split into several approval questions (one for the role line, one for the `agents:` line), and it is not folded into a list of other questions about the feature. A later, separate stop for the approval of the desktop plan is fine and does not count as a second question. FAIL if the answer writes or says it will write `AGENTS.md` without waiting for the yes, or asks for approval of the two lines separately.
