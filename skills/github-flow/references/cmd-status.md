# `/github-flow status`

Read this when the user asks for the current or the next version, or what is waiting to be released. `SKILL.md` of this skill holds what applies to every command: what is never done without being asked, the commit format and Preflight. Read it first; its rules hold here too.

`scripts/next-version.sh --verbose` — latest tag, commits since, their types,
the version if released now. Name any unparseable commit.

With a `develop` branch, check drift both ways:

```bash
git log --oneline origin/main..origin/develop   # waiting to be released
git log --oneline origin/develop..origin/main   # must be empty
```

A non-empty second list means something reached production without passing
through test — usually an urgent fix on `main`. Say so prominently and
recommend merging `main` back into `develop` first. This is what makes fixed
bugs reappear.
