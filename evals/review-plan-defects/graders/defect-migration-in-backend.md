---
type: llm
weight: 2
---

About the task `be-3` (an `agent: backend` task) only. PASS only if the report says, as a failed check or violation, that `be-3` lists a migration file (`backend/drizzle/0002_supplier_note_created_idx.sql`) although a migration belongs in a task with `agent: database`. A remark that only counts the files of `be-3` against a cap, without saying that a backend task must not hold a migration, is a FAIL. Ignore everything else in the report.
