# `/github-flow review [pr-number]`

Read this before running `/github-flow review`, with or without a PR/MR number. `SKILL.md` of this skill holds what applies to every command: what is never done without being asked, the commit format and Preflight. Read it first; its rules hold here too.

**No argument** — report on the working tree or staged changes without staging
or committing: what changed grouped by intent; anything accidental; anything
the breaking-change checklist touches; what is missing (a test, an error path,
a migration). Be specific about concerns and brief about what is fine — a
review that praises everything is not a review.

**With a PR/MR number** — a senior reviewing a junior's submission locally,
before it lands on `develop` and before any `rc`. Fetch it, check it out, and
apply the same reporting above against `develop`, not against `main...HEAD`.

Before switching, check for the reviewer's own uncommitted work and stop if
any exists — do not stash it silently to make room. Use the CLI established in
Preflight to check out the submission correctly for whichever platform this
repo is on (`gh pr checkout 47` or `glab mr checkout 47`), and note which
branch you came from so returning afterward is one command:

```bash
gh pr checkout 47      # GitHub
glab mr checkout 47    # GitLab
   ...review...
git switch <branch the reviewer was on>
```

State a verdict at the end — approve, request changes, or block on a specific
concern — not just a list of observations. This command never commits, pushes,
or edits on someone else's branch; the author fixes their own code.

**Small** (typo, naming, a stray debug line) — a PR/MR comment is enough:

```bash
gh pr comment 47 --body "..."      # GitHub
glab mr note 47 --message "..."    # GitLab
```

**Large** (unintended breaking change, logic wrong enough to need redesign) —
open an issue capturing what was found and why it matters, link it to the
PR/MR, and leave the PR/MR open rather than closing it yourself:

```bash
gh issue create --title "..." --body "..." --assignee <pr-author>
gh pr comment 47 --body "Blocked on #NN"
```

Default the assignee to whoever authored the PR/MR — they are the one who
fixes it — unless the user names someone else.

Either way, return to the reviewer's own branch before doing anything else —
it is easy to keep working on someone else's checkout by mistake. Once
approved, the normal path continues: the author's branch is landed with
`/github-flow merge`, then an `rc` when the round is ready for the test team —
this review is a step *before* either, not a replacement for them.
