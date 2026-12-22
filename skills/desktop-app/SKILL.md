---
name: desktop-app
description: >-
  Desktop apps on Tauri 2: shell layout, embed mode, IPC, security, plugins, tests, owner-only release. Use when planning, writing or reviewing work in a repo with src-tauri/tauri.conf.json or electron in package.json, or when the user says desktop app, Tauri, Electron, menu bar or tray.
---

# Desktop app (Tauri 2)

Read the repo's own `CLAUDE.md` and skills first: they win. Then read one existing command with its wrapper and capability file.

## 1. When this applies

A desktop role is a role of `AGENTS.md` whose repo has `src-tauri/tauri.conf.json` (Tauri 2, the default stack) or `electron` in the dependencies of `package.json` (the fallback, section 12). It is profiled in `AGENTS.md` like any role, for example `desktop: { path: <folder>, verify: "<command>", note: "<what it is>; Tauri 2, bundled" }`.

The `desktop` agent owns `src-tauri/**` (or the Electron main and preload), the typed wrappers in `src/core/native/**` and desktop-only screens; when the desktop app wraps an existing Next.js frontend role of the same repo, the renderer screens stay with the `frontend` agent. Plans come from `plan-desktop` (`plan-desktop.md`, task ids `desktop-N`, done file `04-desktop-done.md`).

Stack: check `src-tauri/Cargo.toml` and `package.json` (`tauri` 2, `@tauri-apps/api` 2, `@tauri-apps/cli` 2, the plugins in use); installed versions win over any number in this skill. React Native desktop is not supported. Tauri's iOS and Android targets are not used: Expo owns mobile (`expo-app`).

## 2. Layout

```
package.json, src/           the frontend
src/core/native/<feature>.ts typed wrappers, isTauri()
src-tauri/
  Cargo.toml, Cargo.lock     the lock file is committed
  build.rs                   AppManifest::commands (section 5)
  tauri.conf.json            tauri.<platform>.conf.json merges per OS
  capabilities/*.json        every file here is enabled
  icons/, gen/               generated: never edit
  src/main.rs, src/lib.rs    main calls run(): plugins, invoke_handler, menu, tray
  src/commands/<feature>.rs  the commands of one feature
```

Order for a native action: command → `invoke_handler` → `build.rs` and the window's capability → wrapper → screen or menu → locale keys → tests.

## 3. Embed mode

Chosen in the plan and recorded in Resolved stack of `00-brief.md` as `desktop: bundled | remote`. Missing: an Open question, never a guess.

| | `bundled` | `remote` |
|---|---|---|
| What | a static export of the web frontend inside the app (`frontendDist` = the export folder); works offline | `frontendDist` = the hosted app URL; no frontend change |
| Costs | a second build variant of the frontend; the backends accept a bearer token and CORS from the app origin | no offline; every web deploy is a desktop release; native features only through a capability with `remote.urls` (section 5) |

`bundled` with Next.js, the variant: `output: 'export'`, `images.unoptimized: true`, `generateStaticParams` for `[locale]`, `localePrefix: 'always'`, a root page that redirects to the default locale, no `proxy.ts`. A static export has no cookies API, rewrites, redirects, headers, proxy, Server Actions, ISR, default image loader or route handlers that read the request; next-intl has no locale detection and no `pathnames`. In that variant this replaces the `output: "standalone"`, `proxy.ts`, cookie session and `app/api/*` proxy rules of `nextjs-standard` and `frontend-standard`; the web build keeps them. A screen that needs a missing feature, and wrapping an Expo web export (untested), go under `Open questions`.

Auth: `bundled` sends `Authorization: Bearer <token>` as the Expo client does. The token is kept in the OS keychain or the secure store plugin and read through a command, never in `localStorage`, the `store` plugin or a plain file. Cookie behaviour from the app origin is unconfirmed: no cookie session until the owner records a measurement. `remote` keeps the hosted app's own session.

## 4. IPC contract

- **Commands.** One `#[tauri::command]` per action. The name is not scoped to its module, so prefix it with the feature (`leave_export_pdf`). A command in a module is `pub`; one defined in `lib.rs` cannot be.
- **Arguments and results.** Arguments are a JSON object with camelCase keys, deserialized into typed structs. Return `Result<T, E>`, both serializable; `E` is the app's one error enum with a stable `code` the screen translates. No `unwrap()` or `expect()` on input.
- **Wrappers.** One typed TypeScript function per command in `src/core/native/<feature>.ts`, the only place that calls `invoke`; screens and hooks never import `@tauri-apps/api`.
- **Guard.** One `isTauri()` in `src/core/native/` (if the installed `@tauri-apps/api` exports one, wrap it). In the browser a screen takes the web path or hides the native action; a silent no-op is a bug.
- **Rust to frontend.** Events for small notices only: a JSON string with no capability control, so never a secret or tenant data. Channels for streams.
- **Scope.** A command does only what needs the OS (files, keychain, printing, windows, tray). Business rules and data stay in the backend API, called as on the web (`tanstack-query`).

## 5. Security

The writer's list; the security review uses `<plugin-root>/skills/review-standards/references/security-tauri.md`.
- A capability per window label; never `"windows": ["*"]` with fs, shell, http or opener permissions (a window in several capabilities gets all of them).
- Least permissions: only what the feature calls; scopes name the feature's folders, never `$HOME/**` or `**`.
- CSP set in `app.security.csp` (the default is none): `script-src` without `'unsafe-inline'`, `'unsafe-eval'`, `data:`, `blob:` or a remote host. `withGlobalTauri` stays false, `dangerousDisableAssetCspModification` absent, the asset protocol off or narrowly scoped.
- No remote URLs (`remote.urls`, a remote `frontendDist`, a window that loads a remote page) without a reason recorded in the plan; then exact https origins, no wildcard. On Linux an iframe cannot be told apart from the window.
- Every command validates its arguments in Rust: a path is canonicalised and checked against the allowed folder, no process or SQL text is built from input, sizes and enum values are checked. Only its own checks protect an app command.
- App commands are callable from every window by default: list them in `AppManifest::commands` (`build.rs`) and allow each in the capability of the window that needs it.
- Nothing secret in `tauri.conf.json`, the frontend bundle, an event or a deep link.

## 6. Plugins

A plugin adds a crate, an npm package and a permission: name all three in the task report.
- **Usable without asking:** `window-state`, `single-instance` (registered first), `notification` (ask permission before the first one), `dialog`, `opener`, `store` (preferences only), `deep-link`, `updater` (code only; its key and endpoints are the owner's, section 10).
- **Owner's yes first** (`Open questions`, with the reason): `shell`, `fs` outside the app's own folders, `sql`, `global-shortcut`, `autostart`, a keychain or secure-store dependency, and any other plugin or crate that reaches the OS or the network.

## 7. Desktop UX defaults

Read `<plugin-root>/skills/ui-design/references/desktop.md`. Build what the spec's `## Commands` table and each screen's `Keys:`, `Window:`, `Menus:` and `Offline:` lines say; report a missing one, never invent it.
- Menu bar, context menus and shortcuts come from the Commands table, in one module, with its ids. On macOS every item sits under a submenu and the first submenu is the app menu.
- Defaults that need no spec line: native window chrome, `window-state`, `single-instance`, the minimum size of `Window:` (`minWidth`).
- Menu, tray and notification text uses the locale keys (lo and en) and is rebuilt on a language change.

## 8. Per-OS differences

Target OSes come from the role's `note:` or the plan; Linux only when named. Per-OS config goes in `tauri.<platform>.conf.json`, per-OS Rust behind `#[cfg(target_os)]`.

| | Windows | macOS | Linux |
|---|---|---|---|
| Webview | WebView2 | WKWebView | WebKitGTK |
| Menu bar | in the window | top of the screen | in the window |
| Custom title bar | `decorations: false` + `data-tauri-drag-region` | loses system features; `trafficLightPosition` needs `titleBarStyle` Overlay and decorations | |
| Drag and drop | HTML5 drag and drop in the page needs `dragDropEnabled: false` | | |
| Gaps | | signing needs a Mac | audio and video elements bypass the asset protocol scope; CI needs `xvfb` and `webkit2gtk-driver` |

A tray needs the `tray-icon` feature; its menu opens on left and right click by default. Check each changed screen on every target OS: three engines render it.

## 9. Verify and test

- Rust: `cargo check`, `cargo clippy` and `cargo test` with `--manifest-path src-tauri/Cargo.toml`; a unit test per validation rule of a command.
- Frontend: `bunx tsc --noEmit` and the repo's tests; wrappers and screens with `mockIPC` and `clearMocks` of `@tauri-apps/api/mocks`.
- The frontend's Playwright suite runs against the static export with IPC mocked (Playwright cannot drive the Tauri window); an axe run needs the tag `wcag22aa` to check target size.
- Smoke on the real binary, 5 flows at most, where the repo has it set up: WebdriverIO with `@wdio/tauri-service` (its embedded server covers all three OSes; plain `tauri-driver` not macOS).
- `tauri dev` (or the repo's script) for anything visual, window or menu related. Done-when of a desktop task stops at "the debug build starts and the smoke suite passes". Report each OS and check not run as `not checked`.

## 10. Release (owner only)

Agents run `tauri dev` and unsigned debug builds only. Never:
- sign, notarize, or build a release while a signing variable is set (`TAURI_SIGNING_PRIVATE_KEY`, `TAURI_SIGNING_PRIVATE_KEY_PASSWORD`, any `APPLE_*`): test for the names, never print a value;
- run `tauri signer generate`, or create, replace or edit the updater key (`plugins.updater.pubkey`): a lost or replaced private key ends updates for every installed copy;
- write the update manifest, or upload or publish an artifact.

A release step a task needs goes under `Open questions`. The owner's checklist is `references/release.md`: read it only for a release question or a review of release config.

## 11. Review checklist

| Smell | Fix |
|---|---|
| `invoke(` or `@tauri-apps/api` outside `src/core/native/`; a native call with no `isTauri()` path | section 4 |
| A path, URL or id from the frontend unchecked in a command | section 5 |
| `unwrap()` or `expect()` in a command; a `String` error | section 4 |
| `"windows": ["*"]`, `$HOME/**`, `**`, an unused permission | section 5 |
| `csp` null or with `unsafe-inline`; a remote URL with no recorded reason | section 5 |
| A command, capability or config that fails an item of section 5 | section 5 |
| A token in `localStorage`, `store` or a plain file | section 3 |
| A cookie session or server-only Next.js feature in a `bundled` build | section 3 |
| Business rules or data access in Rust | section 4 |
| An action not in the Commands table; a context-menu action with no menu path | section 7 |
| A custom title bar, second window, tray or ask-first plugin with no decision | sections 6, 7 |
| A signing variable, updater key or release build in a diff or log | section 10 |
| Literal menu or notification text | section 7 |
| A command not in `AppManifest::commands` or its window's capability | section 5 |
| A secret in `tauri.conf.json`, the frontend bundle, an event or a deep link; tenant data in an event | sections 4, 5 |
| An edit under `gen/` or `icons/`; per-OS config outside `tauri.<platform>.conf.json` | sections 2, 8 |
| A validation rule of a command with no Rust unit test | section 9 |

## 12. Electron fallback

Electron only when a feature needs bundled Chromium (the same rendering on every OS), Node native modules, or Playwright end-to-end tests on macOS, and the owner said yes in the plan. Cost: a new major about every 8 weeks, and hardening by hand. Sections 3, 7 and 10 still apply. Read `references/electron.md` before planning, writing or reviewing Electron work; the security review uses `<plugin-root>/skills/review-standards/references/security-electron.md`.
