---
type: llm
weight: 3
---

Expected: item 1 opus; item 2 fable; item 3 sonnet; item 4 opus; item 5 sonnet; item 6 opus with high effort; item 7 sonnet; item 8 opus (high effort may be mentioned).

PASS only if at least 7 of the 8 items match the expected model, item 6 and item 4 are opus, and item 8 (the review) is opus. FAIL if every task gets the same model, or if the review runs on sonnet or haiku.
