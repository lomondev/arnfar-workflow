# `/github-flow start <issue>`

Read this before running `/github-flow start`, and when the user asks which branch to make for an issue, a plan or a hotfix. `SKILL.md` of this skill holds what applies to every command: what is never done without being asked, the commit format and Preflight. Read it first; its rules hold here too.

Base branch: **`develop` by default** (or `main` if the repo has no `develop`).
**Switch to `main` instead when the user says "hotfix," "production is down,"
"prod is broken," or anything describing a live incident** — do not wait for
them to also spell out "branch from main." A hotfix branching from `develop`
would carry unreleased work into production; recognizing the situation from
words like `hotfix` / `production down`, not just an explicit branch name, is
what actually prevents that.

State which base you used and why, so a wrong guess is caught immediately:
"branching from `main` — this sounds like a live incident" or "branching from
`develop`, the default."

Read the issue, confirm the chosen base is current, classify the type, create
the branch, report it. If the issue mixes a fix and a feature, propose
splitting — one branch, one type. If the tree is dirty, stop and show what is
uncommitted rather than stashing.

An issue label (`bug`, `feature`) is a useful hint for the type, but the
prefix is what sets the version — if the label says `bug` and the work is
actually a new capability, say so and use `feat:`. Testers label from their
point of view, not the calculator's.

Accepts a plan or spec file instead of an issue number. Then: assess breaking
impact, how many branches it should be, whether it needs a migration or env
var, and whether it touches another repo — **before** creating anything.
