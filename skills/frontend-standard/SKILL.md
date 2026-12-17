---
name: frontend-standard
description: >-
  Read-FIRST hub for any work in an Arnfar web frontend (Next.js App Router, TypeScript, Tailwind, next-intl, TanStack Query): tells the two generations of frontends apart (template-based Next 16 + Untitled UI on react-aria, or older Next 15 + react-hook-form + zod + TanStack Table), the src/ layout of arnfar-dev-template (core, features, shared, i18n), how a screen calls its backend (apiClient + TanStack Query from the browser, tenant headers from useOrgHeaders), permissions (PermissionGate, usePermission), the page rules (PageHeader, breadcrumbs, states), formatting through useFormat, tests with bun:test, and the smells a review looks for. Use it before writing or reviewing any frontend code, even when the user only says "add a page", "build this screen", "where does this component go" or shows a file under frontend/src. Names the sibling skills.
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
- `app/api/*` route handlers exist only as narrow proxies the template ships; do not add new ones to reach your own backend.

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
| `fetch(` or `apiClient` in a component | API function + hook |
| `useQuery` with tenant data and no `enabled: !!headers` or no branch in the key | follow `tanstack-query` §3 |
| Raw hex, `text-gray-900`, `z-[999]`, `text-[10px]`, `w-[...]` | semantic tokens (`frontend-ui`) |
| Literal user-facing string | `useTranslations` key in every locale |
| `new Date().toLocaleDateString()`, `amount.toFixed(2)` for LAK | `useFormat()` |
| Another feature's internal file imported | its `index.ts` or `shared/` |
| A permission check that treats `null` as allowed | loading state |
| Edits under `features/template/` for one app's need | raise it: the template change goes to `arnfar-dev-template` |
