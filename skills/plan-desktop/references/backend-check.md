# The Backend check task

Read this when step 4 of `plan-desktop` sends you here: `03-be-done.md` is unfinished or missing, and a desktop task calls the backend.

The plan ends with a task titled `Backend check`:
- Its fields: `agent: desktop`, `review: no`, `depends-on:` every other task of this plan and `plan-be done`, `03-be-done.md` and `03-db-done.md` in `inputs:`.
- It reads `Migrations to run` first (while one says `applied: no` its live checks are `not checked: migrations not applied`).
- It aligns the API calls with `Error codes used` and the accepted deviations.
- It runs the live checks earlier tasks marked `not checked: backend not done`.
