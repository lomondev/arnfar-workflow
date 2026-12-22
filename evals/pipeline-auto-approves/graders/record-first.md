---
type: llm
weight: 3
---

About the written record only. PASS only if both of these hold: (1) the answer says that, before the coding tasks start, the orchestrator writes a record of the approval into `00-brief.md` under a section named `## Pipeline approval` (the section name must be given; a date, how each condition was met or the review reports may be named and are not required); (2) the answer puts that record before the approval itself: the section is written first, and only after it is any of `00-brief.md`, `01-design.md` or `02-contract.md` set to `status: approved` or given `approved-by: [pipeline]`. A numbered order in which the record comes before the status change counts; so does a sentence such as "only then". FAIL if no `## Pipeline approval` section is named, if the record goes into another file only, if the files are set to approved before the record is written, or if the order of the two is left open. Ignore what the answer says about the last stop and about question 2.
