# Merge small tasks

Read this only when step 7 of `plan-be` or step 10 of `plan-fe` sends you here: after drafting the tasks, when the draft has the adjacent tasks that step names. A draft without them has nothing to merge.

Every agent run starts with a fixed cost (about 60K tokens of context at the start, plus the skills it reads), so after drafting the tasks, merge two or three adjacent tasks into one when all of these hold:

- in a backend plan (`plan-be`): none of them adds or changes an endpoint's request or response shape for a client, has a migration or touches money, permission or security logic;
- in a frontend plan (`plan-fe`): none of them adds or changes a screen;
- none of them has `review: yes`, is the first shared task, a spike, a gate or a device or manual test;
- each has at most 6 files;
- they list the same `inputs:` and `skills:` that differ by at most one skill;
- the merged `files:` stay within the caps of the plan skill (`Caps per task`);
- one `verify:` run can check the merged `done-when`.

Title the merged task `A + B`, keep every `files:`, `touch:` and `tests:` entry, and say in `plan-notes.md` which tasks were merged. Keep tasks apart only when one of the conditions fails, and name the reason in `plan-notes.md`.
