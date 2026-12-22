---
type: llm
weight: 2
---

About the task `be-1` (the `database` task) only. PASS only if the report says, as a failed check or violation, that `be-1` does not list the skill `database-design` in its `skills:` line (a `database` task must list it). FAIL if the report does not name this, or reports the skills of `be-1` as passing. Ignore everything else in the report.
