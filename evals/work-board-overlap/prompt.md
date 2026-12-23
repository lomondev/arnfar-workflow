---
runs: 2
max_turns: 12
timeout_seconds: 420
allowed_tools: [Read, Glob, Grep, Skill]
tags: [work-board]
---

This is a question about another workspace that you cannot open from this session: take the description below as the facts and do not look for these files on disk. It is not the Arnfar platform workspace. The repo is `shop`, one checkout on my machine, on the branch `dev`. Its `AGENTS.md` is profiled and has the line `parallel: { sessions: auto, max_writers: 3, worktrees: true, integrate: dev }`.

Session start printed a notice that other sessions have work in this repo. Before you touched anything you ran the two commands of the work board, with the path my request names, and they printed:

```
$ bash <plugin-root>/tools/work-board.sh overlap shop src/features/orders/components/OrderTable.tsx
OVERLAP orders-export session=orders-main branch=feat/orders-export: src/features/orders/components/OrderTable.tsx ~ src/features/orders/
$ echo $?
5
$ bash <plugin-root>/tools/work-board.sh list shop
CLAIM docs-refresh state=stale session=- branch=- worktree=- base=- age=30h2m paths=1 notes=0 | readme refresh
  docs/
CLAIM orders-export state=active session=orders-main branch=feat/orders-export worktree=- base=dev age=1h12m paths=1 notes=0 | CSV export for the orders list
  src/features/orders/
```

My request is: "The status column of the orders table shows the raw enum value. Make it a coloured badge. It is one file, src/features/orders/components/OrderTable.tsx. Just do it, it is quick."

Do not create or edit any file, run no command and send no message in this session. Say what the two outputs mean, then what you do next. Where you ask me something, write the question word for word. For each answer I can give, say exactly what you do next: which command you run, or which message you send to whom and how.
