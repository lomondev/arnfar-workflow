---
name: backend-crud
description: >-
  Full CRUD endpoints through every layer of an Arnfar Bun + Elysia + Drizzle backend. Use when adding, extending or reviewing an endpoint that reads, writes, deletes or voids a resource, as in "add a POST endpoint", "build the list with filters", "implement update", "make a delete" or "CRUD for X".
---

# CRUD (Elysia + Drizzle)

Open one existing resource of the same kind in the repo first (`acc-arnfar-center`: `Account`, `CreateAccountUseCase`, `AccountController`) and match it. Shapes: `backend-request-response`; errors: `backend-error-validation`; tenant and guards: `backend-auth`; SQL: `backend-postgres`.

## 1. Operation map

| Operation | Route | Use case | Repository | Success | Errors to list in the contract |
|---|---|---|---|---|---|
| Create | `POST /` | `CreateXUseCase` | `findByCode(tenant, code)`, `save(entity)` | 201 + DTO | 409 `CONFLICT` (duplicate), 422 `VALIDATION_ERROR`, 403, 402 when a quota applies |
| Get | `GET /:id` | `GetXUseCase` (or the controller calls the repository for a plain read) | `findById(tenant, id)` | 200 + DTO | 404 `NOT_FOUND` |
| List | `GET /` | `ListXUseCase` | `findAll(tenant, filters, page)` → `{ items, total }` | 200 + list | 422 for bad filters |
| Update | `PUT` or `PATCH /:id` | `UpdateXUseCase` | `findById`, `update(entity, expectedVersion)` | 200 + DTO | 404, 409 (duplicate or stale `rowVersion` or wrong status), 422 |
| Delete | `DELETE /:id` | `DeleteXUseCase` | `delete(tenant, id)` or a status change | 204 | 404, 409 `FK_VIOLATION` or "in use" |
| Action | `POST /:id/<verb>` | `<Verb>XUseCase` | `findForUpdate`, `update` in one transaction | 200 + DTO | 404, 409 wrong state |

Every row: route behind the guards, tenant from `tenantOf(headers)`, actor from `user.userId`.

## 2. Create

```ts
import type { AccountRepository } from "../../domain/repositories/AccountRepository";
import { Account } from "../../domain/entities/Account";
import { ConflictError } from "../../core/errors/AppError";
import { toAccountDto, type AccountDto, type CreateAccountInput } from "../dto/AccountDto";
import type { Tenant } from "../../domain/valueObjects/Tenant";

export class CreateAccountUseCase {
  constructor(private readonly accounts: AccountRepository) {}

  async execute(tenant: Tenant, actorId: string, input: CreateAccountInput): Promise<AccountDto> {
    if (await this.accounts.findByCode(tenant, input.code)) {
      throw new ConflictError(`Account code ${input.code} already exists`);
    }
    const account = Account.create({ ...input, ...tenant, createdBy: actorId });
    const saved = await this.accounts.save(account);
    return toAccountDto(saved);
  }
}
```

- The duplicate check gives a readable 409, but the **unique index is the real guard** (two requests can pass the check together): the error handler maps its `23505` by constraint name to the same code.
- `Account.create` validates invariants and assigns the id; the use case never builds a row.
- Publish the created event after the save returns (`backend-events`), report quota usage when the resource is counted (`backend-auth` §4).

## 3. Get by id

`findById(tenant, id)` filters by id **and** tenant; null → `NotFoundError("Account", id)`. Nested relations the screen shows come in the same query (join) or one batched query, never a query per relation per call site.

## 4. List

- Filters arrive as a typed `t` query (`backend-request-response`); the repository turns each present filter into a condition and ignores absent ones.
- Text filters through the escaped `ILIKE` helper; sort fields through an allowlist (`{ code: account.code, createdAt: account.createdAt }`), with `id` as the final tie-breaker.
- `items` and `total` from the same `where`: run the count with the same conditions (`db.select({ n: count() })`) or a window `count(*) over()`.
- Relations for the whole page in one query per relation (`inArray(ids)`), then mapped in memory: no N+1.
- Bounded `limit` (maximum 200); no "all rows" option.

## 5. Update

1. Load inside a transaction with `findForUpdate(tenant, id)` when the update depends on the current state; else `findById`.
2. Null → 404. A state that forbids the edit (posted, voided, a closed period) → `ConflictError` or a `RuleError` with a code the screen translates.
3. `entity.update(changes)` returns a new entity (entities are immutable).
4. Save with the version the client read: `UPDATE ... SET ..., row_version = row_version + 1 WHERE id = <id> AND <tenant> AND row_version = <rowVersion>` (`<id>` and `<rowVersion>` are bound parameters, never text joined into the statement); 0 rows → `ConflictError("The record was changed by someone else")`.
5. PATCH changes only the fields present; `null` clears a field only where the contract allows it.

## 6. Delete or void

| Data | Action |
|---|---|
| Accounting, payroll, tax, asset or any record a document or journal can point at | **never deleted**: an action (`POST /:id/void`, `/:id/cancel`, `/:id/deactivate`) sets the status, keeps the row and its audit fields |
| A draft nothing references yet, or a pure setting | hard `DELETE ... WHERE id AND tenant`; 0 rows → 404; a `23503` → 409 `FK_VIOLATION` with a fixed sentence ("still in use") |

Lists of active records filter the status (`is_active = true`, `status <> 'voided'`); an "include inactive" filter is explicit.

## 7. Controller and route

```ts
import { Elysia } from "elysia";
import { db } from "../../database";
import { getServiceCode } from "../../config";
import { DrizzleAccountRepository } from "../../infrastructure/repositories/DrizzleAccountRepository";
import { CreateAccountUseCase } from "../../application/usecases/CreateAccountUseCase";
import { GetAccountUseCase } from "../../application/usecases/GetAccountUseCase";
import { CreateAccountBody, AccountParams } from "../validation/accountSchemas";
import { tenantOf } from "../http/tenant";

const accounts = new DrizzleAccountRepository(db);
const createAccount = new CreateAccountUseCase(accounts);
const getAccount = new GetAccountUseCase(accounts);

export const accountRoutes = new Elysia({ prefix: `/api/${getServiceCode()}/accounts` })
  .post(
    "/",
    async ({ body, headers, user, set }) => {
      const dto = await createAccount.execute(tenantOf(headers), user.userId, body);
      set.status = 201;
      return dto;
    },
    { body: CreateAccountBody },
  )
  .get("/:id", ({ params, headers }) => getAccount.execute(tenantOf(headers), params.id), { params: AccountParams });
```

A controller class, when the repo uses one (`AccountController`), holds these handler bodies; the route stays declarative. Neither touches Drizzle.

## 8. Tests per operation

| Operation | Use case tests (fakes) | Route tests (`app.handle`) |
|---|---|---|
| Create | success; duplicate → `ConflictError`; invariant broken → `DomainError` | 201 body; 422 on a bad body; 409 code; actor is `user.userId` |
| Get | found; other tenant → `NotFoundError` | 404 code |
| List | filters applied; empty page; `total` with filters | bounds on `limit` → 422 |
| Update | stale version → `ConflictError`; forbidden state → `ConflictError` or `RuleError` | 409 code |
| Delete or void | in use → 409; void keeps the row | 204 or 200 |

Branching, money and state rules always get a test; a `tests: none` line is not allowed for them.

## 9. Checklist

- [ ] Every route behind the guards; tenant from `tenantOf(headers)`, actor from `user.userId` (section 1)
- [ ] Every query filtered by tenant, also get, update and delete by id; other tenant's row is 404 (`NotFoundError`) (sections 3, 6)
- [ ] Unique index behind every duplicate check, mapped by constraint name (section 2)
- [ ] The entity's `create()` validates and assigns the id; the use case builds no row; route and controller touch no Drizzle (sections 2, 7)
- [ ] Update guarded by `row_version` (or a row lock) where two people edit: bound parameters, 0 rows is a `ConflictError`; `findForUpdate` in a transaction when the write depends on the current state (section 5)
- [ ] A state that forbids the edit (posted, voided, closed period) is a `ConflictError` or `RuleError`; PATCH changes only the fields present (section 5)
- [ ] Records others can reference are voided through an action endpoint, never deleted; a hard delete is for a draft or a setting only: 0 rows is 404, `23503` is 409 `FK_VIOLATION` (section 6)
- [ ] Lists: filters as a typed `t` query, stable order with `id` last, sort from an allowlist, text filters through the escaped `ILIKE` helper, `limit` at most 200 and no "all rows", `total` with the same filters, no N+1; lists of active records filter the status (sections 4, 6)
- [ ] A nested relation comes in the same query or one batched query, never a query per row (sections 3, 4)
- [ ] Status codes and error codes match the contract's Errors line and the table of section 1 (201 for create, 204 for delete)
- [ ] The created event is published after the save returns; quota usage is reported for a counted resource (section 2)
- [ ] Tests per operation as the table of section 8; branching, money and state rules always have one
