# Designer: mobile role (Expo) rules

Read when the frontend role is an Expo app (a repo whose `package.json` has `expo`). These add the mobile entries of each screen block of `designer.md`: a screen that another platform also has keeps its one block, and only what differs on the phone goes in `Differs by platform:`.

Also read `expo-app` when the task's `skills:` lists it, and the repo's own `.claude/skills/mobile-ux` and `money-input` when they exist: they hold the phone layout (one `ScreenToolbar`, shell-owned safe area, scrolling chips and tabs, pager at the bottom), the `useTheme()` color names and the money format. The `Accessibility:` and `Responsive:` lines are written in their terms.

1m. For a mobile role (Expo) a Resolved stack that `/plan-contract` or `/plan-mobile` wrote is used as written; if it is missing, write it as `designer-resolved-stack.md` says (step 1 of `designer.md`), with its Expo values and its `platforms:` line.

3cm. For a mobile role (Expo) an icon outside the action table of `ui-design` section 6 is named in `Icons:` as a `lucide-react-native` icon (or `@expo/vector-icons` where the repo uses it), `Visual:` names tokens once by their semantic name (`text-primary`; the mobile agent spells it as the `useTheme()` name: `textPrimary`, `bgBrandSolid`, `borderError`) and components of `src/shared/components`, `Elements:` maps to an existing component, and wherever `designer.md` says a web component library, `components` or a theme file it means the Expo equivalent in `expo-app`. The mobile entry of every screen is specified at 375 pt first (the compact class) and must work on web, iOS and Android; a state that differs by platform says so.

Offline. Every screen of a mobile role has this line after `Responsive:`: `- Offline: <online only: what the user sees | what is readable, what is queued, the conflict rule, the stale-data mark>`. It is a line, not a sixth state; an answer the brief does not give goes under `Open questions`.
