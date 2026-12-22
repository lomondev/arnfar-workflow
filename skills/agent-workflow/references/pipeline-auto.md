# Pipeline setting: `approve: auto`

Read this only when the `pipeline:` line of `AGENTS.md` says `approve: auto`, together with `pipeline.md` next to it. Run as `once`; the intake is still sent. This file says when the one stop is skipped and what record the skip leaves.

"The handoff files" below are those of `00-brief.md`, `01-design.md` and `02-contract.md` that the feature has. A single-scope feature has its brief and may have no design file, no contract, or neither. Name, approve and record only files that exist.

## 1. The lines that must all hold

Skip the one stop only when every line holds:
- the handoff review has no `fix` finding left and no `decision` item (with no `01-design.md` and no `02-contract.md` there is no handoff review, and the line holds)
- no question whose recommended answer was a `(guess)` is unanswered
- no `assumed:` item is about money, permission, tenant or state
- no `Rule:` line of `00-brief.md` is about money, permission, tenant or a state change
- no path, field, status code or event payload of an existing contract or endpoint is changed or removed, and no `Contract change request` is accepted; a new endpoint changes nothing, but a field added to an existing response, even an optional one, counts as a change on purpose: a person decides it
- `agent-workflow` section 4b does not call for the `security` review, judged by the plans' `review:` and `files:` lines
- every plan review passes
- no task has an irreversible migration, a native package, a new dependency, or a change to a desktop capability or to signing
- no refused tool call has left a step undone (`pipeline-questions.md` section 4)

When one line fails, run this feature as `once` and name each failed line; approve no file yourself.

## 2. When every line holds

1. Append the handoff review report, when there is one, and each plan's check result to `plan-notes.md`.
2. Add `## Pipeline approval` to `00-brief.md` with one record: `Date: <YYYY-MM-DD>` (`date +%Y-%m-%d`, never guessed), the handoff files and plans this record approves, how each line above was met, and the path of each review report.
3. Set each handoff file to `status: approved` with `approved-by: [pipeline]` in its front matter, say so in one line, and start the dispatch.
4. The stop after the final reviews starts with one sentence: it names the files of the newest record and says they were approved by the pipeline, not by a person; see `## Pipeline approval` in `00-brief.md`. It names no file the feature lacks and no file a person approved after that record.

## 3. A later change to a feature the pipeline approved

A change through `<plugin-root>/skills/plan-contract/references/delta.md` sets `01-design.md` and `02-contract.md` back to `draft`; its steps 3 and 5 ask for the user's approval. For a feature a person approved they stay the user's. For one the pipeline approved, under `auto`:
1. Take `approved-by: [pipeline]` out of each file that went back to `draft`.
2. After the reviews of `delta.md` have run, judge every line of section 1 again from the start, on the feature as it now is. No line holds because it held before. What the contract had before the change is now an existing contract.
3. When one line fails, name each failed line; the user gives the approvals of `delta.md` and the pipeline approves no file.
4. When every line holds, do the steps of section 2 again. The earlier record stays under `## Pipeline approval` as written, with its date. Add the new record below it, with its own `Date:` (run the command again) and the `Rule:` ids or the change it covers.
5. Set `approved-by: [pipeline]` again only after the new record is written.
