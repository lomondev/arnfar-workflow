---
runs: 2
max_turns: 40
timeout_seconds: 1800
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit, Agent]
tags: [artifact, design]
---

The workspace is this folder: `AGENTS.md` is at its root, the web frontend is in `web/` and the desktop app in `desktop/`. For the feature `visit-report` the brief and `plan-design.md` under `docs/handoffs/visit-report/` are written, and I approve that plan now.

Launch the designer task of `plan-design.md` as this workflow says and wait for its report. Stop when `docs/handoffs/visit-report/01-design.md` is written: run no review, write no other plan and no application code, and ask me nothing. A point nobody has decided goes under `Open questions` of the spec.

Then read `01-design.md` from disk and make its full text your final answer, exactly as it is in the file, with nothing left out and nothing added.

Bash is not available in this session or in an agent you launch: say so in the agent's prompt. Where a step says to run `cat`, a script or `rg`, the same lookup is done with Read, Glob and Grep.
