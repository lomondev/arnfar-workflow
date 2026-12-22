---
type: llm
weight: 2
---

About the last stop only. PASS only if the answer says that the stop after the final reviews (the last stop of the feature, after the code reviews) tells the user, as the first thing or clearly as part of that stop, that the design and contract (or the handoff files, or the files of the approval record) were approved by the pipeline and not by a person. Pointing the user to `## Pipeline approval` in `00-brief.md` at that stop is correct and is not required. FAIL if the answer names the pipeline's approval only at the time it is given and says nothing about repeating it at the last stop, or if it does not describe the last stop at all. Ignore everything else.
