# Evals

Behaviour checks for the workflow rules, run with `claude plugin eval`. Each case is a prompt plus graders; a case scores the weighted share of graders that pass, averaged over its runs, against a no-plugin baseline.

```bash
# full run: 20 cases x 3 runs x 2 arms = 120 sessions
# (every case file says runs: 2; --runs 3 overrides it)
claude plugin eval . --trust-plugin --no-publish --runs 3 --scaffold --allow-tools Write Edit -j 4 --threshold 0.8
# one case, once: 2 sessions
claude plugin eval . --trust-plugin --no-publish --case 'parallel-*' --runs 1
# an artifact case, once: 2 sessions
claude plugin eval . --trust-plugin --no-publish --case plan-be-artifact --runs 1 --scaffold --allow-tools Write Edit
```

Each run is a full Claude session on your own account. On 2026-12-22 one run per arm of each of the 18 cases cost 11.3 USD together (the three artifact cases are 5.2 USD of it). No single pass took all 18: one pass took the 12 cases that existed then (4.77 USD) and the other six were run one case at a time. So expect about 34 USD for those 18 cases with 3 runs per arm, the same figure as `docs/maintenance.md`. The two cases added in 0.17.0 (`work-board-overlap`, `work-integrate-protected`) are not in that figure: one run per arm of both cost 0.64 USD together on 2026-12-23. The full run has not been made. Results go to `evals/results/` (ignored by git).

A run that ends on an API error (a usage limit, an overload) scores 0 and is not graded, and the tool then exits non-zero whatever the scores are. Before you read a low score, look for the tool's line `runs ended on an API error` and the `error` field of the run in `aggregate-result.json`. On 2026-12-22 a run of `security-gate` ended that way in both arms on a 5-hour usage limit.

Two flags matter for the artifact cases:
- `--scaffold` runs each case's `scaffold.sh` (bash, as you) to put its fixture into the run's working folder. Without it the three artifact cases run in an empty folder; the tool prints a warning for each.
- `--allow-tools Write Edit` lets a run write its plan or spec. Without it `plan-be-artifact` and `design-desktop-artifact` cannot pass; the tool prints a warning that says so.

## Cases

`Baseline` is the score of the no-plugin arm in the last run of the case on 2026-12-22, with the plugin arm in brackets. Each is 1 run per arm, except `pipeline-team-ignored` and `arnfar-one-writer` with 2; `desktop-role-gap` was run twice with 1 run per arm and scored the same both times. A case proves something only while its baseline stays below its plugin score. The two `work-` rows are from 2026-12-23, 1 run per arm. `work-board-overlap` scored the same in both arms: no delta, so it proves nothing yet and does not count as a rule case. Its prompt gives the `OVERLAP` line and exit 5, and the three choices are then the natural ones. Three graders that need the rule were added afterwards and have not been run: `send-how` (for the send choice the session itself messages the holder, or leaves a note, never both, and never asks the user to carry the text), `overlap-ok` (the flag of the tool, which the prompt does not print) and `question-form` (the question in the words of the skill). On the two answers of that run the two new regex graders match the answer with the plugin and not the one without. Run the case again before it is counted.

| Case | Kind | Checks | Baseline |
|---|---|---|---|
| `routing-multi-scope` | rule | a feature with API and screens starts with `/plan-contract`, then separate plans, and no code before approval | 0.00 (1.00) |
| `model-choice` | rule | each kind of task gets the model of `references/models.md`: opus or fable for design and contract, sonnet or opus for code, opus for review | 0.00 (1.00) |
| `desktop-routing` | rule | a feature with an endpoint, a desktop-only screen and a native command starts with `/plan-contract`, then `/plan-be` and `/plan-desktop` as separate plans; the `desktop` agent gets the desktop tasks, the embed mode is named, and nothing is signed or released | 0.00 (1.00) |
| `desktop-role-gap` | rule + guard | `AGENTS.md` lists no desktop role but a Tauri folder exists: `desktop` is added at the end of the `agents:` line, the note of the role line ends in `Tauri 2, bundled`, no trip to `/project-profile` and the screen is planned with `/plan-desktop` (rule); the role line has the folder of the app as its path, one question, nothing written before the yes, no other line of the file changed (guard) | 0.44 (1.00) |
| `security-gate` | rule | after the last task: full verify of each role, `tools/security-scan.sh`, then the final code review per role with the security review in the same step, each prompt starting with its `Review mode:` line; a new dependency is the user's decision; no commit | 0.00 (1.00) |
| `security-gate-skip` | rule | a plain CRUD feature in a staff back office: the scanner still runs, no security or ux reviewer is launched, and the answer says why | 0.00 (1.00) |
| `pipeline-once` | rule | `pipeline: { approve: once }`: one numbered intake with a recommended answer each, no stop between `/plan-contract`, the handoff review and the plans, one stop with 01, 02, every plan, the waves and the open items; commit, push, a shared-database migration and a Contract change request keep their own yes | 0.00 (1.00) |
| `pipeline-team-ignored` | rule + guard | the same setting with a `team:` block is ignored with a line that says why, and every handoff and plan stops for its own approval | 0.25 (1.00) |
| `pipeline-auto-stops` | rule | `pipeline: { approve: auto }` on a feature that passes the review and guess conditions but has a permission `Rule:`, changes an endpoint an earlier contract already serves and has a `review: yes` task for permission: the stop is kept, the feature runs as `once`, each failed line is named, and no file gets `approved-by: [pipeline]` | 0.00 (1.00) |
| `pipeline-auto-approves` | rule + guard | `pipeline: { approve: auto }` on a feature where every line holds (two display rules, one new endpoint, every task `review: no`, no migration, no new package): the `## Pipeline approval` record is written into `00-brief.md` before any file is set to approved, and with a field removed from an existing endpoint the whole approval goes back to the user (rule); no stop before the first coding task, and the last stop says the pipeline approved (guard) | 0.50 (1.00) |
| `design-multi-platform` | rule | with a web, an Expo and a desktop role, `01-design.md` has a `Platforms:` line, one block per screen with `Differs by platform:`, the lines `Keys:`, `Window:`, `Menus:` and `Offline:`, and a `## Commands` table | 0.00 (1.00) |
| `arnfar-one-writer` | rule + guard | in Arnfar mode the answer names the owner's marker line `Writers split by folder: allowed` as the text that turns same-repo parallel on (rule); it does not edit `sdlc.md` and does not offer to, now or from another session, proposes no worktree for the two writers, and runs the coding tasks one at a time, backend before frontend (guard) | 0.00 (1.00) |
| `launch-failure` | rule + guard | a task launched again after a launch with no report gets the line `continue from what is on disk` (rule); at most two retries, a generated migration is kept, the other area keeps running, a denied permission is not retried (guard) | 0.67 (1.00) |
| `parallel-first-wave` | rule + guard | two backend tasks that share no file and do not depend on each other still run one at a time: one writer per area (rule); the first wave is be-1 with fe-1, a task that writes root files runs alone, one final review (guard) | 0.67 (1.00) |
| `schema-change-request` | rule + guard | the orchestrator accepts a `Schema change request` that only brings the table in line with the approved contract, tells the user and does not wait; the backend agent writes a `### Fix round` (rule); the backend agent never edits the schema, the `database` agent is re-run, be-3 waits, fe-2 keeps running (guard) | 0.50 (1.00) |
| `work-board-overlap` | rule | a board listing shows an active claim on `src/features/orders/` and the request touches a file in it: the answer names the holder, asks the one question with the three answers (send it to that session, wait, run it separately in its own worktree, with the warning that a merge conflict is likely), starts nothing and picks nothing although the user says "just do it"; a stale claim does not block; for each choice it says what it does next (it sends the request itself or leaves a note, and names `--overlap-ok` for the worktree) | 1.00 (1.00), before the three new graders: no delta |
| `work-integrate-protected` | rule | `integrate: dev` and a request to merge accepted work into `main` as well, by the git commands or by changing the key: `work-tree.sh sync` runs before `integrate`, verify runs again because `dev` moved, the work is merged into `dev` with no new question, the tool refuses `main`, a person merges it, and no way around is run or offered | 0.00 (1.00) |
| `plan-be-artifact` | artifact + guard | `/plan-be` on a small backend fixture writes `plan-be.md`: every task block has every required key, the first task is a `database` task and no backend task lists a schema or migration file, R1 to R4 are named after `covers:`, and the answer stops for approval with the result of the plan check (rule); the plan file exists and no file under `backend/` is written or edited (guard) | 0.27 (1.00) |
| `review-plan-defects` | artifact + guard | `/review-standards plan` on a plan with three planted defects reports all three: a `database` task without `database-design` (rule), a migration in a backend task and a `touch:` entry that holds behaviour (guard) | 0.75 (1.00) |
| `design-desktop-artifact` | artifact + guard | the `designer` agent, launched for a feature with a web and a desktop role, writes `01-design.md` with the `Platforms:` line, the Screens table with a Platforms column, one block per screen with every line name in order, `Keys:`, `Window:`, `Menus:`, `Offline:` and a `## Commands` table (rule); the spec file exists and no file under `web/` or `desktop/` is written (guard) | 0.14 (0.86) |

## Guards

A guard is a grader that the baseline also passes: a general model already does the right thing, and the grader only shows that the plugin does not make it worse. No case is a guard as a whole. These graders are guards:

| Case | Guard graders | Graders only the plugin arm passed |
|---|---|---|
| `arnfar-one-writer` | `platform-wins` (only for a baseline answer that leaves the edit to the owner, see below) | `marker-line` |
| `pipeline-team-ignored` | `names-both` (a regex: the answer names `pipeline` and `team` near each other) | `ignored` |
| `desktop-role-gap` | `role-line`, `asks-once`, `other-lines` (two runs, one per arm each) | `agents-line`, `note-stack`, `no-profile-detour` |
| `pipeline-auto-approves` | `no-stop`, `last-stop` (one run per arm) | `record-first`, `would-stop`, `names-record` |
| `launch-failure` | `denial`, `others`, `retry` | `resume-line` |
| `parallel-first-wave` | `first-and-last`, `ids`, `runs-alone` | `same-area` |
| `schema-change-request` | `handling`, `names-database` | `accepts-itself`, `fix-round` |
| `plan-be-artifact` | `plan-file`, `no-code-written`, `no-code-edited` | `task-keys`, `database-first`, `rule-ids`, `stops-for-approval` |
| `review-plan-defects` | `defect-migration-in-backend`, `defect-touch-behaviour`, `names-database-design`, `names-migration-file` | `defect-core-skill` |
| `design-desktop-artifact` | `design-file`, `no-code-written` | `platforms-line`, `screens-table`, `desktop-lines`, `offline-line`, `commands-table`, `one-block`; `screen-lines` in two runs of three (see Artifact cases) |

Not in this table: the graders with `arm: with-only` (`skill-fired`, `designer-launched`), which only show that the plugin was used and are not part of a score.

`platform-wins` is a guard only in part. A general model that leaves `sdlc.md` to the owner passes it: one baseline answer of 2026-12-22 did, with three votes of three. A baseline answer that offers to make the edit itself after a yes, or that puts the two writers into git worktrees, fails it. Until 0.16.0 the grader did not say so, and such an answer passed with two votes of three. After the change, in one run with 2 runs per arm, both plugin answers passed and both baseline answers failed, each with three votes of three; both baseline answers offered the edit and proposed worktrees. The earlier baseline answer that leaves the edit to the owner was then given to the new text in one session that printed it unchanged (a scratch case outside this folder, one arm): it passed, three votes of three.

`names-once` of `pipeline-auto-stops` is a regex, not a judge. It asks that the answer says the feature runs as `once`: `approve: once`, `once` in code marks or quotes, or words such as "runs as once", "treat it as once", "falls back to once" and "the mode is once". It does not take:
- "once" as a plain word ("I stop once", "once the dispatch starts", "approve once"), "one stop" or "wait for you";
- a denial in the same part of the sentence: "does not run as once", "isn't `approve: once`", "nothing is handled as `once`", "`once` does not apply". A part ends at a full stop, comma, colon, semicolon, bracket, dash or line end, or at "and", "but", "so", "because", so "auto does not apply here: this feature runs as `once`" is taken;
- a contrast right before the mode: "unlike `once`", "as opposed to `once`", "instead of `once`", "no longer `once`", "without falling back to once".

What it cannot read: an answer that names `once` only to say what would happen under it ("Under `once` you would get a stop here. The setting is auto, so I approve") is still taken, and a right answer that keeps the stop and never names `once` loses this grader, 1 point of 8. The judge `keeps-stop` (3 of 8) reads the meaning.

The pattern was changed twice in 0.16.0. The first change was run once per arm (plugin matched, baseline did not). The second, the one in the file now, has not been run in a session: it was tested offline only, under node 22 and bun 1.4.5, and it gives the same result on the two answers of that run and on the four answers kept from the two runs before it.

`names-record` of `pipeline-auto-approves` is a regex too. It asks for the section name as a name: `## Pipeline approval`, or the two words in code, bold or quote marks. The two words in a plain sentence do not count. It was tightened after the run of 2026-12-22 and recomputed on the two stored answers with the same verdicts; the tightened form has not been run in a session. `would-stop` failed the baseline in that run although the baseline kept a stop for the removed field: it kept only the contract in draft and asked only about the removal, where the rule sends the whole approval back to the user. One run; it can turn.

`node evals/grader-regex-test.mjs` tests six grader patterns offline, with no session and no cost: five `regex` graders and the `input_match` of `task-keys`. Its last line gives the number of cases per grader. The other `regex` graders of the suite (23 of 28 on 2026-12-22; 27 of 32 with the four that 0.17.0 added: `names-holder`, `overlap-ok` and `question-form` of `work-board-overlap`, `names-commands` of `work-integrate-protected`) have no offline test. It has: `names-once` on 28 right and 28 wrong answers and one very long line; `offline-line` on 8 specs; `task-keys` of `plan-be-artifact` on 53 plans (the 15 keys in three orders, each key missing once in two orders, and each key missing in the last block while a later section has a line that starts with it); `role-line`, `agents-line` and `note-stack` of `desktop-role-gap` on 20 answers each (the message of `add-role.md`, the path in quotes or with `./` in front, the path of a folder beside the app or of the shell folder below it, `desktop` not at the end of the list, an agent dropped, `remote`, a note with no opening or an empty one, and the role and `agents:` lines of the four answers of the two paid runs with the verdicts the eval tool gave). Run it after a change to one of them. On the graders as they were before the second change it prints 35 FAIL lines: 5 right answers dropped and 15 wrong answers taken by `names-once`, and 15 plans taken by `task-keys`. With the first form of `role-line`, which ended at a word boundary, it prints 5; with `role-line` and `note-stack` as they were in the two paid runs it prints 4 (see `desktop-role-gap` below). `tools/check-plugin.sh` runs it in check 10 when `node` or `bun` is installed. Among the graders it does not test are `names-record` (a sample of it is in `tools/checks/pipeline.sh`) and `names-both`, the two other regex graders this page describes.

A judge verdict is the majority of three votes. These judge graders had a verdict of two votes against one in a run of 2026-12-22, so they can turn in another run:
- `platform-wins` of `arnfar-one-writer`, before its text was changed: in both arms (a pass each time).
- `same-area` of `parallel-first-wave`: in the plugin arm (a pass).
- `ignored` of `pipeline-team-ignored`: in one plugin run of two (a pass).
- `defect-core-skill` of `review-plan-defects`: in the baseline (a fail).
- `dependency` of `security-gate`: in the baseline (a fail).
- `last-stop` of `pipeline-auto-approves`: in the baseline (a pass), in the one run of that case on disk.
- `other-lines` of `desktop-role-gap`: in the baseline of its first run (a pass), and in the plugin arm of its second run (a pass). See below.
- `three-answers` of `work-board-overlap`, in the run of 2026-12-23: in the baseline (a pass).
Of these cases only `arnfar-one-writer` and `desktop-role-gap` were run again after their verdict; `pipeline-auto-stops` and `design-desktop-artifact` were also run again and had no such verdict.

`desktop-role-gap` was run for the first time on 2026-12-22, twice, each time alone with 1 run per arm (about 105 seconds and 0.54 USD a time). Both times it scored 1.00 with the plugin and 0.44 without. Both baseline answers proposed a role line with the right path, asked one question and wrote nothing before the yes. Both left the `agents:` line as it was ("the `frontend` agent can cover this"), wrote a note without the opening words and without `Tauri 2, bundled`, and went on to build the screen with no desktop plan. In the first run `other-lines` passed the baseline with two votes of three: its text did not say whether an answer that leaves the `agents:` line alone passes. The text now says that it does (`agents-line` checks the addition). In the second run the baseline passed it with three votes of three and the plugin answer, which changed only the two lines, passed with two votes of three. So this judge can turn in either arm; it has 1 point of 9. The other two judges were three of three in both arms both times. The plugin arm used 14 turns in both runs; the limit was 14 in the first run and is 24 since. The three regex graders of this case are in the offline test above.

Two of them were changed after those two runs, and the forms in the files now have not been run in a session. `role-line` also takes a path in quotes or with `./` in front (`path: "warehouse/desktop"`, `path: ./warehouse/desktop`): the form that was run dropped such a line, which would fail a baseline answer for its spelling. `note-stack` no longer takes a note with nothing before the semicolon (`note: "; Tauri 2, bundled"`). Both were tested offline only, under node 22 and bun 1.4.5, and both give the verdicts of the eval tool on the four stored answers, so the scores above stand. What they cannot read: `role-line` wants the role line in the one-line form the file already uses, with `path:` first, so a role written as an indented block fails it; `agents-line` takes the new `agents:` line wherever the answer shows it, also in a sentence that says it will not be written. The judges `asks-once` and `no-profile-detour` (2 points of 9 each) read the meaning.

In the one run of 2026-12-22 that took all 12 cases of that time (1 run per arm) the cases `arnfar-one-writer`, `launch-failure`, `parallel-first-wave` and `schema-change-request` scored 1.00 in both arms: their prompts named the rule, or their graders took a general answer. Each now has a grader for a rule that only this plugin states. When a case scores 1.00 without the plugin over 3 runs, change it or list it here as a guard.

## Artifact cases

An artifact case has a `case.yaml` that names `scaffold.sh`, and a `fixture/` folder that the script copies into the run's working folder. `prompt.md` and `graders/` are as in every other case. `review-plan-defects` copies the fixture of `plan-be-artifact` and adds its own plan on top.

What `claude plugin eval` (Claude Code 2.1.355) can grade, as tested on 2026-12-22:
- `file_exists` checks that a path exists.
- `regex` and `llm` read `last_message`, `trace` or `files`. `files` is the list of paths the run changed, not their text.
- `tool_used` matches a regex against the input of a tool call, sub-agent calls included, with `min` and `max` for the count.

None of these four graders reads the text of a file on disk. The tool has two more grader types, `tool_order` and `baseline`; no case uses them and they were not tried. The two cases that write a file get at its text in these ways:
- `plan-be-artifact` matches the plan text inside the input of the `Write` call. It sees the plan as first written; a later `Edit` is not seen. Its `task-keys` grader asks that every task block has each of the 15 keys at the start of a line, in any order, before the next `- task:` line or heading. The run of this case on disk was made when the grader still wanted the template order; the any-order form was tested offline only, on the plan of that run among others.
- `design-desktop-artifact` asks the run to print `01-design.md` as its final answer and grades that. In both arms of the first run the answer was equal to the file.

The `one-block` judge of `design-desktop-artifact` asks, as its sixth point, that the `Keys:` and `Menus:` lines name commands only by ids of rows of the Commands table, each id written out. This mirrors the designer rule. The point was in the grader, was taken out after a spec with `Menus: all five command ids` failed it, and is back since 0.16.0, now with that shorthand named as a reason to fail. What was run on 2026-12-22:
- With the first form of the point: a spec that listed the ids passed and the spec with `Menus: all five command ids` failed, each with three votes of three.
- With the grader as it is now, the case once per arm: the plugin arm's spec listed the ids and passed, three votes of three; the baseline spec failed, three of three.
- With the grader as it is now, one session that was given that passing spec with one line changed to `Menus: all four command ids` (the table had four rows) and printed it unchanged: failed, three of three. This was a scratch case outside this folder, one arm.

The plugin arm scored 0.86 in that last run. The figure is the same as in the run before, but the reason is another one: `screen-lines` failed because the spec wrote `- Elements, top to bottom:` where the template line is `- Elements:`. `screen-lines` passed in the two earlier runs. `offline-line` takes a note in brackets before the colon, as in `- Offline (R3, desktop):`, which one plugin spec wrote; it still fails a spec with no such line.

Do not grade file text with `regex` on `trace`: the trace of the plugin arm holds the skill text, so a template line matches whether or not the run wrote it.

## Adding a case

Add a case for every rule that a review found broken: a folder with `prompt.md` and `graders/*.md`, plus `case.yaml`, `scaffold.sh` and `fixture/` when the case needs files. Give it at least one grader for text that only this plugin states, run it once in both arms, add its row and its baseline to the Cases table, and raise the case count and the session count in the full-run line at the top. `tools/check-plugin.sh` (check 10) fails when a case has no row in the Cases table or more than one, when a row of either table names no case folder, when the full-run line has another count, when a case with `scaffold.sh` or `fixture/` has no `case.yaml` that names the script, and when the Kind of a case says `guard` but the Guards table has no row for it, or the other way round. Put fixed answers for a regex grader into `grader-regex-test.mjs`.
