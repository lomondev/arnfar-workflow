---
name: backend-error-validation
description: >-
  AppError typed errors, status codes and Elysia t validation in Arnfar Bun + Elysia backends. Use when throwing or handling an error, validating a body, query or params, or shaping an error response, as in "handle this error", "what status should this be", "why is this a 500", "validate this input".
---

# Errors and validation (Elysia)

## 1. Typed errors

`src/core/errors/AppError.ts`. Throw these from any layer; the `errorHandler` plugin turns them into responses. A use case or entity never sets a status itself.

| Class | Status | `code` | Use for |
|---|---|---|---|
| `DomainError(message)` | 400 | `DOMAIN_ERROR` | an invariant of the entity is broken by the input |
| `UnauthorizedError()` | 401 | `UNAUTHORIZED` | no or invalid identity (normally the guard's job) |
| `ForbiddenError(message?)` | 403 | `FORBIDDEN` | identity known, permission or tenant missing |
| `NotFoundError(resource, id?)` | 404 | `NOT_FOUND` | the row does not exist **in the caller's tenant** |
| `ConflictError(message)` | 409 | `CONFLICT` | duplicate, stale version, wrong state for the action |
| `ValidationError(message)` | 422 | `VALIDATION_ERROR` | a business validation the `t` schema cannot express |
| `RuleError(message, code, params)` | 422 | your `code` | a refusal the screen shows in the user's language: stable `code`, `params` as strings (dates `YYYY-MM-DD`, amounts as whole-kip digits) |
| `ServiceUnavailableError()` | 503 | `SERVICE_UNAVAILABLE` | a dependency needed for a security decision is down (fail closed) |

Rules:
- **Expected outcomes are typed errors, never `throw new Error(...)`.** A plain `Error` becomes a 500 and pages someone.
- A row of another tenant is `NotFoundError`, not `ForbiddenError`: do not confirm that it exists.
- `message` is safe to show and contains no SQL, no row data beyond what the caller sent, no secret. Screens translate by `code` (and `params`), so `code` is part of the contract: list every code a route can return in the contract's Errors line.
- Add a subclass only when a client must tell it apart. Never put a `code` property on an error that is not an `AppError`: Elysia 1.4 copies it into the hook's `code` and the handler misreads it.
- If the repo has no `UnauthorizedError`, `RuleError` or `ServiceUnavailableError` yet (the template has the first five classes), add the one you need to `AppError.ts` exactly as above.

## 2. The error handler

One plugin, `presentation/middleware/errorHandler.ts`, registered globally **with `{ as: "global" }`** (without it Elysia drops a plugin's `onError` for routes added by the parent). Order inside it:

1. `AppError` → its status, `{ error: { code, message, statusCode, params? } }`.
2. `CIAMAuthError` (from `@arnfar-platform/ciam-client`) → its status and code.
3. Elysia codes: `NOT_FOUND` → 404 `NOT_FOUND` "Route not found"; `PARSE` → 400 `INVALID_INPUT` "Malformed request body"; `VALIDATION` (`"validator" in error`) → 422 `VALIDATION_ERROR` with a masked detail.
4. Postgres errors, found by walking `.cause` (Drizzle wraps the postgres.js error in a `DrizzleQueryError`):

| SQLSTATE | Status | `code` | Message |
|---|---|---|---|
| `22P02`, `22008`, `22023` | 400 | `INVALID_INPUT` | "One of the request fields has an invalid format." |
| `23505` | 409 | `CONFLICT`, or a specific code per `constraint_name` | a fixed sentence per constraint ("This reference number is already used in this branch.") |
| `23503` | 409 | `FK_VIOLATION` | "A referenced record does not exist or is still in use." |
| `23502` | 400 | `MISSING_FIELD` | names the column only |
| `23514` | 400 | `CHECK_VIOLATION` | a fixed sentence per constraint |
| `40001`, `40P01` | 409 | `RETRY` | "The record changed at the same time. Please retry." |
| `53300`, `57P03` (and PgBouncer `08P01` busy messages) | 503 + `retry-after` | `DATABASE_BUSY` | "The database is busy. Please retry in a moment." |
| custom trigger codes (`AP002`...) | as the repo defines | as the repo defines | the repo's fixed sentence |

5. Anything else → 500 `INTERNAL_ERROR` "Internal server error", logged once with `errField(err)` (`structured-logging`).

```ts
interface PostgresLikeError {
  code?: string;
  constraint_name?: string;
  column?: string;
}

/** Drizzle wraps the postgres.js error; walk `.cause` to the object that carries the SQLSTATE. */
export function unwrapPgError(e: unknown): PostgresLikeError | null {
  let cur = e as { code?: unknown; cause?: unknown } | undefined;
  for (let depth = 0; cur && depth < 5; depth++) {
    if (typeof cur.code === "string" && /^[0-9A-Z]{5}$/.test(cur.code)) return cur as PostgresLikeError;
    cur = cur.cause as typeof cur;
  }
  return null;
}
```

**Never return `err.detail` or `err.message` of a Postgres error.** `detail` holds row values (`Key (code)=(1100) already exists`), and `message` holds table and constraint names. Map each constraint the feature can violate to a fixed sentence; the generic fallback is the table's sentence above. A handler that returns `detail` today is existing debt: fix it when the task touches that branch.

The handler logs nothing for 4xx (the request line records it, `structured-logging`), and validation details are masked before they reach a log or a response (`safeValidationDetail` in `acc-arnfar-center`: hides cookie, authorization and `x-api-key` values).

## 3. Request validation with `t`

Validation is declared on the route, so Elysia answers 422 before the controller runs. Never zod on the backend, never hand parsing in a controller.

```ts
import { Elysia, t } from "elysia";

export const CreateAccountBody = t.Object(
  {
    code: t.String({ minLength: 1, maxLength: 20, pattern: "^[0-9A-Za-z-]+$" }),
    name: t.Object({ lo: t.String({ minLength: 1, maxLength: 200 }), en: t.Optional(t.String({ maxLength: 200 })) }),
    parentId: t.Optional(t.Nullable(t.String({ format: "uuid" }))),
    openingBalanceLak: t.Optional(t.Integer({ minimum: 0 })),
  },
  { additionalProperties: false },
);

export const AccountParams = t.Object({ id: t.String({ format: "uuid" }) });

export const ListAccountsQuery = t.Object({
  page: t.Optional(t.Numeric({ minimum: 1 })),
  limit: t.Optional(t.Numeric({ minimum: 1, maximum: 200 })),
  q: t.Optional(t.String({ maxLength: 100 })),
});
```

Rules:
- Every string has `maxLength`; every number has bounds; ids have `format: "uuid"` (a non-uuid id otherwise reaches Postgres as a `22P02`).
- `additionalProperties: false` on bodies, so a client cannot set `hofId`, `createdBy` or `status` through the body. Tenant and actor come from guards (`backend-auth`).
- Query numbers are `t.Numeric` (strings on the wire). Money in the body is an integer in the smallest unit the table uses (whole kip for LAK) or a decimal string; never a float (`backend-postgres`).
- `t.Partial(...)` for PATCH; `t.Nullable` only where the contract lets a client clear a field.
- Shape lives in `t`; rules that need data (a duplicate code, a closed period, a balance) live in the use case and throw typed errors.

## 4. Tests

For each route: one test per status the contract's Errors line lists, through `app.handle(...)` with the real `errorHandler` and a fake repository. Assert the body's `code`, never the English message. One test that a Postgres error with `detail` produces a response without that detail.

## 5. Checklist

- [ ] An expected outcome throws the typed error of the table in section 1, with its status; no `throw new Error(...)`; no status set in a use case or entity
- [ ] A row of another tenant is a `NotFoundError`, never a `ForbiddenError` (section 1)
- [ ] `message` holds no SQL, row data or secret; every `code` a route can return is in the contract's Errors line; no `code` property on an error that is not an `AppError` (section 1)
- [ ] A refusal the screen translates is a `RuleError` with a stable `code` and string `params` (section 1)
- [ ] `errorHandler` is registered with `{ as: "global" }`; no Postgres `detail` or `message` reaches a response; each constraint the feature can violate has a fixed sentence (section 2)
- [ ] Postgres errors, found by walking `.cause`, map as the table of section 2 (`23505` and `23503` to 409); anything else is 500 `INTERNAL_ERROR`, logged once with `errField`; nothing is logged for a 4xx; validation details are masked (section 2)
- [ ] Every route that reads body, query or params declares a `t` schema; no zod on the backend, no hand parsing in a controller (section 3)
- [ ] Every string has `maxLength`, every number has bounds, ids have `format: "uuid"`; bodies have `additionalProperties: false`; query numbers are `t.Numeric`; money is an integer or a decimal string, never a float (section 3)
- [ ] PATCH uses `t.Partial`; `t.Nullable` only where the contract lets a client clear the field; a rule that needs data lives in the use case (section 3)
- [ ] One route test per status of the Errors line, asserting `code`, not the message; one test that a Postgres `detail` never reaches the response (section 4)
