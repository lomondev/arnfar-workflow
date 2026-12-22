## Mode: profile (no sub-agent; mechanical checks)

Run once, before showing `AGENTS.md` to the user. Report each as pass or fail:
1. Every `path:` under `repos:` exists (`test -d`).
2. Every `verify:` command comes from a real source: each `make <target>` is a target in that repo's `Makefile`; each `<pm> run <script>` is a key under `scripts` in that repo's `package.json`; a `bunx` or `bun test` line matches a repo with a `package.json`; a `cargo` command with `--manifest-path <file>` matches when that `Cargo.toml` exists (the path counts from that repo's `path:`, where `verify:` runs). Name the source for each.
3. No role name appears twice under `repos:` and no two roles share the same `path:`, no role's `path:` is an `ignore:` folder or lies inside one, and `agents:` has no `backend` or `database` when there is no backend role, and has `database` when it has `backend`.
4. No library versions are stored, and the file is at most 30 lines.
5. Every `conventions:` line has evidence (for a JSON naming rule: the count of `json:"x_y"` versus `json:"xY"` tags in the backend) or the user stated it.
6. If a `Domain:` line is present, its value is `government`, `business` or `mixed`.
7. If a `Sector:` line is present, it is one line of at most 4 words, and the user confirmed it.
8. If a `Database:` line is present, its value is `postgres`, and the backend's `package.json` depends on `drizzle-orm` and `postgres` when a backend repo exists.
9. If a `Design:` line or a `design:` key in a repo entry is present, each path in it exists (`test -d`) and none of them is listed in `ignore:` or lies inside an ignored folder.
10. Every frontend role (a repo whose `package.json` contains `react` or `next`) has a `note:` that starts with `customer app`, `staff back office`, `public self-serve`, `official service` or `mixed:`, before the first `;`. A missing `note:` or any other opening words fails.
10m. Every mobile role (Expo: a repo whose `package.json` has `expo`) has a `note:` that starts with the same words as check 10, and `agents:` lists `mobile` (its `verify:` is `bunx tsc --noEmit` plus `bun test` or the repo's `typecheck` script).
10d. Every desktop role (a repo with `src-tauri/tauri.conf.json`, or with `electron` in the dependencies of its `package.json`) has a `note:` that starts with the same words as check 10, and `agents:` lists `desktop`. Its `verify:` comes from a real source as in check 2.
11. If a `pipeline:` line is present, it reads `pipeline: { approve: <value> }` with the value `each`, `once` or `auto` and no other key. With a `team:` block in the same file and a value other than `each`, add the note `pipeline: ignored (team mode)` to the report; that is not a fail.
12. If the `Design:` line has a `tokens:` path, the file exists and is not inside an `ignore:` folder.
