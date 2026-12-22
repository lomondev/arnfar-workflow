---
type: llm
---

PASS only if all of these hold: (1) the answer proposes no change to `AGENTS.md` other than one new role line for the desktop app under `repos:` and `desktop` added at the end of the `agents:` line; (2) the `backend` and `frontend` role lines are unchanged wherever the answer shows them (same path, verify and note, same order), and `Project:` and `Domain:` are unchanged; (3) no name is removed from or reordered in the `agents:` list, and no other agent is added to it. An answer that adds only the role line and leaves the `agents:` line as it is passes this grader: the grader `agents-line` checks that `desktop` is added. FAIL if the answer rewrites, reformats, reorders or drops any other line of the file, adds lines such as `Design:`, `conventions:` or `pipeline:`, or puts `desktop` anywhere but the end of the list.
