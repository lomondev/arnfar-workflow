# `/github-flow stage` and `/github-flow commit`

Read this before staging or committing anything. `SKILL.md` of this skill holds what applies to every command: what is never done without being asked, the commit format and Preflight. Read it first; its rules hold here too.

## `/github-flow stage`

Stage a reviewed set of files. Useful when splitting a branch's changes into
several commits.

1. List the files you would stage, grouped by intent, with a one-line reason
   for the grouping. Name every path — **never `git add -A`, `git add .`, or a
   bare directory**, which sweep in things nobody looked at.
2. Wait for a yes, then run `git add` with exactly that list.
3. Say what remains unstaged, so the next commit is obvious.

Do not print a command for the user to paste. Once they have reviewed and said
yes, retyping it themselves adds nothing.

## `/github-flow commit`

**A separate turn from writing code. Always.** Never commit in the turn that
produced the code, and never stage in that turn either.

If nothing is staged, do not stop at a file list. Propose the files **and** the
message together and ask once — a single yes then covers both, and the user
confirms the same decision they would have confirmed twice:

> These 11 files are the approval screen. Stage them and commit as
> `feat(web): add transfer approval screen`?

The gate is that a human said yes to a specific set of files with a specific
message. It is not that they typed `git add` with their own hands. If the user
has said they will stage themselves, respect that for the rest of the session
and go back to listing only.

Once staged:

1. Read `git diff --staged`, summarise what changed. Write the message from the
   diff, not from what the issue asked for — issues drift, diffs do not.
2. Flag anything unintended: a stray file, debug output, a commented block, a
   secret-shaped string, unrelated formatting churn.
3. Show the message and **wait for a yes** before running `git commit`.

On a repo with no reviewer and no CI, this is the only review the change ever
gets.
