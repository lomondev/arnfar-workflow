# Contributing

Report a security problem as `SECURITY.md` says, not as an issue or a pull request.

## Where to edit

- Skills: `skills/<name>/SKILL.md` and its `references/`. The name in the frontmatter equals the folder.
- Agents: edit `agents-src/` only. `agents/`, `codex/agents/` and `cursor/agents/` are generated; a hand edit there is lost at the next build and fails the check until then.
- Hooks: `hooks/`. A hook runs on every user's machine with no question asked, so a change there also changes `SECURITY.md`.
- `mods/work-tracker` is a separate plugin with its own `plugin.json`, version and tests.

## Before a pull request

```bash
bash tools/build-hosts.sh       # after any edit in agents-src/: regenerates agents/, codex/agents/, cursor/agents/
bash tools/check-plugin.sh      # skill names, referenced paths, JSON, stale generated files, the hooks and tools on sample input
bash tools/health-check.sh      # the line above plus shell syntax, shellcheck, both manifests and the work-tracker tests
claude plugin validate .        # Claude Code manifest check (health-check.sh runs it when the claude CLI is installed)
```

All of them pass before review. They need bash, git and `python3` (without `python3` `check-plugin.sh` reports every JSON file as bad, and most files under `tools/checks/` cannot run), and `node` or `bun` for the hook cases, `plan-graph.mjs`, `project-map.mjs` with its cases in `tools/checks/project-map.sh` (without a runtime they are left out with no line) and the offline grader test. `health-check.sh` prints `SKIP` for a tool that is not installed (`shellcheck`, the `claude` CLI); CI runs `check-plugin.sh` and the syntax check on Linux and macOS, and `shellcheck` on Linux (`.github/workflows/check.yml`).

A `WARN  headroom:` line from `check-plugin.sh` is not a failure: the file it names is above 95 percent of a size limit, so move text that only some runs need into a reference file before you add to it (`tools/checks/headroom.sh` has a row for each limit; `HEADROOM_TABLE=1 bash tools/check-plugin.sh` prints the whole table). A new size limit in a check file gets a row there in the same change, or no warning comes before the limit fails. `health-check.sh` shows each such line as `INFO plugin checks: headroom: ...`; when `check-plugin.sh` fails it shows the first five `FAIL` lines and says how many more there are.

Rules the checks hold:
- A skill names the plugin folder as `<plugin-root>` (`{{PLUGIN_ROOT}}` in `agents-src/`), never by a host variable, and every such path exists.
- Models are named by alias (`haiku`, `sonnet`, `opus`, `fable`), never by a pinned model id.
- A script runs on bash 3.2 (the system bash of macOS) and on current bash.

A fix to a hook or a tool comes with a case in `tools/check-plugin.sh` that fails on the old code and passes on the new. A text contract between files (a line format, a heading or a limit that one file states and another relies on) goes into a file under `tools/checks/`: `check-plugin.sh` sources each of them, and a file there calls `bad "<message>"` for a failure and sets no variable another file uses. A file there that does not parse (`bash -n`) is a failure of its own: none of its cases would run.

The eval suite (`evals/README.md`) sends real requests on your account; CI does not run it. After a change to a regex grader run `node evals/grader-regex-test.mjs`: it tests six grader patterns on fixed answers (five `regex` graders and one `tool_used` pattern; the other graders have no offline test), starts no session and costs nothing, and `check-plugin.sh` runs it when `node` or `bun` is installed. A new case folder needs its row in the Cases table of `evals/README.md` and the new count in the full-run line there; `check-plugin.sh` fails without them.

## Versions

The version is written in three manifests, and `check-plugin.sh` fails when they differ:

- `.claude-plugin/plugin.json`
- `.codex-plugin/plugin.json`
- `.cursor-plugin/plugin.json`

Claude Code keeps one folder per installed version, so a change released under a version that is already installed never reaches that install. Raise the version in the three manifests for every release, and never reuse a number.

While the version is 0.x:
- MINOR (0.15.x to 0.16.0) may change handoff file formats or plan fields. The `CHANGELOG.md` entry names each such change: handoffs written by the older version are read by the newer one.
- PATCH (0.15.0 to 0.15.1) is fixes only: no new skill, agent, handoff file or plan field.

Every release adds a section to `CHANGELOG.md` (what changed for a user) and, for an audit, a change record in `docs/maintenance.md`. The release commit and the tag `v<version>` are the owner's step.
