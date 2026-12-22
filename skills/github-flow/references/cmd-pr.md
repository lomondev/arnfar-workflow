# `/github-flow pr`

Read this before running `/github-flow pr` (the user says the branch is ready for a PR/MR). `SKILL.md` of this skill holds what applies to every command: what is never done without being asked, the commit format and Preflight. Read it first; its rules hold here too.

**Write it for the approver, not the author.** They did not write this code and
have none of your context.

1. Walk `references/breaking-changes.md` against `git diff main...HEAD`.
2. If anything trips, the commit needs `!` and a `BREAKING CHANGE:` footer.
   Amend it.
3. Run `scripts/next-version.sh` for the resulting version.
4. Add the `CHANGELOG.md` entry now, while the impact is fresh — Added /
   Changed / Fixed / Deprecated / Removed / Security, phrased around user
   impact. Reconstructing it later from commit archaeology loses half.
   **Leave out fixes for bugs that never reached users** — a defect found and
   fixed within the same release cycle is invisible from outside, and listing
   it makes the changelog read as though something broke when nothing did.
5. Open the PR from `assets/pr-template.md`, stating current → next version.
   Check off migration/env/deploy boxes automatically when the diff doesn't
   touch those areas — a frontend-only PR should never make the reader wonder
   about a database migration that plainly isn't there.

Three things the approver cannot get anywhere else: **what breaks and for
whom** (a named consumer, not a reflexive "nothing"), **what deploying
requires** (migration, env var, restart), **how to verify** (what to click and
what should come back — not "run the tests").

Never mark a section satisfied without checking it. One box ticked unchecked
and the approver stops trusting all of them. Do not merge.
