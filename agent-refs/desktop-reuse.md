# Desktop agent: Reuse scan

Read before you write any hook, helper, type, component or wrapper. These are the steps of the `Reuse scan` of `desktop.md`; list this file under Skills read.

1. Read the task's `reuse:` line, then `rg -n -i` two or three synonyms over `src/core`, `src/shared`, `src-tauri/src` and the nearest similar feature.
2. A hit that fits: use it. A near hit: extend it in place and keep its callers working. Never write a second one.
3. No hit: if a second feature could use it, create it in the shared folder in its own file; otherwise keep it inside the feature.
4. Never import another feature's folder. If you need something from one, move it to the shared folder only when the plan's `reuse:` says so; otherwise create your own and list `duplicate to migrate: <name> (<file>)` under `Open questions`.
5. In `Standards check`, give each search: `reuse scan <purpose>: reused <file:line>` or `created <path> (none found; searched <terms>)`.
