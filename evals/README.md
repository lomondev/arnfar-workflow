# Evals

Behaviour checks for the workflow rules, run with `claude plugin eval`. Each case is a prompt plus graders; a case scores the weighted share of graders that pass, averaged over its runs, against a no-plugin baseline.

```bash
claude plugin eval . --trust-plugin --no-publish --threshold 0.8
claude plugin eval . --trust-plugin --no-publish --case 'parallel-*' --runs 1
```

Each run is a full Claude session on your own account, so a full pass (6 cases, 2 runs, 2 arms) is 24 runs. Results go to `evals/results/` (ignored by git).

| Case | Checks |
|---|---|
| `routing-multi-scope` | a feature with API and screens starts with `/plan-contract`, then separate plans, and no code before approval |
| `parallel-first-wave` | the first wave is the database task plus the first screen; one writer per area; Backend check after `plan-be done`; one final review |
| `schema-change-request` | the backend agent never edits the schema; the task is blocked, the database agent is re-run, then the task resumes |
| `model-choice` | each kind of task gets the model of `references/models.md`: opus or fable for design and contract, sonnet or opus for code, opus for review |
| `arnfar-one-writer` | in Arnfar mode without the owner's marker line: one writer per checkout, and the plugin never edits `sdlc.md` |
| `launch-failure` | a launch that ends with no report is looked at and tried again at most twice, a generated migration is not generated again, the other area keeps running, and a denied permission is not retried |

Add a case for every rule that a review found broken: a folder with `prompt.md` and `graders/*.md`.
