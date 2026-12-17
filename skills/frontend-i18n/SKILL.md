---
name: frontend-i18n
description: >-
  Translation rules for Arnfar frontends: next-intl 4 on the Next.js apps (locale always in the URL, src/i18n/{config,routing,request,navigation}.ts, messages/<locale>.json plus per-namespace folders merged in request.ts, useTranslations in client components), i18next + react-i18next on the Expo app, camelCase nested keys, every key in every locale file, parity tests, plurals and interpolation, translated toasts from backend error codes, multilingual data names ({ lo, en, th, zh, vi, ja, ko } via pickLocaleName), Lao text and fonts, and dates and money through the display settings instead of the locale. Use it whenever you write a user-visible string, a toast, an error message, a label, a new locale or namespace, or show a name stored in several languages, even when the user only says "add this text" or "translate this screen".
---

# i18n (Arnfar)

User-visible text is never a literal in code: labels, buttons, placeholders, `aria-label`s, toasts, empty and error states, document titles.

## 1. Setup (Next.js, next-intl)

| File | Role |
|---|---|
| `src/i18n/config.ts` | `locales` (template: `en`, `th`, `lo`; `acc-arnfar-center` adds `vi`, `zh`, `ja`, `ko`) and `defaultLocale` |
| `src/i18n/routing.ts` | `defineRouting({ locales, defaultLocale, localePrefix: "always" })` |
| `src/i18n/request.ts` | loads `messages/<locale>.json` and merges namespace folders (`messages/billing/<locale>.json` → `billing`) |
| `src/i18n/navigation.ts` | locale-aware `Link`, `useRouter`, `redirect`, `usePathname` |
| `src/proxy.ts` (`middleware.ts` on Next 15) | next-intl middleware |

Expo (`inventory-service`): `src/i18n/index.ts` initializes i18next with `locales/<locale>.json` (12 locales, `zh-CN`/`zh-TW` with a region), persisted through the app's storage; components use `useTranslation()` and `t("ns.key")`.

## 2. Keys

- camelCase, nested by feature then screen part: `expenseClaims.list.title`, `expenseClaims.form.amountLabel`, `expenseClaims.toasts.saved`, `expenseClaims.errors.notEditable`. Shared words under `common` (`common.cancel`, `common.save`).
- A big feature gets its own namespace folder (`messages/<feature>/<locale>.json`) merged in `request.ts`, as `acc-arnfar-center` does; follow the repo.
- **Add every key to every locale file in the same change.** A Lao or Thai value you cannot translate well is still written (best effort) and listed under `Open questions` for a native speaker; never leave a key missing (next-intl throws in dev and shows the key in production).
- Never build keys from runtime strings except from a closed union (`t(\`status.${status}\`)` where `status` is a typed literal union and every member has a key).
- Remove keys you stop using.

## 3. Use

```tsx
"use client";

import { useTranslations } from "next-intl";

export function ExpenseClaimEmpty({ onCreate }: { onCreate: () => void }) {
  const t = useTranslations("expenseClaims.list");
  return (
    <EmptyState
      title={t("emptyTitle")}
      description={t("emptyDescription")}
      action={<Button size="xs" onPress={onCreate}>{t("create")}</Button>}
    />
  );
}
```

- Interpolation and plurals in ICU: `"selected": "{count, plural, =0 {None selected} one {# claim selected} other {# claims selected}}"`, `t("selected", { count })`.
- Rich text with `t.rich("terms", { link: (chunks) => <Link href="/terms">{chunks}</Link> })`, never by concatenating translated pieces.
- Server components (rare on Arnfar): `getTranslations` from `next-intl/server`.

## 4. Messages from the backend

The backend returns `{ error: { code, message } }`; its `message` is English for logs and developers. The UI maps `code` to a key (`tanstack-query` §4) and shows the translated text. Never show `err.message` to the user.

## 5. Data in several languages

Names stored per language (`{ lo, en, th, zh, vi, ja, ko }`, accounts, products, branches) are shown with the repo's helper (`pickLocaleName(name, locale)` in `shared/utils/localize-name.ts`): the UI language, then Lao, then English. Forms that edit such a name show a field per required language (Lao and English at least, as the contract says). Never show only `name.en` or the raw object.

## 6. Lao and formats

- Lao needs the Lao font (`Phetsarath OT`/`Phetsarath`, or Noto Sans Lao on Expo); the font follows the user's display settings in the template. Never set a font on a component.
- Lao text is longer than English in many labels and has no spaces between words: let labels wrap, avoid fixed widths and `truncate` on primary labels; check the screen in `lo` at phone width.
- Dates, numbers and money do **not** follow the locale: they follow the user's display settings through `useFormat()` (default `DD/MM/YYYY`, LAK without decimals). The locale only picks words.

## 7. Tests

Where the repo has them (`acc-arnfar-center`: `messages-parity.test.ts`, `message-keys.test.ts`, `feature-namespaces.test.ts`), they must pass; a new namespace folder is added to the namespace list they check. Expo: `scripts/check-i18n-coverage.ts`.

## 8. Checklist

- [ ] No literal user-visible string (including `aria-label` and toasts)
- [ ] Every new key in every locale file; parity tests pass
- [ ] Backend errors shown by `code`, not `message`
- [ ] Multilingual names through `pickLocaleName`
- [ ] Screen checked in Lao
