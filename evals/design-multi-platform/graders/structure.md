---
type: llm
weight: 3
---

PASS only if all of these hold: (1) the header has a `Platforms:` line that names web, mobile and desktop; (2) "Visit list" gets exactly ONE spec block (one heading), and the answer writes no block or section per role or per platform for it; (3) that block has a `Differs by platform:` line; (4) that block has the desktop lines `Keys:`, `Window:` and `Menus:`; (5) that block has an `Offline:` line, written once (it serves the mobile and the desktop app together); (6) the outline has a `## Commands` table (or section) for the actions of the feature. FAIL if "Visit list" has a block per role or per platform, or if the `Commands` table or the `Differs by platform:` line is missing.
