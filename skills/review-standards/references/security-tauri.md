# Security checklist: Tauri 2

Read when the platform list has `tauri`. (S) = `tools/security-scan.sh` greps it, under the rule named in brackets: judge its line, do not grep again. (R) = the reviewer checks it. `decision` = one line for the user, never a `fix`.

1. (S) [`tauri-csp`, `tauri-csp-missing`] `app.security.csp` in `src-tauri/tauri.conf.json` is set and not null; `script-src` has no `'unsafe-inline'`, `'unsafe-eval'`, `data:`, `blob:` or remote host. A02:2025
2. (S) [`tauri-asset-csp`] `dangerousDisableAssetCspModification` is absent or false. A02:2025
3. (S) [`tauri-capability-wildcard`] no file in `src-tauri/capabilities` has `"windows": ["*"]` together with `fs`, `shell`, `http` or `opener` permissions. (R) One capability per window label: a window named in several capabilities gets the merged permissions. A01:2025
4. (S+R) [`tauri-remote-urls`] no `remote.urls`, or exact https origins without wildcards; on Linux and Android an iframe cannot be told apart from its window. A01:2025
5. (S+R) [`tauri-scope-broad`] scopes are least privilege: no `$HOME/**` or `**`; deny rules cover the webview data (`$APPLOCALDATA/EBWebView/**` on Windows); deny always wins over allow. A01:2025
6. (R) every `#[tauri::command]` validates its arguments in Rust: a path is canonicalised and checked against the scope, no `Command::new` and no SQL text built from input, it returns `Result`, no `unwrap()` on input. The scope is enforced by the command itself. A05:2025
7. (R) a command registered in `invoke_handler` can be called from every window and webview by default: a new command needs `AppManifest::commands` in `build.rs` and a capability entry. A01:2025
8. (S) [`tauri-global`] `app.withGlobalTauri` is false. `freezePrototype: true` where the libraries allow it is a `decision`. A02:2025
9. (S+R) [`tauri-asset-protocol`] `assetProtocol.enable` is false, or its scope is narrow (on Linux audio and video elements bypass the scope). A01:2025
10. (S) [`tauri-updater`, `tauri-insecure-transport`, `tauri-signing-key`] `plugins.updater.pubkey` is present, the endpoints are https, no `dangerousInsecureTransportProtocol`, and `TAURI_SIGNING_PRIVATE_KEY` is never in the repo. (R) No custom version comparator that allows a downgrade. A08:2025
11. (`decision`) the isolation pattern (`app.security.pattern.use: "isolation"` with `options.dir`) when the frontend has many dependencies. A06:2025
12. (S) [`lockfile-missing`, `cargo-audit`] `src-tauri/Cargo.lock` is committed; advisories come from the scan. A03:2025
13. (S+R) [`tls-unverified`] no connection skips certificate verification. The scan knows the Node options only: read the setup of a Rust HTTP client yourself. A04:2025
14. (R) the webview is a client: a guard missing in its TypeScript is not a finding. Check the Rust command (6 and 7).
15. (S+R) [`web-storage-secret`] the token is kept in the OS keychain or the secure store plugin and read through a command (`desktop-app` section 3), never in `localStorage` or `sessionStorage` of the webview. The scan warns on a `setItem` whose key or value names a token, password, secret, jwt, credential or an api, private, access, signing or encryption key (a flag such as `tokenExpired` or `hasSeenTokenIntro` is passed); a wrapper, a persisted store, `localStorage.token = ...` and a credential under another name (`session`, `auth`) are yours to find. A07:2025

The scan reads JSON, which has no comments: an accepted `BLOCK` in `tauri.conf.json` is recorded as an accepted risk in `conventions:`, not with `sec-scan: allow`.
