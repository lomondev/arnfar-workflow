# Designer: write Resolved stack when `00-brief.md` has none

If Resolved stack is missing, resolve it with section 1 of `frontend-standard` (web), section 1 of `expo-app` (Expo) or section 1 of `desktop-app` (desktop), reading that app's `package.json` and its `frontend/CLAUDE.md`. Write the stack at the top of `00-brief.md` in this form (one block per frontend role the feature touches, titled `Resolved stack (<role>):` when there are several):
   ```
   Resolved stack:
     generation: <template-based | older module | mixed | Expo>
     framework: <Next.js <version> | Expo SDK <version> + React Native <version> + expo-router <version>>
     platforms: <web, iOS, Android: the ones the app ships to>
     desktop: <bundled | remote | open question> (<Tauri <version> | Electron <version>>)
     ui: <Untitled UI on react-aria-components <version> | the repo's own components> (icons: <@untitledui/icons | lucide-react-native>)
     data: <TanStack Query version>; forms: <React state | react-hook-form + zod version>; tables: <CardTable | TanStack Table version>
     i18n: <next-intl version | i18next version> (<locales>)
     motion: <CSS only | the motion library and version>
   ```
The `platforms:` line is written for an Expo role only. The `desktop:` line is written for a desktop role only: the version from `src-tauri/Cargo.toml` or `package.json`, the embed mode as `desktop-app` section `3. Embed mode` says (a URL in `frontendDist` of `src-tauri/tauri.conf.json` is `remote`). When the files do not settle it, write `open question` and list it under `Open questions`. A desktop role that wraps a web frontend role of the same repo keeps that role's web values and adds this line.
