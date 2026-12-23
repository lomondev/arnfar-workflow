# `/github-flow merge`

Read this before running `/github-flow merge` (a feature branch to `develop`, or a hotfix to `main`). `SKILL.md` of this skill holds what applies to every command: what is never done without being asked, the commit format and Preflight. Read it first; its rules hold here too.

Land a feature branch on `develop`. **Refuse if the target is `main`**, with
one exception: a hotfix branched from `main` (see `start`) merges to `main`
first, skipping `rc` — production is already broken, and a QA round is not the
priority. `/github-flow release` still runs immediately after, to tag and
deploy.

**A hotfix is not done at that point.** The same fix must also reach
`develop`, or it disappears the next time `develop` is released — the classic
way a fixed bug comes back. Do this right after production is stable, as a
second, ordinary `/github-flow merge` targeting `develop`. Say this out loud
as a remaining step rather than letting the user assume the incident is
closed.

1. Confirm the tree is clean and the current branch is a feature branch.
2. **Decide squash from the branch's commit subjects**, do not ask:
   - one commit → no squash, nothing to gain
   - every subject parses as a conventional commit and names a real step →
     no squash, keep them; they are useful to `git bisect` later
   - any subject fails to parse, or is noise like `wip`, `fixup`, `typo`,
     `address review comment` → squash into one conventional commit, composed
     from the combined diff
3. State the decision and the resulting message, then **wait for a yes**.
4. `git switch develop && git pull`, merge, push, delete the merged branch.

`--no-ff` when keeping commits, so the branch's shape stays visible in history.
`git merge --squash` plus a single commit when squashing.

Finish by reporting drift, which is what tells the user whether it is time to
hand a build over:

```bash
git describe --tags --match 'v*-rc.*' --abbrev=0   # last rc
git log --oneline <last-rc>..develop               # since then
```

Say it plainly — "develop is now 3 commits ahead of v1.3.0-rc.1" — and stop.

**Whoever opened the issue closes it.** An issue the user wrote themselves can
be closed on merge — offer it. An issue a tester opened must stay open until
they have retested and closed it: closing it announces on their behalf that
the problem is gone, before they have looked. Set a `needs-retest` label
instead, so they know it is their turn.

**Work the work board merged.** With `parallel: { integrate: <branch> }` in `AGENTS.md`, the skill `work-board` fast-forwards accepted `work/<id>` branches into that branch, locally, with no question per merge. Nothing of it is pushed. Pushing that branch, a PR/MR from it and `main` (through `/github-flow release`) stay the person's request, made here.

**Do not tag.** An rc is a handoff to people; deciding a build is ready for
testers is a separate decision from merging code. Tagging every merge produces
rc.1, rc.2, rc.3 from three features and leaves the test team unsure which
build they were asked to look at.
