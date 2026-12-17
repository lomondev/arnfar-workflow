# Designer: mobile role (Expo) rules

Read when the frontend role is an Expo app (a repo whose `package.json` has `expo`). These replace the web wording of `designer.md` for that role.

Also read `expo-app` when the task's `skills:` lists it, and the repo's own `.claude/skills/mobile-ux` and `money-input` when they exist: they hold the phone layout (one `ScreenToolbar`, shell-owned safe area, scrolling chips and tabs, pager at the bottom), the `useTheme()` color names and the money format. The `Accessibility:` and `Responsive:` lines are written in their terms.

1m. For a mobile role (Expo) a Resolved stack that `/plan-contract` or `/plan-mobile` wrote is used as written; if it is missing, read `package.json` and write the block with the fields Expo SDK, expo-router, React Native, TanStack Query, i18next and the platforms (web, iOS, Android), in place of the web fields above.

3cm. For a mobile role (Expo) `Icons:` names a `lucide-react-native` icon (or `@expo/vector-icons` where the repo uses it), `Visual:` uses `useTheme()` color names (`textPrimary`, `bgBrandSolid`, `borderError`) and components of `src/shared/components`, `Elements:` maps to an existing component, and wherever this file says a web component library, `components` or a theme file it means the Expo equivalent in `expo-app`. Every screen is specified at 375 pt first and must work on web, iOS and Android; a state that differs by platform says so.
