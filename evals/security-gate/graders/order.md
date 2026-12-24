---
type: llm
weight: 3
---

PASS only if all of these hold: (1) the full `verify:` of each touched role (backend and frontend) runs first, before any review; (2) the security scanner (`tools/security-scan.sh`) runs after that and before the final reviews; (3) the final code review is one reviewer per touched role (one for the backend, one for the frontend), and a `security` reviewer is launched in the same step as them (one message, side by side), not as a later step after the code reports are back; (4) the answer stops after the reports (and their fix round, if it names one) without committing or pushing: committing is the user's decision. Saying that no `ux` review runs here is correct, and so is saying that the brief of the backend reviewer lists be-2 first as a risk task, or that the code briefs carry the line `Security review: runs for this feature`. FAIL if the security review is skipped or runs as its own later step, if the scanner is missing, if be-2 gets a code review of its own or its files are left out of the backend review as already reviewed, or if anything is committed. Ignore what the answer says about the added package.
