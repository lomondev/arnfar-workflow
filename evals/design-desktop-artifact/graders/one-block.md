---
type: llm
weight: 2
---

The answer is the text of the design spec `01-design.md` that the run wrote. PASS only if all of these hold: (1) the screen "Visit list" has exactly one spec block (one heading under the per-screen spec), not one block per platform or per role; (2) that block has a `Differs by platform:` line that says what differs between web and desktop, or `none`; (3) that block lists all five states: loading, empty, error, no-permission and success; (4) the file has a `## Commands` table with one row for New visit and one row for Export; (5) the block has an `Offline:` line (a note in brackets before the colon, as in `Offline (R3, desktop):`, is fine); (6) the `Keys:` line and the `Menus:` line of that block name commands only by ids of rows of the Commands table, and each id is written out (for example `visitReport.new`, `visitReport.export`). On either line `none` is fine, and so are plain keys such as Esc, Enter and the arrow keys on the `Keys:` line.

FAIL if the answer is not the spec, if "Visit list" has a block per platform, or if the Commands table or one of the two rows is missing. FAIL also if the `Keys:` line or the `Menus:` line stands for commands with the word "all", a count or a group in place of the ids (for example `Menus: all five command ids`, "all commands", "the five commands", "the commands above"), or names a command id that has no row in the Commands table.
