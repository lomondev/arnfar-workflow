---
name: backend-standard
description: >-
  Hub for Arnfar backends on Bun + Elysia 1.4 + Drizzle + PostgreSQL (layers, layout, startup, tests). Use when structuring or changing a backend, adding a module or route, or working under backend/src, as in "where should this go", "add an endpoint", "clean architecture". Names the sibling skills.
---

# Backend standard (Bun + Elysia + Drizzle)

The reference is `arnfar-dev-template/backend` and its `backend/CLAUDE.md`; the most complete real code is `acc-arnfar-center/backend`. **The repo's own `CLAUDE.md` and one existing module of the same kind win over this skill**: read them first and follow them where they differ.

Sibling skills, read when the task needs them:

| Need | Skill |
|---|---|
| a CRUD endpoint end to end | `backend-crud` |
| Drizzle schema, migration, query, transaction, lock | `backend-postgres` |
| keys, relations, indexes, growth, other databases | `database-design` |
| SQL injection, data leaks, database roles, encryption | `database-security` |
| `t` schemas, DTOs, response and list shapes | `backend-request-response` |
| typed errors, the error handler, Postgres error mapping | `backend-error-validation` |
| guards, permissions, tenant scope, API keys, quota | `backend-auth` |
| RabbitMQ publish and consume | `backend-events` |
| log lines | `structured-logging` |

## 1. The layers

```
Route (Elysia, t schemas, guards) → Controller → Use case → Domain entity → Repository → Drizzle / HTTP
```

| Layer | Folder | Owns | Never |
|---|---|---|---|
| Route | `presentation/routes/` (`t` schemas in the route file or `presentation/validation/`) | path, method, `t` schemas for body, query and params, guards, DI wiring | business rules, Drizzle |
| Controller | `presentation/controllers/` | maps the request context (user, tenant, input) to use case calls, shapes the HTTP result | Drizzle, business rules |
| Use case | `application/usecases/` | one business operation, its rules, its transaction boundary through the repository, events after the write | Elysia types, `set.status`, raw SQL |
| DTO | `application/dto/` | TypeScript interfaces for use case input and output, mappers `toXxxDto(entity)` | logic, Elysia `t` |
| Entity | `domain/entities/` | invariants of one aggregate: private constructor, `create()` validates and assigns the id, `reconstitute()` hydrates without validation; immutable, mutators return a new instance | I/O, `Date.now()` hidden inside rules (pass the clock in) |
| Repository interface | `domain/repositories/` | what the use case needs, in domain terms | Drizzle types |
| Repository | `infrastructure/repositories/` | Drizzle (or HTTP to a module), `toDomain(row)` and `toRow(entity)` mappers, tenant filters on every query | business rules, logging |
| Clients | `infrastructure/clients/` | calls to CIAM, Organization, Subscription, Drive, Notification and other modules with `x-api-key` | business rules |
| Events | `infrastructure/events/` | publisher and consumers | business rules beyond calling a use case |
| Errors | `core/errors/` | `AppError` and its subclasses | HTTP framework imports |

Dependencies point inward only: presentation → application → domain ← infrastructure. A use case imports a repository **interface**, never `Drizzle...Repository`.

Some mature repos (`acc-arnfar-center`) also have routes that query `db` directly, especially for reports and paged lists. Leave existing ones alone; new code follows the layers unless the repo's `CLAUDE.md` allows a direct read model for that kind of endpoint, and then the query still lives in one function in `infrastructure/` (a read model), not inline in the route.

## 2. Layout

```
backend/
├── drizzle/                     generated SQL migrations + meta/_journal.json
├── drizzle.config.ts            schema ./src/database/schema/index.ts, out ./drizzle, dialect postgresql
├── scripts/                     seed, migrate, guards
└── src/
    ├── index.ts                 startup and route registration
    ├── config.ts                lazy getters: getServiceCode(), getVaultSecretPath()
    ├── core/errors/AppError.ts
    ├── domain/{entities,repositories}/
    ├── application/{usecases,dto}/
    ├── infrastructure/{repositories,clients,events,email}/
    ├── presentation/{routes,controllers,middleware,plugins,validation,http}/
    ├── database/index.ts        postgres.js client + drizzle(client, { schema })
    ├── database/schema/{index.ts,enums.ts,tables/,views/,triggers/,functions/}
    ├── billing/                 Subscription entitlements (quota-guard)
    └── lib/                     vault-loader, log-sanitizer, log, small plumbing
```

File names: `PascalCase` for classes (`CreateAccountUseCase.ts`, `AccountController.ts`, `DrizzleAccountRepository.ts`), `camelCase` for route and helper modules (`accountRoutes.ts`, `pagedList.ts`). Tests sit beside the file: `CreateAccountUseCase.test.ts`.

## 3. Startup order (index.ts)

Strict, because the database credentials come from Vault:

1. `await loadSecretsFromVault([getVaultSecretPath()])` (the repo's `lib/vault-loader.ts`; existing `process.env` wins).
2. `initPublisher()` (RabbitMQ; non-blocking, the app runs without it).
3. `await import("./database")`.
4. Route modules through dynamic `import()` (they build repositories from `db` at module scope).
5. `new Elysia().use(serviceAuth).use(cors).use(swagger).use(errorHandler).use(requestLogger).use(healthRoutes).use(...routes).listen(PORT)`.

**Never import `database` or a route module statically from `index.ts` or from any module loaded before step 3.** A static import reads `DATABASE_URL` before Vault has set it.

## 4. Manual DI

No container. Each route file builds its graph once (or per request when the graph needs request data):

```ts
import { Elysia, t } from "elysia";
import { db } from "../../database";
import { DrizzleAccountRepository } from "../../infrastructure/repositories/DrizzleAccountRepository";
import { CreateAccountUseCase } from "../../application/usecases/CreateAccountUseCase";
import { AccountController } from "../controllers/AccountController";
import { CreateAccountBody } from "../validation/accountSchemas";
import { getServiceCode } from "../../config";

const accountRepo = new DrizzleAccountRepository(db);
const controller = new AccountController(new CreateAccountUseCase(accountRepo), accountRepo);

export const accountRoutes = new Elysia({ prefix: `/api/${getServiceCode()}/accounts` })
  .post("/", ({ body, headers }) => controller.create(body, headers), { body: CreateAccountBody });
```

Tenant context and the verified user come from guards (`backend-auth`), never from defaults such as `x-user-id ?? "system"`.

## 5. Adding a new module: checklist

- [ ] Schema table(s) in `database/schema/tables/`, exported from `schema/index.ts`, with tenant columns when the data belongs to a tenant (`backend-postgres`)
- [ ] Migration generated with `bun run db:generate` and reviewed; not applied to a shared database without the owner's yes
- [ ] Entity with `create()` / `reconstitute()`, and its repository interface
- [ ] Drizzle repository with `toDomain` / `toRow`, every query filtered by tenant
- [ ] DTO interfaces and `toXxxDto` mappers in `application/dto`; `t` schemas in `presentation/validation/` or the route file (`backend-request-response`)
- [ ] One use case per operation; typed errors only (`backend-error-validation`)
- [ ] Controller and route file; guard and permission per route (`backend-auth`); registered in `index.ts` by dynamic import
- [ ] Events published after the write, consumers idempotent (`backend-events`)
- [ ] Use case tests with hand-made fakes; route test for each guard and each error status the contract lists
- [ ] `bunx tsc --noEmit` and `bun test` pass (or the repo's own scripts, such as `bun run test:unit`)

## 6. Tests

- `bun:test` (`describe`, `it`, `expect`, `mock`), files beside the source.
- Use cases get fakes built from the interface, every method a `mock`, overridable per test:

```ts
import { describe, expect, it, mock } from "bun:test";
import type { AccountRepository } from "../../domain/repositories/AccountRepository";
import type { Account } from "../../domain/entities/Account";
import { CreateAccountUseCase } from "./CreateAccountUseCase";
import { ConflictError } from "../../core/errors/AppError";

function makeRepo(overrides: Partial<AccountRepository> = {}): AccountRepository {
  return {
    findById: mock(async () => null),
    findByCode: mock(async () => null),
    findAll: mock(async () => ({ items: [], total: 0 })),
    save: mock(async (a: Account) => a),
    update: mock(async (a: Account) => a),
    ...overrides,
  };
}

describe("CreateAccountUseCase", () => {
  it("refuses a duplicate code", async () => {
    const repo = makeRepo({ findByCode: mock(async () => ({ id: "x" }) as never) });
    await expect(
      new CreateAccountUseCase(repo).execute({ code: "1100", name: "Cash", hofId: "h", comId: "c", branchId: "b" }),
    ).rejects.toBeInstanceOf(ConflictError);
  });
});
```

- Route tests build a small `new Elysia().use(errorHandler).use(routes)` with fake guards (`new Elysia().derive({ as: "global" }, () => ({ user: {...} }))`) and call `app.handle(new Request(...))`.
- A test that needs PostgreSQL uses the repo's disposable test database scripts (`acc-arnfar-center`: `test:db:create`, `test:db`, `test:db:destroy`) and refuses any database whose name does not end in `_test`. Never a shared dev database.

## 7. Shared helpers: reuse before you write

Search before writing anything not specific to the feature (`rg -n -i` with two or three synonyms):
- the repo: `src/core`, `src/lib`, `presentation/http/` (for example `pagedList.ts`), `infrastructure/clients/`;
- `@arnfar-platform/shared` (`node_modules/@arnfar-platform/shared/src`): middleware (`requireApiKey`, `requirePermission`, `requireSession`), events, Vault loader, Drive and Notification clients, `ModuleClient`, logger;
- `@arnfar-platform/ciam-client`: `ciamGuard`, `requireRole`, `requireServiceAccess`.

Never copy a library function into the repo, and never edit `node_modules`. A library change is another repo's change (a contract change in the platform's terms).

## 8. Layer-boundary smells (review checklist)

| Smell | Why it matters |
|---|---|
| Drizzle, `sql\`\`` or `db` outside `infrastructure/` and `database/` (new code) | rules and queries tangle; tenant filters get missed (section 1) |
| Business rule in a route, controller, repository or client | cannot be tested without HTTP; duplicated across routes (section 1) |
| Elysia types (`Context`, `set`, `t`) in a use case, entity or DTO file; a framework import in `core/errors/` | the core depends on the framework (section 1) |
| A use case that imports a `Drizzle...Repository` class; Drizzle types in a `domain/repositories/` interface | dependencies point inward only (section 1) |
| An entity with a public constructor, a mutator that changes it in place, I/O, or `Date.now()` inside a rule | invariants live in `create()`; pass the clock in (section 1) |
| A logger in a repository | double logging; the boundary logs (`structured-logging`) |
| Input in SQL text (`sql.raw`, `unsafe`, untagged template) | SQL injection (`database-security`) |
| An error object or a Drizzle message logged | bound values, secrets and personal data in logs (`database-security` section 5) |
| A raw error, Postgres message or stack in a response | leaks schema and data (`backend-error-validation`) |
| A query on tenant data without its `hof_id` / `com_id` / `branch_id` filter | cross-tenant read or write (section 1) |
| Tenant or user id taken from a header without the tenant guard, or defaulted (`?? "system"`) | forged tenant, unattributed writes (section 4) |
| A static import of `database` or of a route module in `index.ts`, or in any module loaded before Vault | wrong or missing credentials at startup (section 3) |
| `throw new Error(...)` for an expected outcome | becomes a 500; use a typed error (`backend-error-validation`) |
| An event published before the transaction commits | consumers act on data that may roll back (`backend-events`) |
| Money summed with `parseFloat` or JS numbers | rounding drift in a ledger (`backend-postgres`) |
| A file in the wrong layer folder (a module call outside `infrastructure/clients/`) or off the naming of section 2; a test not beside its source | sections 1, 2 |
| A new use case or route without its test: fakes built from the interface, `app.handle` per guard and per error status of the contract | sections 5, 6 |
| A test that opens a database whose name does not end in `_test` | never a shared dev database (section 6) |
| A library function copied into the repo, an edit under `node_modules`, or a new helper where `src/core`, `src/lib`, `presentation/http/` or `@arnfar-platform/shared` has one | section 7 |
| A new route module not registered in `index.ts` by dynamic import; a migration applied to a shared database | section 5 |
