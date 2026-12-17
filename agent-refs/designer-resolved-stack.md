# Designer: write Resolved stack when `00-brief.md` has none

If Resolved stack is missing, resolve it with section 1 of `frontend-standard` (web) or section 1 of `expo-app` (Expo), reading that app's `package.json` and its `frontend/CLAUDE.md`. Write the stack at the top of `00-brief.md` in this form (one block per frontend role the feature touches, titled `Resolved stack (<role>):` when there are several):
   ```
   Resolved stack:
     generation: <template-based | older module | mixed | Expo>
     framework: <Next.js <version> | Expo SDK <version> + React Native <version>>
     ui: <Untitled UI on react-aria-components <version> | the repo's own components> (icons: <@untitledui/icons | lucide-react-native>)
     data: <TanStack Query version>; forms: <React state | react-hook-form + zod version>; tables: <CardTable | TanStack Table version>
     i18n: <next-intl version | i18next version> (<locales>)
     motion: <CSS only | the motion library and version>
   ```
