---
name: review-standards
description: Independent read-only review in a fresh context, in six modes - profile, plan, handoff, code, security, ux. Use when AGENTS.md, a plan file, a design or contract, or the work of a plan task or feature must pass its review gate, or the user asks for a security or UX review. For a plain "review this" or "code review" use ponytail-review.
argument-hint: "[profile|plan|handoff|code|security|ux] [feature] [task title]"
---

# Review standards (read-only)

Usage: `/review-standards [profile|plan|handoff|code|security] [<feature>] [<task title>]`, or `/review-standards ux [<feature>] [spec|code|<paths>]`. With no mode, run `code` over the whole current diff.

Make no edits and run no git command that changes anything. Read-only git (`git status`, `git diff`) is allowed. The reviewer never fixes anything. Fixes are made by the agent or command that wrote the output, or by the user.

**Fix loop (all modes).** If a review reports violations, the writer fixes them (1 round): resume the agent that wrote the file with the findings; a new agent only when the host cannot resume or `models.md` §2 steps the model up. The re-check is not a new full review: read only the reported file:line spots and confirm each is fixed, yourself, without a new sub-agent. If any violation remains after the rounds `agent-workflow` §4b allows (this one, and one more on `opus` for a coding task that ran on `sonnet`), stop, show the open violations and let the user decide. Never loop silently.

Every review report states `Mode`, `Checked`, `Not checked`, and the violations, sorted into three buckets: `fix` (the writer fixes it), `decision` (the user decides: a rule, a limit, a contract change) and `note`. A finding that is only a missing line in an endpoint's Errors list is a `decision` item that quotes the exact line to add; once the user approves it, the orchestrator adds that line to `02-contract.md` without a contract agent run. Say "no violations found" only for rules actually checked.

## Speed rules (every sub-agent review: handoff, code, security and ux)

A review must be a bounded check, not an exploration. The `reviewer` agent (`agents/reviewer.md`: the host gives it no tool that edits a file) carries rules 2, 3, 4 and 7 in its own file and reads the instructions of its mode through `<plugin-root>/tools/review-instructions.sh`, so its prompt holds only the `Review mode:` line and the material: text you do not write into a prompt is neither your output nor in this chat. Put these rules in the prompt only for a generic sub-agent, on a host without that agent:
1. **Pass the material inline.** The orchestrator pastes the diff (or file contents), the task block and the `conventions:` lines into the prompt. For a scaffold task or a whole-plan review it passes the file paths instead, and the reviewer reads and searches them itself. The reviewer does not run git. Running `verify:` again, or a throwaway check of a library's real behaviour (a small module that probes the framework's query binding, or the browser pane for a rule that depends on the browser: which header characters it rejects, where focus lands), is allowed as evidence for a finding: in the dry-runs three real findings came only from that.
2. **Read only what is named.** For `code`, only the skills in the task's `skills:` (for the final review, the union over the tasks of the role under review; `code` also reads `ponytail-review`, sections 2 and 3 only), and of each listed skill only its review checklist: the reviewer runs `bash <plugin-root>/tools/skill-checklist.sh <skill> <repo folder>` for every one of them and goes through every line. The orchestrator passes the command lines, never the checklist text, so that text stays out of the main chat. The reviewer opens another section of a skill only to confirm or cite a rule it is about to report, or when a checklist line is not enough to judge the code. A skill for which the command exits 3 has no review checklist and is read in full: a skill of this plugin with no checklist section, or a project's or user's own skill with no section headed as a review checklist (`## Review checklist`). Read a `references/` file only when a violation depends on it. At most about 15 reads of code files per 1,000 changed lines; the checklists come on top of that, every one of them, and the report names each listed skill as `checklist` or `read in full`, and any it did not go through.
3. **Violations only.** Report blockers and majors (contract mismatch, missing state, layer-boundary smell, missing validation, duplicated helper, wrong status code, security, a broken `tests:` promise). Leave out style nits and praise. Each item is one line: rule, file:line, problem, fix. Every blocker and every security finding is listed, whatever the count. Majors, and minors where a mode reports them, fill the list up to 10 items in all, most severe first. When that cap leaves findings out, the report ends with one line that counts them per severity (`Left out: <n> major, <n> minor`) and has no other section for them.
4. **No second opinion on settled things.** Do not report what `conventions:`, installed versions, an `Accepted: yes` deviation, or a documented baseline failure already authorize. A deviation already recorded in a done file with `Accepted: no` is listed once as one `open deviation` line, never as a finding.
5. **Parallel when independent.** Backend and frontend reviews of one plan, or per-task reviews of different repos, launch in the same step. The final review of a feature is one `code` reviewer per touched role, launched in one message together with the `security` and `ux` reviewers when `agent-workflow` §4b calls for them.
6. **Model.** `opus` with `effort: high` by default (`<plugin-root>/skills/agent-workflow/references/models.md`). `models.review` in `AGENTS.md` overrides it: a named model is used as written, `inherit` passes no `model`. A smaller, faster model only when the user names it there; never fall back to one silently.
7. **Batch.** The reviewer makes all the reads it already knows it needs in one response, as several tool calls, then only the reads a finding depends on.

## Arnfar platform mode

When `arnfar-platform` applies (see its section 1), its section 6 overrides this file for `code` mode: the reviewer runs on `model: "opus"` with effort `high` (no `models.review`, never a smaller model; Opus unavailable means `BLOCKED`), the brief names the candidate id and never includes the writer's summary or `Standards check`, the report ends with one verdict line (`APPROVE`, `CHANGES-REQUIRED` or `BLOCKED`), and a fix is re-checked by a delta review from the same reviewer, not by the orchestrator. `profile` mode does not run there. `plan` and `handoff` modes read the handoff folder `<workspace>/plans/<YYYY-MM-DD>-<feature>/`.

## Modes

Read only the file of the mode you run (resolve skills with `bash <plugin-root>/tools/resolve-skill.sh`), nothing else from this folder:
- `profile`: `<plugin-root>/skills/review-standards/modes/profile.md` (no sub-agent; mechanical checks)
- `plan`: `<plugin-root>/skills/review-standards/modes/plan.md` (no sub-agent; mechanical checks)
- `handoff`: `<plugin-root>/skills/review-standards/modes/handoff.md` (fresh sub-agent)
- `code`: `<plugin-root>/skills/review-standards/modes/code.md` (fresh sub-agent)
- `security`: `<plugin-root>/skills/review-standards/modes/security.md` (fresh sub-agent; a gate when `agent-workflow` §4b says so, otherwise on request)
- `ux`: `<plugin-root>/skills/review-standards/modes/ux.md` (fresh sub-agent; a gate for a new customer-facing screen, otherwise on request)
