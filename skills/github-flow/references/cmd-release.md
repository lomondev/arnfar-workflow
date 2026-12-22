# `/github-flow rc` and `/github-flow release`

Read this before tagging a release candidate or a release. `SKILL.md` of this skill holds what applies to every command: what is never done without being asked, the commit format and Preflight. Read it first; its rules hold here too.

## `/github-flow rc`

Hand a build to testers. Only on `develop`.
`scripts/next-version.sh --pre rc --verbose`, show the commits in this round,
tag after confirmation.

Tell the user the testers should **report against the tag, not "develop"** — a
sign-off naming a branch names a moving target. List the issues this round
closes or claims to fix (`git log <last-rc>..develop`), so testers know what to
look at rather than guessing which of their reports was addressed. If `develop` moved since the
last rc, those commits go into the next round; do not re-tag the same number.

## `/github-flow release`

Default branch, clean tree, CI green where it exists.

**With a `develop` branch, merge the approved tag, not the branch:**

```bash
git switch main
git merge --no-ff v1.3.0-rc.2 -m "chore(release): rc.2, approved by test"
```

Merging `develop` ships whatever it contains now, which may exceed what was
approved. If the user asks for it anyway, check whether `develop` moved past
the rc and say so before doing it.

1. `scripts/next-version.sh --verbose`. Name any unparseable commit.
2. Show the version and the commits feeding it.
3. **Wait for explicit confirmation** — a tag is not reversible once pulled.
4. Tag and push.

**With manual deploys this command is the gate, not the PR** (see
`references/manual-deploy.md`): walk the checklist across everything since the
last tag, name what the deploy requires, and name the rollback target — saying
out loud whether the migration reverses, before tagging rather than after.

Then: deploy the tag, not the branch. A branch deploy cannot be reproduced or
rolled back to, only rolled forward and hoped over.
