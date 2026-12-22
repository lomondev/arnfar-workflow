# Security checklist: Electron

Read when the platform list has `electron` (the fallback desktop stack). (S) = `tools/security-scan.sh` greps it, under the rule named in brackets: judge its line, do not grep again. (R) = the reviewer checks it. `decision` = one line for the user, never a `fix`. `#n` is the number of the recommendation in the Electron security tutorial.

1. (S) [`electron-webprefs`] no `nodeIntegration: true`, `contextIsolation: false` or `sandbox: false` in any `webPreferences`. A02:2025
2. (S) [`electron-webprefs`] no `webSecurity: false`, `allowRunningInsecureContent`, `experimentalFeatures` or `enableBlinkFeatures`. A02:2025
3. (R) the preload exposes named functions through `contextBridge.exposeInMainWorld`, never `ipcRenderer` itself or a generic `send(channel, ...)` passthrough (#20). A01:2025
4. (R) every `ipcMain.handle` and `ipcMain.on` checks the origin of `event.senderFrame` and validates its arguments (#17). A01:2025, A05:2025
5. (S+R) [`electron-http-load`, `electron-file-load`] pages load over https or a custom protocol registered with `protocol.handle`; no `loadURL('http://...')` and no `file://` page (#1, #18). The scan sees only a URL written in the call. A02:2025
6. (S+R) [`csp-unsafe`] a CSP with `script-src 'self'` as a header or a meta tag (#7). The scan flags an unsafe one; a missing one is yours to find. A02:2025
7. (R) `will-navigate` and `setWindowOpenHandler` deny by default (#13, #14); a `<webview>` has no `allowpopups`, and `will-attach-webview` strips preload and `nodeIntegration` (#11, #12). A01:2025
8. (S+R) [`electron-open-external`] `shell.openExternal` only with an allowlisted https URL (#15). A01:2025
9. (R) `ses.setPermissionRequestHandler` is set for every session that loads remote content (#5). A01:2025
10. (S) [`electron-fuse`, `electron-fuses-missing`] fuses in the packaging config: `RunAsNode` false, `EnableNodeOptionsEnvironmentVariable` false, `EnableNodeCliInspectArguments` false, `EnableEmbeddedAsarIntegrityValidation` true, `OnlyLoadAppFromAsar` true, and `GrantFileProtocolExtraPrivileges` false when no `file://` page is served (a `WARN` of `electron-fuse`: confirm that none is). `EnableCookieEncryption` is a `decision`: it cannot be turned off again. A08:2025
11. (S+R) [`electron-version`] the scan prints the `electron` version when the change sets it; whether that major is still supported (#16) changes over time: read the supported list on electronjs.org, or put it under Not checked. Never answer from memory. A03:2025
12. (S) [`tls-unverified`] no connection skips certificate verification. A04:2025
13. (R) the renderer is a client: a guard missing there is not a finding. Check the `ipcMain` handler (4).
14. (S+R) [`web-storage-secret`] the renderer keeps no token, password or secret in `localStorage` or `sessionStorage`: the main process holds it and hands it over a named preload function (3). The scan warns on a `setItem` whose key or value names a token, password, secret, jwt, credential or an api, private, access, signing or encryption key (a flag such as `tokenExpired` or `hasSeenTokenIntro` is passed); a wrapper, a persisted store, `localStorage.token = ...` and a credential under another name (`session`, `auth`) are yours to find. A07:2025

Not confirmed against a primary source: how the auto-updater verifies a signature. List `auto-update signature` under Not checked; do not report on it.
