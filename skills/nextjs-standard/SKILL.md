---
name: nextjs-standard
description: >-
  Next.js App Router rules for Arnfar web frontends (Next 16, Next 15 in older modules). Use when adding or moving a route, layout, loading or error file, touching next.config, proxy.ts or middleware, env or Vault loading, choosing server or client component, or on "add a page" or "this route 404s".
---

# Next.js (App Router) on Arnfar

Read `frontend-standard` first. Match the repo's Next major (`package.json`): Next 16 in template-based repos, Next 15 in older modules (Next 15 uses `middleware.ts` where Next 16 uses `proxy.ts`).

## 1. Routes

```
src/app/
  layout.tsx, not-found.tsx, providers.tsx
  [locale]/layout.tsx                    setRequestLocale + NextIntlClientProvider + Providers
  [locale]/(auth)/login/...              public sign-in pages
  [locale]/(private)/layout.tsx          AuthProvider, ThemeProvider, Sidebar, HeaderNav, BreadcrumbProvider, billing gates
  [locale]/(private)/<section>/page.tsx  a new screen goes here
  [locale]/(public)/..., (fullscreen)/...
```

- Every URL carries the locale (`localePrefix: "always"`). Links and redirects use `Link`, `useRouter`, `redirect` from `@/i18n/navigation`, never from `next/navigation` or `next/link` (a missing locale is a redirect loop or a 404).
- A route file is one line that renders the feature page: `export { default } from "@/features/<x>/pages/<x>-page";` (or a tiny wrapper passing `params`). In Next 15+ `params` and `searchParams` are Promises: `await` them in a server component, `use()` them in a client one.
- Each new section gets a `loading.tsx` (skeleton, same width as the page) and inherits `(private)/error.tsx`; add its own `error.tsx` only when the recovery differs.
- New private pages need a menu entry (`info.json`) and permission; the route alone is not reachable from the sidebar.
- Old URLs that move get a `redirects()` entry in `next.config.ts` (as `acc-arnfar-center` does for tax pages), not a client redirect.

## 2. Server or client component

Arnfar screens talk to their backend from the browser with the user's cookies (`tanstack-query`), so most feature pages are client components:
- `"use client"` on the feature page or component that uses hooks, state, events, `useTranslations`, `useOrgHeaders`, TanStack Query.
- Route files, layouts and static pieces stay server components; do not mark a whole layout `"use client"` to use one hook: extract the interactive part.
- No server actions (`"use server"`, `next-safe-action`): the platform does not use them, and the backend's guards expect the browser's own request.
- No `fetch` to the backend from a server component for user data: it would run without the user's tenant headers and cache across users.

## 3. Config, env and Vault

- `NEXT_PUBLIC_*` are **baked at build time** (`NEXT_PUBLIC_SERVICE_ID`, `NEXT_PUBLIC_SERVICE_API_URL`, `NEXT_PUBLIC_MENU_SERVICE_CODE`, ...): read them only through `core/config.ts`, never put a secret in one, and know that changing one needs a rebuild.
- Server-only values come from Vault at start: `instrumentation.ts` `register()` (Node runtime) calls `lib/vault-loader.ts` into `process.env`; `next.config.ts` reads `BACKEND_URL` the same way. Never read Vault in client code, never log a value, never print `.env*`.
- `next.config.ts`: `output: "standalone"`, wrapped with `createNextIntlPlugin("./src/i18n/request.ts")`, `optimizePackageImports` for the icon packages. Keep that shape; add a redirect or an import optimization, nothing that changes how the app is served, without the owner. A role with `desktop: bundled` in Resolved stack builds a second variant as `desktop-app` section `3. Embed mode` says; in that variant its rules replace `output: "standalone"`, `proxy.ts` and the cookie session. The web build keeps them.
- Ports are fixed per app in `package.json` and the platform's `.claude/launch.json`; never change them in a feature.

## 4. Middleware

`src/proxy.ts` (Next 16) or `src/middleware.ts` (Next 15) runs next-intl's `createMiddleware(routing)` with a matcher that skips `api`, `_next` and files. Auth is not checked there (the session is an httpOnly cookie the backend verifies; `AuthProvider` redirects). Do not add auth, tenant or permission logic to the middleware.

## 5. Performance

- Large lists: page on the server (the backend's `limit`/`offset`); window only a long client-side grid with `@tanstack/react-virtual` (already a template dependency). See `references/render-performance.md`.
- Heavy client libraries (PDF, Excel, editors, Excalidraw) load with `next/dynamic` (`ssr: false`) inside the feature that needs them, never at a layout.
- Icons: import by name from `@untitledui/icons`; `optimizePackageImports` keeps it tree-shaken.

## 6. Checklist

- [ ] Route under the right group; route file only renders the feature page; `params` and `searchParams` are awaited (`use()` in a client component) (section 1)
- [ ] Locale-aware `Link`/`useRouter`/`redirect` from `@/i18n/navigation`, never from `next/link` or `next/navigation` (section 1)
- [ ] `loading.tsx` matches the page width; errors fall to an `error.tsx` (section 1)
- [ ] A new private page has its menu entry and permission; a moved URL has a `redirects()` entry in `next.config.ts`, not a client redirect (section 1)
- [ ] `"use client"` only where hooks are used, never on a whole layout; no server actions; no server-side fetch of user data (section 2)
- [ ] No secret in `NEXT_PUBLIC_*`, and they are read only through `core/config.ts`; Vault only on the server; no value logged, no `.env*` printed (section 3)
- [ ] `next.config.ts` keeps `output: "standalone"` and the next-intl plugin; no port changed (section 3)
- [ ] No auth, tenant or permission logic in `proxy.ts` or `middleware.ts` (section 4)
- [ ] A heavy client library loads with `next/dynamic` (`ssr: false`) inside its feature, never at a layout; large lists page on the server (section 5)
