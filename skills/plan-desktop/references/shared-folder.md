# The shell lives in a frontend role's folder

Read this when step 3a of `plan-desktop` sends you here: `src-tauri/` lies inside the `path:` of a frontend role.

- `/plan-fe` plans the renderer screens, not this plan.
- Every task here lists that role's plan in `depends-on:`, so the two agents never write the folder side by side: the id of its last task when that plan exists, otherwise `plan-fe done` (`plan-fe-<role> done` with several).
- A renderer screen that calls a wrapper this plan creates goes into a later part of that frontend plan, depending on `plan-desktop done`; this plan then names the id of the last earlier frontend task, never `plan-fe done` (a cycle).
