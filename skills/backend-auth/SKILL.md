---
name: backend-auth
description: >-
  Auth, permission, tenant rules in Arnfar Bun + Elysia backends (CIAM, API keys). Use when protecting a route, checking a role or permission, scoping data to a head office, company or branch, calling or exposing an internal API, or enforcing a quota or plan limit, even if only the endpoint is named.
---

# Auth, permissions and tenancy

Sign-in belongs to CIAM, membership and menus to Organization, plan limits to Subscription. A feature never implements any of them again; it **asks** them through the guards below. The repo's own middleware wins where it exists (`acc-arnfar-center`: `serviceAuth`, `tenantGuard`, `menuAccessGuard`, `billingLockGuard`); read it before adding a check.

These are domain triggers in the platform SDLC: a change to a guard, a permission check or a tenant filter is lane C, developed and reviewed on Opus.

## 1. Who is calling

| Caller | Guard | Gives the route |
|---|---|---|
| A signed-in user of an app | `serviceAuth = ciamGuard({ ciamUrl, apiKey, publicPaths, cacheTTL, autoRefresh })` from `@arnfar-platform/ciam-client`, mounted once in `index.ts` (template: `presentation/middleware/ciam.ts`) | `user: { userId, email, roles, services }` |
| Another service (internal API of a module) | `requireApiKey("<module>")` then `requirePermission("<perm>")` from `@arnfar-platform/shared`, on the internal route group | `serviceId`, `permissions` |
| Role or service access on top of a session | `requireRole("<role>")`, `requireServiceAccess("<serviceId>")` | refuses with 403 |

Rules:
- **No local token verification in an app.** No `JWT_SECRET`, no `jsonwebtoken` in app code: CIAM verifies (`ciamGuard` caches the answer briefly).
- `publicPaths` is an allowlist of exact paths or `/*` prefixes (health, swagger, the sign-in proxy). On a public path `ciamGuard` gives `userId: ""`; a handler that needs a user checks `user.userId` and throws `UnauthorizedError` when it is empty. Never widen `publicPaths` to make a route work.
- Internal routes (`/internal/*`) are never reachable with only a user session, and never public.

## 2. Tenant context

The frontend sends `x-hof-id`, `x-com-id`, `x-branch-id` from the account switcher. **Those headers are claims, not facts**: a user can set them to any tenant. Before any route reads or writes tenant data:

1. The tenant guard (`acc-arnfar-center`: `presentation/middleware/tenantGuard.ts`) checks the triplet against the verified user's **active memberships** from Organization (cached per user) and refuses a mismatch with 403. Organization unreachable: 503 (fail closed), unless the repo's documented switch says otherwise.
2. `x-user-id`, when sent, must equal `user.userId`. The actor of a write is always `user.userId`, never a header default such as `?? "system"`.
3. The route reads the tenant once, through one helper that throws a typed error, and passes it to the use case. The type lives in the domain (`domain/valueObjects/Tenant.ts`: `export type Tenant = { hofId: string; comId: string; branchId: string }`), the helper in `presentation/http/tenant.ts`:

```ts
import { ValidationError } from "../../core/errors/AppError";
import type { Tenant } from "../../domain/valueObjects/Tenant";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** The verified tenant of this request. Call only on routes behind the tenant guard. */
export function tenantOf(headers: Record<string, string | undefined>): Tenant {
  const hofId = headers["x-hof-id"];
  const comId = headers["x-com-id"];
  const branchId = headers["x-branch-id"];
  if (!hofId || !comId || !branchId || ![hofId, comId, branchId].every((v) => UUID.test(v))) {
    throw new ValidationError("Missing or invalid organization context");
  }
  return { hofId, comId, branchId };
}
```

4. Every repository method on tenant data takes the `Tenant` and filters by it (`backend-postgres` §4). A row of another tenant is "not found".
5. A repo without a tenant guard (the template has only `orgAccess.assertHeadOfficeOwner`) must not start reading tenant data from headers on its own: that is a missing guard, so raise it as an open question (lane C) instead of trusting the headers.

## 3. Menu and action permissions

Organization grants each user, per branch, the menus of each service and the actions on them (`create`, `read`, `update`, `delete`, `export`, `import`, as the service's `info.json` declares). The repo enforces them centrally:

- `acc-arnfar-center`: `menuAccessGuard` maps METHOD + route pattern to a rule (`application/menu-access/routeRules.ts`) and decides from Organization's permissions (60 s cache, last known good while Organization is down); `MENU_ACCESS_MODE` is `off`, `monitor` or `enforce`.
- **A new route gets its rule in the same task.** A route with no rule is `unmapped`, which the guard refuses in enforce mode. Never add an owner or admin bypass in a handler.
- Repos without a central guard: check the permission in a `beforeHandle` through the repo's Organization client, and fail closed (503 `ServiceUnavailableError`) when it cannot answer.
- A role check (`requireRole`) is for platform roles only; business permissions come from Organization.

## 4. Plan limits (Subscription)

`billing/entitlements.ts` (quota-guard, vendored as `@arnfar-platform/quota-guard`):
- Gate on the server, never only in the UI: `beforeHandle: [membershipCheck, quotaFor("<feature_key>", { currentUsage })]`. Membership first, so a stranger never learns the plan's limits. Over the limit: 402 `{ reason: "quota_exceeded", limit, used }`.
- After the write succeeds, report usage: `entitlements().report(headOfficeId, "<feature_key>", { mode: "set", value })` (never throws; retried from an outbox).
- Billing outages fail open by the SDK policy, except features declared `failMode: "closed"`. Do not change that policy in a feature.
- A company locked for an unpaid invoice is refused by the repo's billing lock guard (`billingLockGuard` in `acc-arnfar-center`); new write routes sit behind it.

## 5. Calling another service

Through the repo's one client helper (template: `infrastructure/clients/moduleClients.ts` `moduleRequest`; library: `ModuleClient` in `@arnfar-platform/shared`), which sends `x-api-key` from `CIAM_API_KEY` and forwards `x-request-id` (`structured-logging`). Rules:
- Base URLs from lazy getters over env vars (`CIAM_URL`, `ORGANIZATION_URL`, `SUBSCRIPTION_URL`, ...), read after Vault.
- A timeout on every call (`signal: AbortSignal.timeout(8000)` or the helper's option). The template's `moduleRequest` has none: add it in the helper, not at call sites.
- A non-2xx answer becomes a typed error with the module's `code`, never the module's raw body in your response.
- Never send the user's cookie or token to a module unless the module's contract asks for it (cross-app calls with the user's session are declared in `contracts.md`).
- A new call to another repo's endpoint is a contract dependency: check `docs/platform/contracts.md` and name it in the plan.

## 6. Never

- Log or return a token, cookie, API key or Vault value.
- Trust an id from the body or a header for the tenant or the actor.
- Catch a guard's error and continue.
- Add a "dev mode" that skips a guard; use the repo's documented switches (`TENANT_GUARD_ENFORCE`, `MENU_ACCESS_MODE`) only as the owner sets them.

## 7. Tests

For each protected route, through `app.handle(...)` with fake guards and clients:
- no user → 401; a user of another tenant (triplet not in memberships) → 403; the right tenant without the menu action → 403 (enforce mode); Organization down → 503;
- a row of another tenant by id → 404;
- over the quota → 402, and usage reported after a successful write;
- the actor stored is `user.userId`, whatever `x-user-id` says.

## 8. Checklist

- [ ] Every user route sits behind `serviceAuth`; no local token check (`JWT_SECRET`, `jsonwebtoken`); `publicPaths` not widened; a public-path handler that needs a user throws `UnauthorizedError` on an empty `user.userId` (section 1)
- [ ] `/internal/*` routes take `requireApiKey` then `requirePermission`; never public or open to a user session alone (section 1)
- [ ] A route on tenant data sits behind the tenant guard and reads the tenant once through `tenantOf(headers)`; no tenant or actor from the body, a raw header or a default (`?? "system"`); the actor is `user.userId` (sections 2, 6)
- [ ] Every repository method on tenant data takes the `Tenant` and filters by it; another tenant's row is not found (section 2)
- [ ] A new route has its menu-access rule in the same task; no owner or admin bypass in a handler; `requireRole` only for platform roles; a permission source that is down fails closed with 503 (section 3)
- [ ] A counted feature is gated on the server (`membershipCheck` before `quotaFor`, 402 over the limit) and reports usage after the write; a new write route sits behind the billing lock guard; the SDK's fail-open policy is not changed (section 4)
- [ ] A call to another service uses the repo's one client helper, with a timeout and a base URL from a lazy getter; a non-2xx answer becomes a typed error, never the module's raw body; the user's cookie or token is not forwarded (section 5)
- [ ] No token, cookie, API key or Vault value logged or returned; no guard error caught and ignored; no "dev mode" that skips a guard (section 6)
- [ ] Tests per protected route: 401, 403 for another tenant, 403 without the action, 404 for another tenant's row, 402 over the quota; the stored actor is `user.userId` (section 7)
