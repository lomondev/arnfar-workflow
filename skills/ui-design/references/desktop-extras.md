# Desktop: second window, tray, notifications, drag and drop, menu order

Read only when `desktop.md` sends you here: a screen or the brief has a second window, a tray, a notification, drag and drop or a shortcut that works outside the app, or a row of the Commands table starts a top-level menu the app does not have yet. These are fixed defaults in the sense of `desktop.md` section 2: they hold without a spec line. A second window, a tray and a shortcut that works outside the app are each a deviation, also when they keep their line below. Write a deviation as that section says. `W` marks WCAG 2.2 (`accessibility.md`).

- **Second window:** only for a document or record the user asked to open beside the first; never for a dialog, a step or settings.
- **Tray:** only when the feature has background work; then closing the window hides it to the tray.
- **Notifications:** permission asked before the first one; only for an event while the app is not in front; never for an error (errors show in the app).
- **Drag and drop:** always with a menu item or button that does the same (W 2.5.7); a drop inside a container moves, across containers copies.
- **A shortcut that works outside the app:** none by default.
- **Menu order.** macOS: App, File, Edit, Format, View, the feature's menus, Window, Help, with About, Settings… and Quit in the App menu. Windows and Linux: the same without the App menu, Settings and Exit under File (`team default`).
