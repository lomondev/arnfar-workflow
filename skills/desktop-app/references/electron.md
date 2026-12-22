# Electron fallback

Read before planning, writing or reviewing work in a desktop role whose `package.json` has `electron`. Tauri 2 stays the default (`SKILL.md`); sections 3 (embed mode), 7 (desktop UX) and 10 (release) of `SKILL.md` apply to Electron as written.

## 1. When Electron is justified

Only for one of these, with the owner's yes and the reason recorded in `00-brief.md`:
- the feature needs bundled Chromium, because the same rendering on every OS is a requirement;
- it needs a Node native module that has no Rust or web replacement;
- it needs Playwright end-to-end tests on macOS.

| | Tauri 2 (default) | Electron (fallback) |
|---|---|---|
| Renderer | the OS webview (WebView2, WKWebView, WebKitGTK): every screen is checked per OS | bundled Chromium: one engine |
| Native side | Rust commands behind a capability per window | a Node main process and a preload script |
| End-to-end tests | WebdriverIO on the binary; no Playwright driver | Playwright `_electron` (experimental) |
| Upkeep | minor releases of one major | a new major about every 8 weeks, three stable majors supported |
| Hardening | enforced by capabilities and scopes | section 3, by hand |

Stack: check `package.json`: `electron` (~45) and Electron Forge (`@electron-forge/cli` 8). Installed versions win over these numbers; the installed major must be one of the supported stable majors (check the Electron releases page), else list the upgrade under `Open questions`.

## 2. Layout and IPC

The `desktop` agent owns the Electron main and preload files (where the repo's Forge config points) and `src/core/native/**`. The contract of `SKILL.md` section 4 holds, with these parts:
- The preload exposes one named function per action through `contextBridge.exposeInMainWorld`. Never `ipcRenderer` itself, never a generic `send(channel, ...)`.
- One typed wrapper per function in `src/core/native/<feature>.ts`; screens never read the bridge object from `window`. The same guard function says whether the native side exists.
- Every `ipcMain.handle` and `ipcMain.on` checks the origin of `event.senderFrame` and validates its arguments before use, and returns the app's error shape with a stable `code`.
- `bundled` serves the static export through a custom protocol registered with `protocol.handle`, never `file://`. `remote` loads an https URL only.
- A main-process handler does what only the OS can do; business rules and data stay in the backend API.

## 3. Hardening list

Defaults to keep, never switched: `nodeIntegration` off, `contextIsolation` on, `sandbox` on, `webSecurity` on. Never set `allowRunningInsecureContent`, `experimentalFeatures` or `enableBlinkFeatures`.

Not defaults: the writer adds each one, and a review checks each one.
1. A CSP with `script-src 'self'`, as a header or a meta tag.
2. IPC: sender origin checked and arguments validated in every handler; the preload exposes named functions only (section 2).
3. Pages load over https or the custom protocol; no `http://` URL and no `file://` page.
4. Navigation is denied by default: `will-navigate` and `setWindowOpenHandler` allow only listed origins. No `<webview>`; where one is unavoidable, no `allowpopups`, and `will-attach-webview` strips preload and `nodeIntegration`.
5. `shell.openExternal` only with an allow-listed https URL.
6. `ses.setPermissionRequestHandler` on every session that loads remote content.
7. Fuses in the packaging config: `RunAsNode` off, `EnableNodeOptionsEnvironmentVariable` off, `EnableNodeCliInspectArguments` off, `EnableEmbeddedAsarIntegrityValidation` on, `OnlyLoadAppFromAsar` on, `GrantFileProtocolExtraPrivileges` off when no `file://` page is served. `EnableCookieEncryption` cannot be undone for existing users: the owner decides. Read the fuses of a build with `npx @electron/fuses read --app <path>`.
8. The `electron` major is a supported one.

The security review uses `<plugin-root>/skills/review-standards/references/security-electron.md`.

## 4. Verify and test

- `bunx tsc --noEmit` and the repo's tests; wrappers and screens tested with the bridge mocked.
- Flows with Playwright `_electron` (experimental; check that the installed Electron is one it supports). It needs the `EnableNodeCliInspectArguments` fuse on, so test builds keep it on and release builds turn it off: state in the task report which build the tests ran on.
- One engine does not remove the per-OS check: menus, title bar, tray and file dialogs are checked on each target OS, or reported as `not checked`.

## 5. Release (owner only)

Agents run the dev command and unsigned, unpublished builds only. Never a packaging or publish step while signing credentials are present, never an upload. Whether the auto-updater verifies update signatures is unconfirmed: the owner checks the updater's documentation and records the answer before auto-update is enabled, and a review lists it as `Not checked` until then. `release.md` names Tauri's variables and artifacts; for Electron its order of steps applies and the names come from the packaging tool's documentation.

## 6. Smells

| Smell | Fix |
|---|---|
| `nodeIntegration: true`, `contextIsolation: false`, `sandbox: false`, `webSecurity: false` | remove: keep the defaults |
| `ipcRenderer` or a generic channel passthrough in the preload | named functions through `contextBridge` |
| A handler with no sender check or no argument validation | add both |
| `loadURL('http://...')`, a `file://` page, `shell.openExternal` with a value from the page | https or the custom protocol; an allow-list |
| No `will-navigate` or `setWindowOpenHandler` | deny by default |
| Fuses missing from the packaging config | item 7 |
