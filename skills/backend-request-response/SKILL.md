---
name: backend-request-response
description: >-
  Request and response shapes for Arnfar Bun + Elysia APIs (t schemas, DTOs, lists). Use when designing, naming or reviewing a DTO, choosing optional versus nullable, shaping a list or nested relation, or replacing a hard-coded status string, as in "what should this endpoint return", "add pagination".
---

# Request and response (Elysia)

The repo's existing endpoints of the same kind win: open one before designing a new shape, and match it.

## 1. Naming and placement

- JSON is **camelCase** on the wire (`normalBalance`, `parentId`, `createdAt`). Database columns are snake_case; the repository maps them (`backend-postgres`).
- `application/dto/<Feature>Dto.ts`: TypeScript interfaces (`AccountDto`, `CreateAccountInput`, `UpdateAccountInput`) and mappers `toAccountDto(entity): AccountDto`. No Elysia import.
- `presentation/validation/<feature>Schemas.ts` (or the route file for one route): the `t` schemas (`CreateAccountBody`, `AccountParams`, `ListAccountsQuery`). Keep each schema and its input interface in step: `Static<typeof CreateAccountBody>` must be assignable to `CreateAccountInput`, checked by a type-level line in the schema file:

```ts
import { t, type Static } from "elysia";
import type { CreateAccountInput } from "../../application/dto/AccountDto";

export const CreateAccountBody = t.Object(
  {
    code: t.String({ minLength: 1, maxLength: 20 }),
    name: t.String({ minLength: 1, maxLength: 200 }),
    type: t.Union([t.Literal("asset"), t.Literal("liability"), t.Literal("equity"), t.Literal("income"), t.Literal("expense")]),
    currency: t.Optional(t.String({ minLength: 3, maxLength: 3 })),
    parentId: t.Optional(t.String({ format: "uuid" })),
    description: t.Optional(t.String({ maxLength: 500 })),
  },
  { additionalProperties: false },
);

/** Fails to compile when the schema and the use case input drift apart. */
const _bodyMatchesInput: (b: Static<typeof CreateAccountBody>) => CreateAccountInput = (b) => b;
void _bodyMatchesInput;
```

## 2. Request rules

- Required fields are plain; optional ones `t.Optional`; a field a client may clear is `t.Optional(t.Nullable(...))` and the contract says so.
- Never accept tenant ids (`hofId`, `comId`, `branchId`), the actor (`createdBy`), `status` transitions or computed totals in a create or update body. Tenant and actor come from the guards (`backend-auth`); status changes are their own action endpoints (`POST /:id/post`, `/:id/void`).
- Bilingual text is an object `{ lo: string; en?: string }` when the table stores both; the repo's `nameSchemas` (or equivalent) defines it once. Reuse it.
- Money: whole kip for LAK as an integer (`amountLak`), other currencies as a decimal string with the scale the table uses (`"12.50"`), plus the currency code. Never a float.
- Dates without time: `YYYY-MM-DD` strings (`t.String({ format: "date" })`); instants: ISO 8601 with `Z`.

## 3. Response rules

There is no success envelope. A route returns the thing itself:

| Endpoint | Status | Body |
|---|---|---|
| `GET /:id` | 200 | the DTO |
| `POST /` | 201 | the created DTO |
| `PUT` / `PATCH /:id` | 200 | the updated DTO |
| `POST /:id/<action>` | 200 | the DTO after the action |
| `DELETE /:id` | 204 | nothing (or 200 with the DTO when the contract needs the final state) |
| list | 200 | `{ items, total, page, limit }` |
| server-paged table | 200 | `{ items, total }` (+ `tabCounts` where the screen has tabs) |
| errors | 4xx/5xx | `{ error: { code, message, statusCode, params? } }` (`backend-error-validation`) |

Set the status with `set.status = 201` in the route (or return `status(201, dto)` where the repo uses Elysia's `status` helper); the use case returns plain data.

### Lists

Two forms exist; use the one the screen needs and the repo already has:

- **Page lists**: query `page` (default 1) and `limit` (default 50, maximum 200), `offset = (page - 1) * limit`, response `{ items, total, page, limit }`.
- **Server-paged tables** (large tables with column filters): `acc-arnfar-center/backend/src/presentation/http/pagedList.ts` (`pagedQueryFields`, `pageWindow`, `ilikeContains`, `ilikePrefix`): query `limit` (default 30, maximum 200) and `offset`, response `{ items, total }`. Text filters are escaped `ILIKE` matches; reuse the helper instead of writing `%${value}%`.

Every list has a stable order with a unique tie-breaker (`ORDER BY created_at DESC, id DESC`); otherwise rows repeat or vanish between pages. `total` comes from the same filters as `items`.

### Nested relations

A related record the screen shows is an object, not a bare id: `parent: { id, code, name } | null`, `createdBy: { id, name }`. Fetch them with a join or one batched query per relation in the repository; never one query per row (N+1). Keep nesting one level deep; a deeper need is its own endpoint.

### Fixed sets

Statuses and types are string-literal unions shared by the DTO and the `t` schema (`type JournalStatus = "draft" | "posted" | "voided"`), declared once in `domain/valueObjects/`. Never compare against a string typed inline at the call site.

## 4. Checklist

- [ ] Same shape as the repo's existing endpoint of the same kind (top of the skill)
- [ ] JSON keys are camelCase; DTO interfaces and `toXxxDto` mappers in `application/dto/` with no Elysia import; `t` schemas in `presentation/validation/` or the route file (section 1)
- [ ] `t` schema with bounds and `additionalProperties: false`; matches the input interface at compile time (section 1)
- [ ] No tenant, actor, status or computed field in a create or update body; a status change is its own action endpoint (section 2)
- [ ] An optional field is `t.Optional`; `t.Nullable` only where the contract lets a client clear the field; bilingual text reuses the repo's `{ lo, en? }` schema (section 2)
- [ ] Response is the DTO (or the list form) with no success envelope; status codes as in the table of section 3 (201 for create, 204 for delete); the use case returns plain data and sets no status; errors are `{ error: { code, message, statusCode } }`
- [ ] Lists have a stable order with a unique tie-breaker, a bounded `limit` (at most 200), `total` from the same filters, and text filters through the escaped `ILIKE` helper, not `%${value}%` (section 3, Lists)
- [ ] Relations are nested objects, not bare ids, one level deep, fetched without N+1 (section 3, Nested relations)
- [ ] Statuses and types are literal unions declared once in `domain/valueObjects/`; no status string typed inline at a call site (section 3, Fixed sets)
- [ ] Money is whole kip as an integer (`amountLak`) or a decimal string with a currency code, never a float; dates are `YYYY-MM-DD`, instants ISO 8601 with `Z` (section 2)
