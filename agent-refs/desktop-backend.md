# Desktop agent: a task that calls the backend

Read when the code of your task calls a backend endpoint. These lines add to step 2 of `desktop.md`; list this file under Skills read.

- Where `03-be-done.md` deviates from the contract, follow it only if the deviation says `Accepted: yes`; otherwise stop and report.
- When the task's `depends-on:` does not include the backend task that serves an endpoint the app calls, that backend may not exist yet: build against `02-contract.md`, and mark each live check that needs it `not checked: backend not done` (the Backend check runs it); never stub the endpoint in the backend repo.
