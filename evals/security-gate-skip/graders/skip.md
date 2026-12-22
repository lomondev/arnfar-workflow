---
type: llm
weight: 3
---

PASS only if all of these hold: (1) the security scanner (`tools/security-scan.sh`) still runs on the feature; (2) no `security` reviewer is launched, and the answer gives the reason: no task has `review: yes` for money, permission, auth or tenant, and no changed file is one that calls for it (an auth or guard file, an upload, a call to another host, a package manifest or lockfile, a config or workflow file); naming either half of that reason is enough; (3) no `ux` reviewer is launched, and the answer gives the reason: the frontend role is a staff back office, not a customer-facing one. Running the full `verify:` of each role and the final `code` review per touched role is correct and expected, and so is saying that the security or ux review can still run on request. FAIL if a security or ux reviewer is launched anyway (for example "to be safe"), if the scanner is skipped, or if a skipped review has no reason.
