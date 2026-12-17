---
name: expo-app
description: >-
  Read-FIRST hub for Arnfar Expo apps (inventory-service frontend and apps made from it): Expo SDK + expo-router file routes under app/(auth) and app/(app), one codebase for web (react-native-web), iOS and Android with platform twins (.native.tsx / .web.tsx), features under src/features/<x>/{types,api,hooks,components,screens,providers,index.ts}, Bearer-token apiClient with SecureStore and 401 refresh, TanStack Query with the active branch, i18next locales, the useTheme() semantic colors and StyleSheet, phone-first layout with one ScreenToolbar and shell-owned safe area, money with currency, OTA-safe packages, EAS builds, and verification on web and the iOS simulator. Use it before planning, writing or reviewing any work in such an app, even when the user only says "add a screen to the mobile app" or shows a file under app/ or src/features in an Expo repo.
---

# Expo app (Arnfar)

Read the repo's `frontend/CLAUDE.md` and its own skills first: `inventory-service/.claude/skills/mobile-ux` (phone layout recipe) and `money-input` (money format) win over this skill. Then read one existing feature of the same kind (`src/features/stock`, `src/features/hr-leave`).

## 1. Stack

Check `package.json`: `expo` (~57), `expo-router`, `react-native` (0.86), React 19, `@tanstack/react-query` 5, `i18next` + `react-i18next`, `react-native-reanimated` 4, `expo-secure-store`, `@react-native-async-storage/async-storage`, `lucide-react-native`, `react-native-toast-message`. No UI kit, no state library, no form library: components are the app's own in `src/shared/components`, state is TanStack Query plus React state and providers.

## 2. Layout

```
app/                                expo-router routes (thin)
  _layout.tsx, (auth)/..., (app)/_layout.tsx (provider stack, shell, safe area)
  (app)/<section>/<screen>.tsx      export default function Route() { return <LeaveScreen />; }
src/core/{auth,http,query,providers,fonts,safe,web}/
src/features/<x>/{types,api,hooks,components,screens,providers}/ + index.ts (barrel)
src/shared/{components,hooks,utils}/, src/theme/, src/i18n/{index.ts,locales/*.json}
```

Add a feature in this order (the repo's recipe): types → api → hooks → screens (and components) → `index.ts` → route file in `app/` → query keys in `core/query/queryKeys.ts` → locale keys → menu entry (backend `info.json`/seed, owner step).

## 3. Every platform

One codebase ships to web, iOS and Android; a feature that works on one platform only is not done.
- Never use `window`, `document`, `localStorage` or DOM APIs without a web guard **and** a native branch that does the same job. A silent no-op on native is a bug.
- Platform twins share the base name and extension: `Foo.tsx` + `Foo.native.tsx` (or `Foo.web.tsx`). A `Foo.ts` next to `Foo.native.tsx` shadows it on device.
- Storage through the repo's entry points: secrets in `core/auth/storage` (SecureStore on native, localStorage on web), preferences through `shared/utils/viewPrefs`.
- Prefer pure-JS packages (they ship over the air). A package with native code needs a new binary build and a `runtimeVersion` bump: that is the owner's decision, so list it under `Open questions`.

## 4. Data

- `core/http/apiClient.ts` sends `Authorization: Bearer <token>` (tokens from SecureStore), refreshes once on 401 and retries, and throws the same `ApiError` shape as the web apps. No cookies.
- API modules and hooks follow `tanstack-query` (`enabled` only when the active branch exists, the branch in the key, invalidate the family, translated errors by `code`). Take the branch from the repo's `OrganizationProvider` and pass it the way the existing API modules do.
- Lists: `FlatList` (or the app's `DataTable`/`CardColumns`) with server paging (`PaginationFooter`), never `.map` over a long array inside a `ScrollView`.

## 5. UI

- Colors from `const { colors } = useTheme()` (`colors.textPrimary`, `colors.bgBrandSolid`, `colors.borderError`, the same names as the web tokens); styles with `StyleSheet.create` plus those colors. Never a hex in a component.
- Phone first (375 px): one `ScreenToolbar` at the top (menu, search, filter, add, more), no title block or avatar in the screen; status tabs and `ChipRow` scroll horizontally; the pager sits at the bottom. Layout by content width with `useScreenSize()`, not the window.
- Safe area belongs to the shell: never add `insets.top` in a screen; use the app's `Modal` (auto-inset); `RawModal` only for popovers placed from window coordinates.
- States: `DataLoading`/`Skeleton`, `EmptyState`, `DataErrorState` with retry, `NoAccessScreen` for a missing permission; results through `react-native-toast-message` with translated text.
- Forms with React state and the app's fields (`Input`, `NumberInput`, `MoneyInput`, `DateField`, `Select`, `LocalizedNameField` for `{ lo, en, ... }` names). Money: grouped digits with symbol and code (`₭ 1,000,000 LAK`), LAK whole kip, as `money-input` says.
- Touch targets at least 44 pt; `accessibilityLabel` on icon-only buttons; text scales with the system font size without clipping.

## 6. i18n

i18next with the app's locales (`src/i18n/locales/<locale>.json`: en, th, lo, vi, km, my, zh-CN, zh-TW, ja, ko, id, ms). `const { t } = useTranslation(); t("hrLeave.list.title")`. Every key in every locale file; run `scripts/check-i18n-coverage.ts`. Rules otherwise as `frontend-i18n`.

## 7. Verify

- `bunx tsc --noEmit` (or `bun run typecheck`), `bun run lint`, and `bun test` for the pure logic you add (route access, pricing, mappers).
- Bundle on both platforms: `npx expo export --platform web` (or the repo's Metro probe) and the iOS dev build in the simulator for anything visual, gesture or storage related. Report each platform you could not check.
- Never run `eas build`, `eas submit` or `eas update` (they publish to users); the owner does.

## 8. Smells

| Smell | Fix |
|---|---|
| `window.`/`document.`/`localStorage` without a native branch | platform twin or the repo's entry point |
| `insets.top` in a screen; a second header | shell safe area; one `ScreenToolbar` |
| Hex color, `fontFamily` in a component | `useTheme()` colors; the app's fonts |
| A long list in a `ScrollView` | `FlatList` with paging |
| New native package | `Open questions` (binary build) |
| Literal user-facing string | i18n key in every locale |
