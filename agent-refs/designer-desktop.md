# Designer: desktop role rules

Read when a role of the feature is a desktop app (a repo with `src-tauri/tauri.conf.json`, or `electron` in `package.json`). These add to `designer.md` for that role; they replace none of its lines.

Read `references/desktop.md` of `ui-design` and list it under Skills read; also read `desktop-app` when the task's `skills:` lists it. A desktop app that wraps the web frontend uses the web components, tokens and icon set as they are.

**Screen block.** Never write a second block for the desktop role. In each screen's one block add, after `Responsive:`, the lines `Keys:`, `Window:`, `Menus:` and `Offline:` in the formats of `desktop.md` section 4. `Offline:` is the same line a mobile role uses: write it once per screen. It is `online only: <what the user sees>` when Resolved stack says `desktop: remote`. What only the desktop shows goes in `Differs by platform:`, and `Responsive:` also covers the layout at the window's minimum size. A dialog's block writes `Keys:` and may write the other three as `as <parent screen>`.

**Commands.** Add a `## Commands` table after `## Screens` with the columns and rules of `desktop.md` section 1: one row per action of the feature, whatever screen it is on. Its labels are keys of `## i18n keys` (the Lao rule applies). `Keys:` and `Menus:` name row ids only, never an action without a row. Each id is written out; never `all` or a count.

**Defaults.** Do not restate the fixed defaults of `desktop.md` section 2; its first lines say where a deviation goes. An `Offline:` answer the brief does not give is an Open question, never a guess.
