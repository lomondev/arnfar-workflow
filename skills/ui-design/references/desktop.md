# Desktop (commands, windows, pointer and keyboard)

Read only when a feature has a desktop role (a repo with `src-tauri/tauri.conf.json`, or `electron` in `package.json`). A design system's own rules win (section 0 of `SKILL.md`). Look and components stay the design system's, as on the web; the platform decides only window chrome, menus, shortcuts and system dialogs. Layout by width stays in `responsive.md`. `W` marks WCAG 2.2 (`accessibility.md`).

## 1. The Commands table
A feature with a desktop role has one `## Commands` table in `01-design.md`. Every action is one row:

| id | label lo / en | menu path | shortcut mac / win-linux | context menu on | toolbar | enabled when |
|---|---|---|---|---|---|---|
| `leave.save` | ບັນທຶກ / Save | File > Save | Cmd+S / Ctrl+S | none | yes | the form has unsaved changes |

Rules the table enforces:
- **One source.** Menu bar, context menus, toolbar and shortcuts are built from these rows. The id is `<feature>.<action>` and never changes.
- **Every action has a menu path.** A context menu or toolbar only repeats menu actions.
- **Shortcuts.** Cmd on macOS, Ctrl on Windows and Linux, both written. Never one the system or the standard Edit menu owns (copy, paste, undo, close, quit), never a single character without a modifier (W 2.1.4). `none` is allowed for a rare action.
- **Disabled, not hidden.** An action that cannot run now stays visible and disabled; `enabled when` states the condition.
- **Labels.** `lo` and `en` from the i18n keys; title-style capitals in `en`; `…` at the end when a dialog follows; submenus one level deep; destructive items last.

## 2. Fixed defaults
These hold without a spec line. A deviation (a custom title bar, for one) goes in the screen's `Window:` line with its reason, and under `Open questions` as a decision for the user.
- **Window chrome:** native title bar and controls; the title names the section or document, not the app.
- **Size and position:** restored at the next start; `Responsive:` covers the layout at the minimum size.
- **Single instance:** starting the app again brings the open window to the front.
- **More defaults** are in `desktop-extras.md` (beside this file): read it before a screen uses a second window, a tray, a notification, drag and drop or a shortcut that works outside the app, or a row starts a top-level menu the app does not have yet.

## 3. Pointer and keyboard
- Targets at least 24 by 24 CSS px (W 2.5.8). Control and row heights come from the design system; where it is silent, controls 32 px and table rows 32 to 36 px (`team default`). A touch screen keeps section 3 of `responsive.md`.
- Hover may add information (a tooltip, row actions), never the only way to it: keyboard focus shows the same.
- Tables stay tables at every window width, with resizable columns. Dialogs are centred in the window, or the system dialog for opening and saving files. Navigation is a sidebar plus the menu bar: no bottom bar, no bottom sheet.
- Every action is reachable without a pointer. Every frequent action has a shortcut, shown next to its menu item.
- Arrow keys move inside a table, list or menu. Esc closes the top dialog or menu and never discards typed data unasked. Enter runs the default action of a dialog or form, except in multi-line text.

## 4. In the spec
Per screen, inside its one block:
- `- Keys: <command id: shortcut mac / win-linux, one per frequent action of the screen; Esc and Enter behaviour; or none>`
- `- Window: <main | secondary: why; minimum and default size; "defaults" or each deviation from section 2; what closing does with unsaved data>`
- `- Menus: <command ids the screen enables in the menu bar; context menu: element -> command ids; or none>`
- `- Offline: <online only: what the user sees | what is readable, what is queued, the conflict rule, the stale-data mark>`

A reviewer checks: every action is a row; every context-menu and toolbar action has a menu path; no shortcut is reserved or used twice; each desktop screen has the four lines.
