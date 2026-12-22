# Maintenance

How to check that the plugin still works, how its models stay current, and what each audit changed.

## Health check

```bash
bash tools/health-check.sh                                   # every static check, one line each
bash tools/health-check.sh --live --log ~/.claude/arnfar-model-log.tsv   # plus one small request per model alias
```

Lines are `PASS`, `FAIL`, `SKIP` or `INFO`; exit 1 on any `FAIL`. It runs `tools/check-plugin.sh`, shell syntax, `shellcheck` (when installed), `claude plugin validate` on both manifests and the work-tracker tests (when the `claude` CLI is installed). It changes nothing in the repo.

`--live` sends one request per alias (`haiku`, `sonnet`, `opus`, `fable`) and prints the model id that answered. It fails when an alias gives an error, when a model of another family answered (the host fell back), or when a request has no answer after 120 seconds (it is stopped, so a scheduled run always ends). With `--log`, a line `date, alias, previous id, current id` is appended when an alias runs on a new id, so the file is the history of model changes. CI does not run `--live`: it needs your account.

The `INFO installed copy` line compares the folders an install runs (`skills`, `hooks`, `agents`, `tools`, `.claude-plugin`) with the copy Claude Code has installed. Claude Code keeps one folder per version, so a change released under a version that is already installed never reaches that install: when the line says the installed copy of the same version differs, raise the version in the three manifests before the release (check 16 keeps them equal).

Run it before a release, after a Claude Code update, and on a schedule (a weekly scheduled task that runs the `--live` line and reports any `FAIL` or `model change` line is enough). A `FAIL` is fixed before the next release; nothing is changed automatically.

## Models

The plugin names models by alias only: the table of `skills/agent-workflow/references/models.md`, the hook `hooks/agent-model.mjs`, and `model: inherit` in every agent file. Claude Code moves an alias to the newest model of its family, so there is no model id in this repo to upgrade, and check 17 of `check-plugin.sh` fails on a pinned id in `skills/`, `agents-src/` or `hooks/`.

What still needs a person:
- **A new family or tier.** The hook ranks `haiku < sonnet < opus < fable`. A launch that names a model outside that list is left alone (`the launch names a model this hook does not know`). To use a new tier, add it to `RANK`, `TABLE` and the list in `toModel` in the hook, to `models.md` §1 and §2, and to check 13 of `skills/review-standards/modes/plan.md`; check 17 fails until the three agree.
- **A model that cannot run.** Reviews stop. `fable` falls back to `opus` only with the `model-fallback:` line of `models.md` §2.
- **Holding a version.** `ANTHROPIC_DEFAULT_<FAMILY>_MODEL` in the environment; the health check prints an `INFO model pin` line when one is set.

## Change record

### 2026-12-22 audit, first pass (released with the second pass as 0.15.1)

Found by running every hook and tool on hostile input. Each fix has a check in `tools/check-plugin.sh` that fails on the old code and passes on the new.

| Where | Problem | Cause | Fix | Check |
|---|---|---|---|---|
| `hooks/agent-model.mjs` | `fable` to `opus` fallback of `models.md` §2 could not happen: the hook raised the launch back to `fable` (auto mode: refused it every time) | the hook never lowers a choice and had no way to hear that `fable` cannot run | a `model-fallback: opus (...)` line in the prompt is honoured, for `fable` to `opus` only; the refusal text names it | 11 |
| `hooks/agent-model.mjs` | a task line `model: claude-opus-…` (a full id, which plan review allows) was ignored and the table chose `sonnet` | the line was matched against the four aliases only | a full id counts as its family | 11 |
| `hooks/agent-model.mjs` | `models:` written as a YAML block was ignored without a word | only the inline `{ … }` form was read | both forms are read | 11 |
| `hooks/session-start.sh` | on bash 5.2 and later, a plugin folder with `&` in its path gave `<plugin-root>` back in every path | bash 5.2 `patsub_replacement` | the option is turned off in the script | 15 (bash 5.2 in CI) |
| `tools/plan-graph.mjs` | a handoff with no `status:` in its front matter but a `status: approved` line in its body opened the gate | the regex ran past the front matter | only the front matter is read | 14 |
| `tools/plan-graph.mjs` | a plan or handoff saved with CRLF line ends: `no coding tasks`, or an approved file read as not approved | lines split on `\n` only | `\r?\n` | 14 |
| `tools/plan-graph.mjs` | `--waves --reviewing <id>` ended in `nothing can start:` with no reason | the forecast skipped tasks under review and never counted them | they count as written | 14 |
| `tools/plan-graph.mjs` | a file given as the folder: stack trace and exit 1; `--done` followed by another flag took the flag as an id | no check | exit 2 with the reason; an empty list is allowed | 14 |
| `tools/task-worktree.sh` | a task that ran `git commit` itself got files outside its list merged (exit 0 instead of 3) | only uncommitted changes were compared with the list | committed changes since the base are compared too | 14 |
| `tools/lessons.sh` | `list <root> <skill>` ran awk code written in the skill argument (`system(...)`) | the argument was pasted into the awk program | it is passed through the environment | 12 |
| `tools/agent-timing.py` | `--since` with a non-date: traceback | no argument type | a usage error | 18 |
| `tools/check-plugin.sh`, CI | the session-start hook, the hook's real answers and the manifest versions had no check; CI did not lint the scripts | | checks 11 (answers), 15, 16, 17; a `shellcheck -S warning` step in `.github/workflows/check.yml` (not run on a runner yet: it runs on the next push) | |
| skills | no rule for a launch that ends with no report (API error, limit, crash) | | `parallel.md` §4 step 5 and `parallel-sessions` §5: look at what it left, at most two retries, never retry a denial, never generate a migration twice | eval `launch-failure` (not run yet) |

Checked and found sound, no change:
- `mods/work-tracker`: `claude plugin validate` notes `gating hook without .catch` for `prompt.submit` and `tool.call`, and the tracker's bookkeeping around `next(e)` is not wrapped as a whole. The engine skips a hook that throws and replays what `next(e)` settled to, so the call the tracker watches still runs once and keeps its result. `hooks/failsafe.test.tsx` holds that in three tests (a failure after the tool ran, before it runs, and as a turn starts). What is left is cosmetic: the step of that call stays `running` on the board.
- A launch with no `permission_mode` in the hook input gets the refusal with the arguments (the safe branch). A `models:` value that is a full id runs as its family alias (the launch takes aliases only).

Not changed, still open:
- The two **open** rows of `hosts.md` (the `resume` matcher, `updatedInput` without a decision).
- The eval suite was not run after the skill text changes: it costs real requests (`evals/README.md`).

### 2026-12-22 audit, second pass (0.15.1; work-tracker 0.4.1)

An independent pass over the first one: its fixes were run again, then the hooks were run on the host itself (`claude -p --plugin-dir`, Claude Code 2.1.355) instead of on sample input only. Each row was reproduced before the fix, and its check fails on the old code and passes on the new (run against a copy of the repo with the old file put back).

| Where | Problem | Cause | Fix | Check |
|---|---|---|---|---|
| `hooks/session-start.sh`, `hooks/hooks.json` | in a profiled workspace the session got sections 0 and 1 of the workflow rule and a cut-off; sections 2 to 7 (sub-agents, the rules that always apply, review gates, skill lookup, the task-list rule) were not in its context | Claude Code keeps 10,000 characters of one hook's text and shows a 2,000 character preview of a longer one; the rule is 14,359 and has been over the limit since 0.8.0 | the rule goes out as two hooks, `--part 1` and `--part 2`, cut at a section heading, each one naming the other | 15 (each part at most 10,000, every section in exactly one, `hooks.json` runs both); run on the host: both in full |
| `hooks/session-start.sh` | the hook never ended when `CLAUDE_PROJECT_DIR` was not an absolute POSIX path (a relative path, `C:/Users/...`, `C:\Users\...`): every session start waited for the hook timeout | the walk up to `/` used `${d%/*}`, which leaves a path with no `/` as it is | the walk stops when the path no longer changes; `hooks.json` gives the hook 15 seconds | 15 (three such paths, 10 second limit) |
| `hooks/agent-model.sh` | a `node` that cannot run the script (too old for its syntax) printed its error on every agent launch, exit 1, and `bun` was never tried | `exec node` | the input is read once and given to `node`, then `bun`; a runtime that fails counts as no runtime: exit 0, no output | 11 (a `node` that fails) |
| `hooks/agent-model.mjs` | `models:` as a block with a key that has no value (`coding:` and `review: opus` on the next line) read `review` as the model of `coding`, and the hook then did nothing for coding launches | `\s*` after the colon ran over the line end | `[ \t]*`; also `Object.hasOwn` replaced by `hasOwnProperty.call` (node before 16.9; that part is not run on an old node here) | 11 |
| `tools/handoff-status.sh` | a handoff saved with CRLF line ends: `/team-status` printed `none` and no signatures while `plan-graph.mjs` (first pass) read the same file as approved and started work on it | the awk programs matched `---` and the field values against lines that still ended in CR | the CR is taken off in each of them | 19 (new: LF, CRLF, a missing signature) |
| `mods/work-tracker/hooks/register.tsx` | a git refresh cut off mid-way (the mod reloaded, the app closed) left `isGitBusy` set in `$.state`, which outlives a reload: no later refresh ran, the Refresh button included, so branch, changed files and PRs stayed as they were | the flag is released in a `finally` that never runs for a lost refresh | `session.start` resets it, as it already did for `isHidden` | `failsafe.test.tsx`, fourth test (14 tests pass) |
| `tools/health-check.sh` | a `--live` request with no answer held a scheduled run for ever; a change released under an installed version went unseen (0.15.0 was used for two commits) | no time limit; nothing compared the installed copy | a 120 second limit that stops the request and what it started; the `INFO installed copy` line | run with a `claude` that never answers: four `FAIL` lines in 12 seconds, nothing left running |
| `skills/review-standards/modes/code.md`, `handoff.md`, `ux.md` | a review launched as the modes say was not known to the model hook: on `sonnet` it stayed on `sonnet`, though `models.md` §4 says every review is raised to `opus` | the hook knows a review by the mode file's path in the prompt, and no mode told the launch to name it (check 11 passed because its own sample prompt did) | each mode puts `Review mode: <plugin-root>/skills/review-standards/modes/<mode>.md` on the first line of the reviewer's prompt | 11 (the label is in each mode file, and a prompt that starts with it is raised) |
| `hooks/agent-model.mjs` | with `models: { review: fable }` the review ran without `effort: high` | the named-model branch always passed no effort | a named review model keeps `effort: high` | 11 |
| `tools/plan-graph.mjs` | `depends-on: 02-contract.md (approved)` started the task on a draft contract | bracketed notes were removed before the status was read | a bracketed `approved` or `done` after a handoff file is kept | 14 |
| `tools/plan-graph.mjs` | `--waves` ended in `nothing can start` for a frontend or mobile plan whose Backend check waits for `plan-be done` before `plan-be.md` exists, which `parallel.md` §3 allows | the forecast asked for the missing plan | the forecast names it (`Not written yet: plan-be`) and schedules the rest; the default mode still holds the task | 14 |
| `tools/plan-graph.mjs` | `database: in this task` (a line `plan-be` tells inline tasks to carry) under `depends-on:` held the task as `unreadable depends-on text` | the key was unknown, so the line was joined to the field above | `database` is a known key | 14 |
| `skills/github-flow/scripts/next-version.sh` | on macOS (bash 3.2) every call ended in `mapfile: command not found`, exit 127: the script the skill calls the only thing allowed to decide a version did not run | `mapfile -d` needs bash 4.4; an empty array is unbound under `set -u` before 4.4 | a read loop; `${A[@]+"${A[@]}"}` | 20 (new: a bump, then nothing to release) |
| `evals/launch-failure` | the case failed 0.25 with and without the plugin on answers that followed the rule | one judge with six conditions and no reason given; asking the user to allow the refused agent read as getting around the refusal | three judges (`retry`, `others`, `denial`), the last one saying that asking the user is correct | run: 1.00 with, 1.00 without (one run per arm) |
| skill text | `parallel-sessions` said three lists where the command takes four, and gave `--model <model>` with no word on `model=inherit`; `database-security` said exit 0 of the scan means no pattern matched (it means no `BLOCK`); `models.md` said the hook never lowers a model (a named `models.<stage>` does); `hosts.md` named a Codex detection the hook does not do | | the sentences now say what the code does | |
| manifests | the fixes of both passes would not have reached an install of 0.15.0 | the install folder is keyed by version | 0.15.1 in the three manifests; work-tracker 0.4.1 | 16 |

Run on the host (2.1.355), all on this account:
- `health-check.sh --live --log ~/.claude/arnfar-model-log.tsv`: `haiku` = `claude-haiku-5-5`, `sonnet` = `claude-sonnet-5-6`, `opus` = `claude-opus-5-6`, `fable` = `claude-fable-5-2`. The log file now holds this first record; a later run adds a line only when an alias moves.
- The model hook, `default` and `auto` mode: a backend launch with no model ran on `claude-sonnet-5-6` in both (`hosts.md`).
- The session-start rule after `--resume`: still in the context, the hook does not run again (`hosts.md`). The two **open** rows of the first pass are closed.

Found by reading every skill against the tool it calls (a sub-agent's report, each finding run again before it was accepted), and left for a decision because the text and the code disagree and neither is plainly the wrong one:
- `review-standards` plan mode check 1 asks every plan, `plan-contract.md` included, for `Execution`, `Invariants` and `Baseline` in the header; `/plan-contract` step 7 and `/plan-design` step 2 write `Project`, `Resolved stack`, `Skills loaded` and `Version gaps` only. Check 7 names a `plan-scaffold.md` with `Caps: scaffold` that `/project-scaffold` does not write.
- With `models: { coding: sonnet }` the step up to `opus` after a failed round cannot happen: the hook sets the launch back (now said in `models.md` §1). Whether a named model should give way to the step up is the owner's call.
- `task-worktree.sh` refuses `add` and `finish` (exit 1) while the main checkout has a tracked change outside `docs/handoffs`. `parallel-sessions` sends a task whose `verify:` needs a secret to the main checkout and lists only exits 3 and 4, so the next `finish` fails with nothing in the skill that allows the commit it asks for.
- `plan-graph.mjs` does not read the `Parallel:` groups of `plan-mobile`: without worktrees the tasks of a group run one after another.
- The hook's word table against `models.md` §2 for a launch with no `model:` line: no pattern for "a flow with 5 or more states that depend on role" (designer stays on `opus`); `tenant`, `not null`, `amount`, `approv...`, `theme` raise routine work to `opus`. `models.md` says the match errs upward, so only the first one is below the table.
- A role name with a number in it (`fe-web-2-1`) is read as the id `fe-web-2`.

Not changed, still open:
- Whether Codex and Cursor cut a long session-start text (`hosts.md`): not run.
- `agent-workflow/SKILL.md` is 14,008 characters and part 2 has room for about 3,400 more. Check 15 fails when a part passes 10,000; the answer then is to move text to a reference file, not a third part.
- The eval suite as a whole (6 cases, 2 runs, 2 arms: 24 sessions) was not run after the text changes; only `launch-failure`, once per arm. Its with and without scores are equal, so it guards the rule but does not show that the plugin is what makes the answer right.
- `check-plugin.sh` was run on bash 3.2.57 (macOS) only in this pass; bash 5.2 runs it on the next push (CI).
- The copy of work-tracker installed on this machine (`work-tracker@lomon-local`, `~/.claude/local-plugins/work-tracker`) is an older copy than `mods/work-tracker` and was not touched.
