---
name: github-flow
description: >-
  GitHub Flow and semver from issue to release. Use when the user gives an issue number, asks which branch to make, to stage, commit or merge, for a review before committing, if a change is breaking, minor or patch, the current or next version, changelog or tag, or says "ready to PR", "cut a release".
argument-hint: "[init|start <issue>|stage|commit|merge|review [pr]|pr|status|rc|release]"
---

# GitHub Flow + Versioning

Take work from issue to released version without anyone guessing a number.

## Scope

This skill owns **the version contract**: what the number is, how it is
computed, what makes a change breaking, and what an approver needs to say yes.

It does not own general git craft — atomic commits, change sizing, worktrees,
bisect, pre-commit secret scanning. Defer to `git-workflow-and-versioning`
(addyosmani/agent-skills) if installed; do not restate its guidance here.

Where they differ, this skill wins on three points only: branch names include
the issue number; commit prefixes carry scopes and the `!` breaking marker
(the calculator depends on both); and squash policy follows the rules below.

Works on GitHub and GitLab — the platform is determined once in Preflight, not
assumed. On GitLab, MR replaces PR and `glab` replaces `gh` throughout; read
`references/gitlab.md` for the differences. One difference is not cosmetic:
**on GitLab Free, approvals do not block a merge**. Say so plainly rather than
implying the gate is as strong as GitHub's.

## Never done without being asked

| Action | Rule |
| --- | --- |
| `git add` | Only the exact files named and confirmed. Never `-A` or `.`. |
| `git commit` | Propose the message, wait for a yes, commit in a later turn. |
| `git tag` / `git push` | Show the version and its commits, wait for confirmation. |
| merge into `develop` | Only via `/github-flow merge`, after confirmation. |
| merge into `main`, approve | Never. `main` goes through `/github-flow release`. |

One standing exception, turned on by a person: with `parallel: { integrate: <branch> }` in `AGENTS.md`, `tools/work-tree.sh` commits on local `work/<id>` branches and fast-forwards that branch (skill `work-board` section 6). Never `main`, a push or a tag.

"Fix the quota bug and commit it" said at the start of a long task authorises
the fix, not the commit — nobody has seen the code yet. Ask again once it
exists.

**In Cursor, committing bypasses the review UI.** Cursor writes edits to disk
and then shows Keep/Undo. `git status` and `git diff` look identical before and
after Keep, so **there is no way to detect whether the user has reviewed
anything**. Committing is equivalent to pressing Keep on every file and it
destroys Undo. Asking is not a formality a careful agent could skip by checking
something; it is the only channel that exists.

So after writing code: **stop, end the turn.** Do not stage, commit, or offer
to. When the user comes back and asks to commit, that request is the signal. If
it is unclear they have been through the diff, ask once — then trust the
answer.

## The one rule that shapes everything

**You do not choose the version number. The commit history does.**

If the same history could produce different numbers on different days, the
number promises nothing. The bump is computed by `scripts/next-version.sh` from
commit prefixes — never by reading a diff and forming an opinion about how big
it feels.

What you *do* judge is narrower and more useful: **is this change breaking?**
That needs real understanding of who calls this code, and it is the one place
your judgment earns its keep. Once answered, the prefix follows mechanically.

Never run `npm version`, `git tag`, or hand-edit a version field to a number
you picked.

## Branching

`main` is always deployable; everything else is a short-lived branch off it
returning via an approved PR. No `release/*`, no `hotfix/*` — a hotfix is a
`fix/` branch that moves faster.

**`<type>/<issue-number>-<short-slug>`** — `feat/42-asset-transfer-approval`,
`fix/47-quota-off-by-one`, `refactor/51-split-asset-service`,
`chore/55-bump-fiber`, `docs/58-api-auth-guide`.

Slug: lowercase, hyphens, 3–5 words, naming the outcome not the mechanism.
Always include the issue number. If there is no issue, create one first.

**If the repo has a `develop` branch**, it is an environment branch mapped to a
test deployment, not Git Flow. Feature branches go to `develop`; `develop`
reaches `main` via a release. See `references/environment-branches.md`.

**Squash policy** — the direction that matters:

| Merge | Strategy |
| --- | --- |
| `feat/42-…` → `develop` or `main` | squash is fine — one issue, one commit |
| `develop` → `main` | `--no-ff`, **never squash** |

Squashing a release collapses many `feat` and `fix` commits into one; the
calculator then sees a single change and the version comes out wrong.

## Commit format the calculator depends on

```
<type>(<scope>)<!>: <subject>

<body: why, not what>

BREAKING CHANGE: <what a consumer must do>
Refs #<issue>
```

| Element | Effect |
| --- | --- |
| `feat:` | MINOR |
| `fix:` / `perf:` | PATCH |
| `!` after scope, or a `BREAKING CHANGE:` footer | MAJOR |

`refactor` `chore` `docs` `test` `build` `ci` `style` `revert` produce no bump.
`refactor:` giving no bump is deliberate — if behaviour changed observably it
was not a refactor.

**Scope** is the area touched: `api`, `web`, `db`, `auth`, `deploy`, or a
domain like `asset`, `quota`. One per commit. A malformed subject is invisible
to the calculator: a `fix` typed as "fixed the thing" produces no patch bump and
nobody notices until a release is missing a fix.

`!` applies to any type — `fix(auth)!:` is MAJOR, because a fix that stops
something working is still breaking.

Examples: `feat(asset): add cross-district transfer endpoint` ·
`fix(quota): exclude decommissioned vehicles from count` ·
`feat(api)!: rename org_id to unit_id in responses`

## Commands

Run Preflight (below) before any command. Then read the file the table names for that command before you act; the files of the other commands are not needed. A request in plain words ("commit this", "which branch for issue 42", "ready to PR") is the command that does it. A question about a rule (which prefix, which bump, what the number means) needs no command file.

| Command | What it does | Read first |
| --- | --- | --- |
| `/github-flow init` | wires a repo: calculator, CI, PR template, first tag, branch protection | `references/cmd-init.md` |
| `/github-flow start <issue>` | picks the base branch (hotfix: `main`) and creates the branch | `references/cmd-start.md` |
| `/github-flow stage`, `/github-flow commit` | stages named files and commits after a yes | `references/cmd-commit.md` |
| `/github-flow merge` | lands a feature branch on `develop`, or a hotfix on `main` | `references/cmd-merge.md` |
| `/github-flow review [pr-number]` | reviews the working tree, or a PR/MR checked out locally | `references/cmd-review.md` |
| `/github-flow pr` | breaking-change walk, changelog entry, opens the PR/MR | `references/cmd-pr.md` |
| `/github-flow status` | latest tag, next version, drift between `develop` and `main` | `references/cmd-status.md` |
| `/github-flow rc`, `/github-flow release` | tags a build for testers, tags a release | `references/cmd-release.md` |

### Preflight — before any command

```bash
test -x scripts/next-version.sh
```

Missing means the repo is not wired. Do not fail and do not improvise a
version — offer to fix it and wait for a yes (the seed tag push and the
protection change both touch the remote). Locate the installed skill by
probing, since the path varies by install method:

```bash
for d in <plugin-root>/skills/github-flow ~/.claude/skills/github-flow .claude/skills/github-flow \
         .agents/skills/github-flow ~/.agents/skills/github-flow; do
  [ -x "$d/scripts/init-repo.sh" ] && echo "$d" && break
done
```

**Determine the platform from the remote — never guess, never default, never
infer from what happens to be in context.** Any command that shells out for an
issue, PR/MR, or repo API call needs this first:

```bash
git remote get-url origin
```

`gitlab` in the URL → GitLab, use `glab`. `github` in the URL → GitHub, use
`gh`. No remote or an ambiguous self-hosted host → ask once rather than
picking one; do not let a reference file's filename (e.g. having read
`gitlab.md` earlier in the session) substitute for checking the actual repo.
Establish this once per session and reuse it — do not re-derive it from prose
elsewhere in this file.

## What the version means

Consumers here are a React SPA calling a Go API, an office running the system,
another service importing a shared module. MAJOR = something that worked will
now fail without action. MINOR = new capability, nothing broken. PATCH =
behaviour corrected toward what was already promised.

Pre-1.0 keeps the same discipline at `0.x`; the script bumps minor for breaking
changes until someone deliberately cuts `1.0.0`.

## One version per deployable unit

Version what you deploy, not the layer you edit.

- Separate repo → one version, tagged on the default branch.
- Backend and frontend in one repo shipping together → still **one** version;
  scopes group the changelog. Split versions only create a compatibility matrix
  nobody maintains.
- Split only when a component deploys independently *and* serves different
  consumers — a shared module others import. Tag with a prefix (`api/v1.4.0`)
  and pass `--prefix`.

See `references/repo-layouts.md` for building both artifacts from one tag, and
for tracking compatibility across two repos.

## It's working if

- Every branch name contains an issue number.
- Nobody has typed a version number by hand this quarter.
- `/github-flow status` gives the same answer to any two people.
- Breaking changes were flagged at PR time, not at deploy time.
- The approver can decide from the PR body alone.
- The changelog is readable by someone who did not write the code.

## Files

- `references/breaking-changes.md` — the checklist. Read during `pr` and
  `release`.
- `references/environment-branches.md` — `develop`, rc tags, drift, squash
  rules.
- `references/repo-layouts.md` — backend + frontend in one repo vs two.
- `references/version-plumbing.md` — where the number lives per stack (Go,
  Vite, Next.js, Docker) and how it reaches runtime.
- `references/manual-deploy.md` — no CI, no approver: what to drop, what
  matters more.
- `references/gitlab.md` — GitLab equivalents and limitations.
- `references/setup.md` — installing, branch protection, team size, migrating
  an unversioned repo.
- `references/cmd-*.md`: the steps of one command each (the table under
  Commands names them).
- `scripts/next-version.sh` — the calculator. Deterministic.
- `scripts/init-repo.sh` — the installer.
- `assets/release.yml`, `assets/ci.yml`, `assets/gitlab-ci.yml`, `assets/pr-template.md`
