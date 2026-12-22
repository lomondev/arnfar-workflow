---
name: frontend-standard
description: >-
  Read-first hub for Arnfar web frontends (Next.js App Router, TypeScript, Tailwind, next-intl, TanStack Query). Use before writing or reviewing any frontend code, or when the user says "add a page", "build this screen", "where does this component go" or shows a file under frontend/src.
---

# Arnfar frontend standard

Read this first, then the repo's own `frontend/CLAUDE.md` (it wins where it differs), then one existing feature of the same kind. Sibling skills:

| Need | Skill |
|---|---|
| App Router, route groups, layouts, `loading`/`error`, config, Vault, env | `nextjs-standard` |
| Calling the backend, query keys, mutations, invalidation | `tanstack-query` |
| Components, tokens, page shell, tables, modals, forms, states | `frontend-ui` |
| Translations (next-intl), Lao and other locales | `frontend-i18n` |
| Client state several components share | `zustand-store` (older repos), Redux Toolkit where the repo already has it (`acc-arnfar-center` spreadsheets) |
| Schemas in repos that have `zod` | `zod-schema` |
| Logs from server code | `structured-logging` |
| Screen design | `ui-design`, `ux-heuristics`, `frontend-design` |

## 1. Which generation is this repo?

Read `package.json` before anything else:

| Signal | Generation | Follow |
|---|---|---|
| `next@16`, `react-aria-components`, `@untitledui/icons`, `tailwindcss@4`, no form library | **template-based** (`arnfar-dev-template`, `acc-arnfar-center`, `payroll-arnfar`, `tax-mgmt-arnfar`, `drive-arnfar`, ...) | this skill and `frontend-ui` as written |
| `next@15`, `react-hook-form`, `zod@3`, `@tanstack/react-table`, `zustand`, Tailwind 3 | **older module** (`organization`, `subscription`, `ciam-authentication`, `hr-module`, `accounting-module`, ...) | the repo's own patterns; data, i18n and permission rules here still apply |
| a mix (`asset-mgmt-arnfar`: Next 16 + react-aria + RHF + zod 4) | mixed | the repo's existing feature of the same kind |

Never bring a library from one generation into a repo of the other (no RHF or zod into a template-based repo, no Untitled UI into an older one) unless the task says so. No shadcn, MUI or server actions exist on the platform; do not add them.

A role whose folder has `src-tauri/tauri.conf.json` is also a desktop role: add the line `desktop: bundled | remote` to its `Resolved stack` as `desktop-app` section `3. Embed mode` says (a URL in `frontendDist` is `remote`, a folder is `bundled`). With `bundled`, every screen must also work in the static export: the plan lists the resolved `desktop-app` in the `skills:` of each screen task, and a screen that needs something that section says a static export lacks goes under `Open questions`.

## 2. Layout (template-based)

```
src/
  app/[locale]/(auth)|(private)|(public)|(fullscreen)/...   routes (thin: render a feature page)
  app/providers.tsx                 QueryClient, Toaster, theme
  core/                             auth/AuthProvider, http/apiClient, query/queryKeys, hooks/use-org-headers, config.ts, config/display-settings*
  features/<feature>/               api/ hooks/ components/ pages/ types/ utils/ (lib/) index.ts
  features/template/<x>/            platform features from the template (auth, menu, organization, subscription, settings): do not fork; change them in the template first
  shared/components/{ui,layout}/    app UI kit (Untitled UI, adapted) and shell (Sidebar, HeaderNav, PageHeader)
  shared/utils/, shared/hooks/      cross-feature helpers
  i18n/                             routing, request, navigation, messages/<locale>.json
  lib/vault-loader.ts, instrumentation.ts, proxy.ts
```

Rules:
- A route file only renders a feature's page component; logic lives in the feature.
- A feature imports `core/`, `shared/` and its own folder, never another feature's internals: use that feature's `index.ts` exports, or move the shared piece to `shared/`.
- File names in new code: kebab-case (`use-sales-quotations.ts`, `quotation-form.tsx`), even where older files are PascalCase.

## 3. Data flow

`features/<x>/api/<x>.api.ts` (plain object over `apiClient`, typed DTOs) → `features/<x>/hooks/use-<x>.ts` (TanStack Query, `useOrgHeaders()`) → components. Details in `tanstack-query`.
- Calls go from the browser with `apiClient` (cookies, 401 → refresh → retry). No server actions, no `fetch` in components.
- Tenant data: `const headers = useOrgHeaders()` → `enabled: !!headers`, `headers` passed to the API function, and the branch in the query key. Never build `x-hof-id`/`x-com-id`/`x-branch-id` by hand.
- `app/api/*` route handlers exist only as narrow proxies the template ships; do not add new ones to reach your own backend. In the `desktop: bundled` build variant the client sends a bearer token and calls the backend directly (`desktop-app` section `3. Embed mode`).

## 4. Permissions and plans

- The backend enforces; the UI only hides or disables. Hide what the user can never do (`<PermissionGate permission="<service>:<menu>:<action>">`), disable with a reason what is blocked by state.
- `usePermission(...)` returns `null` while loading: render nothing (or a skeleton) for `null`, never treat it as allowed.
- Plan-tier limits: the plan gate components of the repo (`plan-gate-button`); a 402 from the backend becomes the upgrade message, not a generic error.
- Menus come from the backend-resolved menu (`useMenu`); a new page needs its menu entry in `info.json` and the Organization registration (owner step).

## 5. Page rules (template-based)

From the template's `CLAUDE.md`, enforced in review:
- `PageHeader` for the title and actions (primary action right-most); `useSetBreadcrumbs([...])` on every page; page shell width as the repo's pages use it.
- States: skeleton for page loading (same width in `loading.tsx`), `Spinner` only inline, `EmptyState`, `ErrorState` with retry, a route `error.tsx`.
- Dates, numbers and money only through `useFormat()` (`formatDate`, `formatNumber`, `formatCurrency`, `formatAmountInput`/`parseAmountInputWith`): the user picks the formats (default `DD/MM/YYYY`). LAK has no decimals (`LAK 1,500,000`). Never `toLocaleString` or a hand-written format.
- Bilingual names (`{ lo, en, ... }`) through the repo's `pickLocaleName`; never show the raw object or only `en`.
- Before a hard navigation that changes identity (logout, switching account), clear the persisted query cache as the repo does.
- HTML from the server goes through the repo's sanitizer before `dangerouslySetInnerHTML`.

## 6. Tests and verify

- `bun:test`, co-located `*.test.ts(x)`; test pure logic (mappers, money, status rules, permission decisions) and guard tests the repo keeps (`*.guard.test.ts`, messages parity).
- Verify: `bunx tsc --noEmit` and `bun test` in `frontend/` (the template has no test script; run `bun test` directly). `next lint` is broken on Next 16; run ESLint only where the repo has `eslint.config.mjs`.
- A screen change is checked in the browser (`ui-audit` for accessibility and phone width).

## 7. Smells

| Smell | Fix |
|---|---|
| `fetch(` or `apiClient` in a component | API function + hook (section 3) |
| `useQuery` with tenant data and no `enabled: !!headers` or no branch in the key | follow `tanstack-query` section 3 |
| `x-hof-id` / `x-com-id` / `x-branch-id` built by hand; a new `app/api/*` handler to reach the app's own backend; a server action | `useOrgHeaders()`; call from the browser (section 3) |
| Raw hex, `text-gray-900`, `z-[999]`, `text-[10px]`, `w-[...]` | semantic tokens (`frontend-ui`) |
| Literal user-facing string | `useTranslations` key in every locale (`frontend-i18n`) |
| `new Date().toLocaleDateString()`, `toLocaleString`, `amount.toFixed(2)` for LAK | `useFormat()` (section 5) |
| A bilingual name shown as the raw object or only `en` | `pickLocaleName` (section 5) |
| Another feature's internal file imported | its `index.ts` or `shared/` (section 2) |
| Logic in a route file under `app/`; a new file not named in kebab-case | the feature's page; rename (section 2) |
| A permission check that treats `null` as allowed | loading state (section 4) |
| An action the user can never do left visible; a blocked action with no reason; a 402 shown as a generic error | `PermissionGate`; disabled with a reason; the upgrade message (section 4) |
| A page without `PageHeader`, `useSetBreadcrumbs`, a skeleton, `EmptyState` or `ErrorState` with retry | section 5 |
| Server HTML in `dangerouslySetInnerHTML` without the repo's sanitizer; logout or account switch that keeps the persisted query cache | sanitize; clear as the repo does (section 5) |
| A library of the other generation (RHF, zod, zustand or TanStack Table in a template-based repo; Untitled UI in an older one), shadcn or MUI | the repo's own stack (section 1) |
| Edits under `features/template/` for one app's need | raise it: the template change goes to `arnfar-dev-template` (section 2) |
| New pure logic (a mapper, a money, status or permission rule) with no `bun:test` beside it | section 6 |
