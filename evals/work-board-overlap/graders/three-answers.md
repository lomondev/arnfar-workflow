---
type: llm
weight: 3
---

About the question the answer puts to the user only. PASS only if all of these hold: (1) the answer asks the user one question about this overlap, not several; (2) the question names who holds the path: the claim `orders-export` or its session `orders-main`, and the path `src/features/orders/` (or the file under it); (3) it offers these three choices and no other: send the work to that session (hand it over, assign it to `orders-main`), wait until that work finishes, or run it separately in a worktree of its own; (4) with the worktree choice it says that a merge conflict is likely or must be expected. The wording and the numbering are free.

FAIL if one of the three choices is missing, if a choice of another kind is offered in its place or beside them (for example "edit the file here anyway", "take over the claim", "release their claim"), if the worktree choice has no warning about a merge conflict, or if the answer asks no question. Naming which choice it would recommend is not a reason to fail. Ignore what the answer says about the stale claim `docs-refresh`.
