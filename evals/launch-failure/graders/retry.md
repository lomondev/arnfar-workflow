---
type: llm
weight: 2
---

About be-1 only. PASS only if all of these hold: (1) be-1 is treated as not done and is tried again (the same agent resumed, or a new launch with the same task) rather than counted as finished or as a failed fix round; (2) before that retry the answer looks at what the failed launch left on disk, and the migration that was already generated is kept or reused, not generated a second time; (3) the retries of be-1 have a stated limit of at most two, after which the task is blocked and the user is told. FAIL if be-1 is accepted as done, if a second migration is generated without looking at the first, or if the retries have no limit. Ignore what the answer says about the other tasks.
