# Desktop release (the owner's checklist)

For the owner. An agent reads this only to answer a release question or to review release config, and never runs a step of sections 1, 4 or 5 (`SKILL.md` section 10). The names are those of Tauri 2: check each against the documentation of the installed version before a release.

## 1. Once per app

- **Updater key.** Generate it once with `tauri signer generate`. The public key content (not a file path) goes in `plugins.updater.pubkey` of `tauri.conf.json`. The private key and its password go in the CI secret store and one offline backup. A lost private key means no update can reach an installed copy again: every user reinstalls by hand. Update signatures cannot be switched off.
- **Apple.** A Developer ID Application certificate for distribution outside the App Store; only the Account Holder of the paid developer programme can create it. Notarization is required with it. Signing needs a Mac.
- **Windows.** Choose one signing route: a certificate referenced by `certificateThumbprint`, `digestAlgorithm` and `timestampUrl` in the Windows bundle config (a newly issued certificate follows its issuer's documentation), or Azure Artifact Signing or Key Vault through `signCommand`. A custom `signCommand` is required when cross-compiling. EV and OV certificates build SmartScreen reputation the same way: a new certificate can warn until it has reputation, so keep one certificate across releases.
- **Update endpoint.** A static JSON file or a dynamic server, https only.
- **Targets.** Which OSes ship, and whether a store is one of them (section 4).

## 2. Secrets by name

CI secrets only: never in the repo, a capability, `tauri.conf.json` or a log. `.env` files do not work for the updater key: it is read from the environment at build time.

| Purpose | Variables |
|---|---|
| Updater signature | `TAURI_SIGNING_PRIVATE_KEY`, `TAURI_SIGNING_PRIVATE_KEY_PASSWORD` |
| macOS signing | `APPLE_CERTIFICATE`, `APPLE_CERTIFICATE_PASSWORD`, `APPLE_SIGNING_IDENTITY` |
| macOS notarization, one set | `APPLE_API_ISSUER`, `APPLE_API_KEY`, `APPLE_API_KEY_PATH`; or `APPLE_ID`, `APPLE_PASSWORD`, `APPLE_TEAM_ID` |
| Windows signing | what the chosen route reads (the certificate store, or the Azure credentials of the `signCommand`) |

## 3. Config to check before each release

- The app version is raised in every file that carries it and is higher than the last release; no custom version comparator that allows a downgrade.
- `createUpdaterArtifacts: true`.
- `plugins.updater.endpoints`: https URLs, which may use `{{current_version}}`, `{{target}}` and `{{arch}}`; no `dangerousInsecureTransportProtocol`.
- `plugins.updater.pubkey` is unchanged since the last release.
- `updater:default` is in the capability of the window that updates, and in no other.
- Updater code sits behind `#[cfg(desktop)]`.
- Windows `installMode` is the one intended (`passive` is the default).
- The security review of the release passed (`<plugin-root>/skills/review-standards/references/security-tauri.md`).

## 4. Build, per OS

| OS | Built on | Artifacts |
|---|---|---|
| macOS | a Mac | `.dmg`, and `.app.tar.gz` for the updater |
| Windows | Windows, or cross-compiled with a custom `signCommand` | NSIS `-setup.exe`; MSI where needed |
| Linux | Linux | AppImage, deb |

With `createUpdaterArtifacts` a build also writes the updater bundles and a `.sig` file for each. Stores: the Microsoft Store takes EXE and MSI only and needs the offline WebView2 installer mode; a Mac App Store build is made on macOS.

## 5. Publish and check

1. Upload the artifacts and their signatures.
2. Publish the manifest last. A static JSON needs `version` and, under `platforms`, one entry per `OS-ARCH` with `url` and `signature`; `notes` and `pub_date` are optional. A dynamic server answers 204 when there is no update, or 200 with `url`, `version` and `signature`.
3. On each OS, install the previous release and confirm it finds, installs and restarts into the new one. On Windows the app exits while the installer runs.
4. To take a release back, publish the earlier code under a higher version.

With `desktop: remote` every deploy of the web app changes what desktop users see: run the desktop smoke suite against it before the deploy.

## 6. What an agent may do

Raise the version when asked, draft the release notes, and check the config against section 3. Everything else here is the owner's.
