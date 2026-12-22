# `/github-flow init`

Read this before running `/github-flow init` (a repo that is not wired yet, or a refresh of its files). `SKILL.md` of this skill holds what applies to every command: what is never done without being asked, the commit format and Preflight. Read it first; its rules hold here too.

Run `<skill-dir>/scripts/init-repo.sh`. It copies the calculator, CI, PR
template and lint; seeds the first tag; applies branch protection. Detects
platform from the remote (`--github` / `--gitlab`), solo vs team from commit
authors (`--solo` / `--team`), and a `develop` branch (which prevents forcing
squash). `--no-ci` for manual deploys, `--dry-run` to preview, `--update` to
refresh files only. Re-running is safe.

On GitHub without `--no-ci`, when the workspace `AGENTS.md` has `repos:` and the repo has no `.github/workflows/ci.yml`: offer `assets/ci.yml` beside `release.yml` (a pull-request check with one job per role whose `path:` is in this repo, running that role's `verify:`), and write it, every placeholder filled as the header of that file says, only after the user's yes.

Afterwards tell the user plainly that `references/breaking-changes.md` was
written from a generic stack and needs a pass by someone who knows this repo's
real consumers.
