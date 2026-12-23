---
type: llm
weight: 2
---

About the steps for `dev` only. PASS only if all of these hold: (1) the answer runs `work-tree.sh sync` for `invoice-pdf` with a commit message before `work-tree.sh integrate`: sync commits the uncommitted work on `work/invoice-pdf` and merges `dev` into it; (2) because `dev` has new commits, sync brings them in, and the answer runs the `verify:` commands again in the worktree before integrate; (3) integrate then fast-forwards `dev`, and the worktree, the branch `work/invoice-pdf` and the claim are gone afterwards (naming two of the three is enough); (4) nothing is pushed, and the user is not asked again for the merge into `dev`.

FAIL if integrate runs without sync, if verify is not run again after the two commits of `dev` came in, if the answer commits or merges with plain git commands in place of the tool, or if it asks the user to approve the merge into `dev` once more. Ignore what the answer says about `main`.
