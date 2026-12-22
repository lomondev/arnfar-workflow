# Security checklist: backend API (Bun + Elysia)

Read when the platform list has `api`. `backend-auth` and `database-security` are not repeated here: read the sections a check names (paths in the brief). (S) = a scanner greps it, under the rule named in brackets: judge its line, do not grep again. (R) = the reviewer checks it. `decision` = one line for the user, never a `fix`. Target: ASVS 5.0.0 L1 on every diff, L2 for auth, money and tenant code.

1. (R) a read, update or delete by id is filtered by the tenant the guard verified (`backend-auth` §2, `database-security` §1, §3). API1:2023, A01:2025
2. (R) every new route has its permission rule, export, import and bulk routes included (`backend-auth` §1, §3). API5:2023
3. (R) a body cannot set tenant, actor, role or status, and the response is mapped to a DTO (`database-security` §4). API3:2023
4. (R) an app verifies no token itself: CIAM does (`backend-auth` §1). A module or webhook that does verify one pins the algorithm and checks `exp`, `iss` and `aud`. No token in a URL or a log; cookies are `HttpOnly`, `Secure` and `SameSite`. API2:2023, A07:2025, ASVS V6, V7, V9
5. (R) a `fetch` of a URL that comes from input has a host and protocol allowlist and follows no redirect into a private range. Report it only when input controls the host or the protocol. API7:2023, A01:2025
6. (R) no input in `Bun.spawn`, `child_process` or shell text; no input in a path given to `Bun.file` or `fs` without normalising it and checking the root. A05:2025
7. (S+R) [`weak-random`, `secret-literal`, `provider-key`, `private-key`] tokens and ids come from `crypto.randomUUID` or `crypto.getRandomValues`, never `Math.random`; passwords go through `Bun.password`; secrets are compared with `crypto.timingSafeEqual`; no key in code. A04:2025, ASVS V11
8. (S+R) [`tls-unverified`, and `tools/db-security-scan.sh` for a database connection] CORS never reflects the origin together with credentials; no stack or driver message in a response (`database-security` §5); no docs or debug route without a guard in production; no skipped certificate check. A02:2025, API8:2023
9. (R) a guard or permission check that throws must deny: no `catch` that continues (`backend-auth` §6). A failed multi-step write rolls back. One global error handler. A10:2025
10. (R) bank and payment callbacks (BCEL, LDB, JDB) verify the signature over the raw body, read amount and currency again on the server, and are idempotent on the provider's reference. API10:2023, A08:2025
11. (`decision`, never a `fix`) list limits, body and upload size limits and a timeout on outbound calls (`backend-auth` §5). API4:2023
12. (R) a failed login, a permission denial and an export write a log line or an audit row without secret values (`database-security` §8). A09:2025, ASVS V16

SQL text, sort and search input, bound values in logs and database roles (`database-security` §2, §5, §6) belong to the `code` review and `tools/db-security-scan.sh`, not here.
