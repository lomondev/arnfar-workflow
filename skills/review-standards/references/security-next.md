# Security checklist: Next.js (App Router)

Read when the platform list has `next`. (S) = `tools/security-scan.sh` greps it, under the rule named in brackets: judge its line, do not grep again. (R) = the reviewer checks it. `decision` = one line for the user, never a `fix`. In a template-based frontend the browser calls the backend directly, so most authorisation findings belong to the API checklist.

1. (S) [`public-env-secret`, `public-env-key`, `next-client-env`] no secret-looking name behind `NEXT_PUBLIC_` (KEY, SECRET, TOKEN, PASSWORD); a `"use client"` file reads no `process.env` name without that prefix. A02:2025
2. (S) [`next-server-only`] a module that reads a secret, Vault or the database starts with `import 'server-only'`. A02:2025
3. (R) props passed from a server component to a `"use client"` component are a narrow DTO, not a whole row; the prop type is not the entity type. API3:2023
4. (S+R) [`next-server-action`] `"use server"` in a template-based repo is a violation by itself (`nextjs-standard`). Where `conventions:` allows actions, each one re-authenticates, checks ownership, validates its arguments and returns only what the screen needs: an exported action can be called by a direct POST. A01:2025
5. (R) `route.ts` and `proxy.ts` check the session and validate their parameters; the proxy is never the only authorisation layer. A01:2025
6. (R) `[param]` segments and `searchParams` are validated and never decide a privilege. A05:2025
7. (S+R) [`inner-html`] `dangerouslySetInnerHTML` only through the repo's sanitizer (`frontend-standard`); an `href` or `src` built from input rejects every scheme except http and https. A05:2025
8. (S+R) [`csp-unsafe`] the production CSP has no `'unsafe-inline'` or `'unsafe-eval'` in `script-src` and keeps `object-src 'none'`, `base-uri 'self'` and `frame-ancestors`. `'unsafe-eval'` in development only is not a finding. Relaxing the policy is a `decision`. A02:2025
9. (S) [`next-allowed-origins`] `experimental.serverActions.allowedOrigins` has no broad wildcard. A02:2025
10. (R) no mutation during render or in a GET handler; no cookie is set from `searchParams`. A01:2025
11. (R, very high confidence only) `redirect()` to a value from input is limited to a same-origin path. A01:2025
12. (S) [`tls-unverified`, `secret-literal`, `provider-key`] no skipped certificate check and no secret in source. A04:2025
13. (R) a guard missing in a client component is not a finding: check the route handler or the backend.
14. (S+R) [`web-storage-secret`] no token, password or secret is written to `localStorage` or `sessionStorage`, where any injected script can read it. The scan warns on a `setItem` whose key or value names a token, password, secret, jwt, credential or an api, private, access, signing or encryption key (a flag such as `tokenExpired` or `hasSeenTokenIntro` is passed); a wrapper, a persisted store, `localStorage.token = ...` and a credential under another name (`session`, `auth`) are yours to find. Where `conventions:` records that the repo keeps its token there, it is an accepted risk, not a finding. A07:2025

Not confirmed against a primary source: a wildcard in `images.remotePatterns` as an SSRF path, and the 2025 middleware-bypass advisory. Read the Next.js advisory before reporting either; otherwise list them under Not checked.
