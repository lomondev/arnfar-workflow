# Pipeline setting: what is asked between the intake and the one stop

Read this under `pipeline: { approve: once | auto }` before you ask the user anything, or stop, between the intake and the one stop: after a `decision` finding of the handoff review, an idea of your own, or a refused tool call. It allows one question round, and one stop when a refused call leaves no step to do (section 4); no other. A later Grill round stays its own message inside the cap of Method 4 of `<plugin-root>/skills/plan-contract/references/grill.md` (3 rounds, 8 questions in total), and the stops of `pipeline.md` section 6 stay as they are.

## 1. The one question round

A `decision` finding of the handoff review that changes `02-contract.md` (an endpoint, a field, a status code, an error line, who may call) or a table (a column, a type, a constraint, an index) is asked before the plans are written: every plan rests on it.

1. Send it once per feature, after the fix round of the review: one message with one numbered list (D1, D2, ...). Each item says what changes in the contract or the table and has a recommended value worded so that "ok" accepts it.
2. The first line of the message says that this is a question round, not an approval: the reply approves no file, and the one stop comes after the plans.
3. Only findings of this kind are in the list. End the turn.
4. A `(guess)` about money, permission or a state change is accepted only by a reply that names its number (Method 3 of the same `grill.md`).
5. Apply the reply through the writer of each file: resume `contract`, then `designer` when a screen changes, with the answers quoted (only an Errors line that the finding quotes: add it yourself, as `review-standards` says). Write each answer in `00-brief.md` as `agent-workflow` section 3 says for an answered open question. Run the handoff review again on the changed sections only, write `reviewed: pass` when it passes, then write the plans.
6. An item the reply skips stays under `Open questions` with its recommended value and waits for the one stop. So does a finding of this kind that turns up after the round.

## 2. What waits for the one stop

Each is written under `Open questions` of `00-brief.md` with a recommended value and shown once, in the ranked list of the one stop:
- every other `decision` finding, as `(from review)`
- an idea of your own after the intake (something the request, the brief and the review did not ask for), as `(from orchestrator)`, also when it would change the contract or a table

Apart from that entry, neither changes a handoff file or a plan before the user answers: the plans are written on the files as reviewed. An idea of your own opens no question round and gets no task.

## 3. Nothing is asked twice

- A question the intake or the round of section 1 asked is not asked again. Its answer is in the brief; the one stop lists only what is still unanswered.
- A message sent while agents or reviews run reports progress and repeats no list of questions.

## 4. A refused tool call

A tool call that the permission layer or the user refused is not a `decision` and gets no number.
- Do not run it again.
- Go on with every step that does not need it.
- Report it in the next message that goes to the user anyway (the round of section 1, or the next stop) as one line: `Refused: <the call in a few words>. Not done: <what>. Needed: <what>.`
- Stop at once, with that line alone, only when no step is left that does not need it.

One refusal is not of this kind. In the host's auto permission mode (not `approve: auto`) this plugin's model hook refuses an agent launch and names the arguments (`models.md` section 4): launch that agent again with them and report nothing.

## 5. `auto`

The round changes no line of `pipeline-auto.md` section 1: a handoff review that had a `decision` item keeps the one stop, answered or not, and so does a refused call that left a step undone. An idea of your own does not keep the stop by itself; when the stop is skipped, list the unanswered ones at the stop after the final reviews.
