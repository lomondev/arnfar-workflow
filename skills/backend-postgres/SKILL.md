---
name: backend-postgres
description: >-
  Drizzle ORM + PostgreSQL (postgres.js) for Arnfar backends: schema files under src/database/schema (pgTable or the repo's pgSchema.table), uuid keys, timestamptz, tenant columns hof_id / com_id / branch_id with restrict foreign keys, named indexes that lead with the tenant, money as bigint whole kip or numeric (never doublePrecision in new columns), migrations with drizzle-kit generate (db:push only on a local database; nothing applied to a shared database without the owner), parameterised sql templates, db.transaction with the tx passed to repositories, row locks with .for("update"), N+1 and EXPLAIN ANALYZE. Use it whenever you add or change a table, column, index, migration, query, transaction or lock, or ask why a query is slow, even when the user only says "add a column", "write this query" or shows a schema file.
---

# Drizzle + PostgreSQL

Which keys, relations and indexes a feature needs, and how it grows: `database-design`. Keeping data from leaking: `database-security`.

The repo's schema folder and `backend/CLAUDE.md` win: open a sibling table first and match its naming (`acc-arnfar-center` uses a Postgres schema `accounting` through `accountingSchema.table(...)` and forbids bare `pgTable`; a test enforces it).

## 1. Client

`src/database/index.ts` builds one postgres.js client (`max`, `idle_timeout`, `connect_timeout` as the template sets them, `transform: { undefined: null }`) and exports `db = drizzle(client, { schema })` and `type Database`. Never create a second client in a feature. It is imported dynamically after Vault (`backend-standard` §3).

## 2. Tables

```ts
import { sql } from "drizzle-orm";
import { bigint, boolean, date, index, pgTable, text, timestamp, uniqueIndex, uuid, varchar } from "drizzle-orm/pg-core";
import { orgBranch, orgCompany, orgHeadOffice } from "./organization";

export const expenseClaim = pgTable(
  "expense_claim",
  {
    id: uuid("id").primaryKey().defaultRandom(),
    hofId: uuid("hof_id").notNull().references(() => orgHeadOffice.id, { onDelete: "restrict" }),
    comId: uuid("com_id").notNull().references(() => orgCompany.id, { onDelete: "restrict" }),
    branchId: uuid("branch_id").notNull().references(() => orgBranch.id, { onDelete: "restrict" }),
    claimNo: varchar("claim_no", { length: 30 }).notNull(),
    claimDate: date("claim_date").notNull(),
    amountLak: bigint("amount_lak", { mode: "bigint" }).notNull().default(sql`0`),
    status: text("status", { enum: ["draft", "submitted", "approved", "rejected"] }).notNull().default("draft"),
    isActive: boolean("is_active").notNull().default(true),
    createdBy: uuid("created_by").notNull(),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp("updated_at", { withTimezone: true }).notNull().defaultNow(),
    rowVersion: bigint("row_version", { mode: "number" }).notNull().default(1),
  },
  (t) => [
    uniqueIndex("expense_claim_branch_no_unique").on(t.hofId, t.comId, t.branchId, t.claimNo),
    index("expense_claim_branch_date_idx").on(t.hofId, t.comId, t.branchId, t.claimDate),
    index("expense_claim_status_idx").on(t.hofId, t.comId, t.branchId, t.status),
  ],
);
```

Rules:
- **Keys**: `uuid(...).primaryKey().defaultRandom()` for new tables. Match a sibling where the repo uses another id type.
- **Names**: snake_case tables and columns; the repo's prefix where it has one (`com_acc_...`). Every index and constraint is **named**, so the error handler can map it and migrations stay stable.
- **Tenant data** carries `hof_id`, `com_id`, `branch_id` (only the levels the data belongs to), `NOT NULL`, with `onDelete: "restrict"` foreign keys. Every unique and lookup index **leads with the tenant columns**.
- **Time**: `timestamp(..., { withTimezone: true })` for instants, `date` for business dates (posting date, claim date).
- **Money**:
  - LAK: `bigint(..., { mode: "bigint" })`, whole kip, column suffix `_lak`.
  - Other currencies: `numeric(..., { precision: 20, scale: 4 })` plus a currency code column; read it as a string, or with the repo's decimal helper, and sum it in SQL.
  - Never `doublePrecision` or `real` in a new column. Existing `doublePrecision` money columns are debt: do not copy them, and do not sum their values in JavaScript.
  - Never `parseFloat` money to add or compare it.
- **Statuses**: a `text` column with `enum` (or the repo's `pgEnum` if it uses them), the same literal union as the domain (`backend-request-response`).
- **Optimistic locking**: a `row_version` column bumped on each update when two users may edit the same row.
- **Soft delete**: none by default. When a record must stay for audit, use a status (`voided`, `cancelled`) or `is_active`, and every query of active rows filters on it.

## 3. Migrations

1. Change the schema file, then `bun run db:generate` (writes `drizzle/NNNN_<name>.sql` and the journal).
2. **Read the generated SQL.** A rename generated as drop plus add loses data; a new `NOT NULL` column on a filled table needs a default or a backfill step; a new unique index on existing data needs a duplicate check first; an index on a large live table needs `CREATE INDEX CONCURRENTLY`, which fails inside Drizzle's migrator (one transaction): follow `database-design` `references/indexing.md`.
3. Commit the SQL with the schema change. Drift checks (`db:check-drift` where the repo has it) must pass.
4. **Applying**: `bun run db:migrate` (or the repo's runner) on a local or disposable test database only. `db:push` writes straight to the database: local only, never shared dev, staging or production. **Applying anything to a shared database is the owner's decision**, and a watch-mode backend that runs migrations on reload counts as applying.
5. Destructive or irreversible changes (drop, type narrowing, data rewrite) are lane C in the platform SDLC: write the rollback limit in the plan.

The template's `backend/CLAUDE.md` still says "run `bun run db:push` after schema changes". That is safe only against your own local database.

## 4. Queries

- Use the query builder (`db.select().from(...).where(and(eq(...), ...))`) or `db.query.<table>.findMany` where the repo uses relational queries.
- Raw SQL only through the `sql` template, which binds parameters. **Never `sql.raw()` with any input**, and never build an identifier from input; map a sort field through an allowlist object.
- Every query on tenant data filters by the tenant columns, in the repository, from the tenant the guard verified (`backend-auth`). A repository method signature takes the tenant (`findById(tenant, id)`), so it cannot be forgotten.
- `LIKE` filters escape `%`, `_` and `\` (`ilikeContains` in `acc-arnfar-center` `presentation/http/pagedList.ts`).
- No N+1: load relations with a join or one `inArray` query per relation for the whole page.
- Aggregates (sums, balances, counts) in SQL, not by loading rows into JavaScript.
- A slow query: run `EXPLAIN (ANALYZE, BUFFERS)` on a local copy with realistic data, and add or change an index that leads with the tenant columns and the filter, then the sort. Record the plan before and after in the task report.

## 5. Transactions and locks

A use case that writes more than one row, or reads then writes, runs in one transaction. The repository accepts the transaction:

```ts
import type { Database } from "../../database";

export type Tx = Parameters<Parameters<Database["transaction"]>[0]>[0];
export type Executor = Database | Tx;

export class DrizzleExpenseClaimRepository implements ExpenseClaimRepository {
  constructor(private readonly db: Executor) {}

  /** Runs `work` in one transaction (a savepoint when already inside one). */
  async withTransaction<T>(work: (repo: ExpenseClaimRepository) => Promise<T>): Promise<T> {
    return this.db.transaction(async (tx) => work(new DrizzleExpenseClaimRepository(tx)));
  }

  async findForUpdate(tenant: Tenant, id: string): Promise<ExpenseClaim | null> {
    const rows = await this.db
      .select()
      .from(expenseClaim)
      .where(and(eq(expenseClaim.id, id), eq(expenseClaim.hofId, tenant.hofId), eq(expenseClaim.comId, tenant.comId), eq(expenseClaim.branchId, tenant.branchId)))
      .for("update");
    return rows[0] ? this.toDomain(rows[0]) : null;
  }
}
```

Rules:
- Lock before you check: `SELECT ... FOR UPDATE` on the row whose state decides the write, inside the transaction, then validate, then write.
- Lock rows in one fixed order across use cases (header before lines, lower id first) to avoid deadlocks.
- An update guarded in the statement itself (`UPDATE ... WHERE id = $1 AND status = 'draft' AND row_version = $2`) is a lock too: check the affected row count and throw `ConflictError` when it is 0.
- No network call (another module, Vault, RabbitMQ) inside a transaction. Publish events after commit (`backend-events`).
- Serialization failures and deadlocks (`40001`, `40P01`) surface as 409 `RETRY` (`backend-error-validation`); retry at most once in the use case only when the operation is idempotent.

## 6. Mapping rows

The repository owns `toDomain(row)` and `toRow(entity)`. `bigint` mode `"bigint"` values stay `bigint` in the domain (or a money value object) and become a digit string or a number in the DTO as the contract says. `jsonb` is cast to a typed shape in `toDomain`, never passed through as `unknown`.

## 7. Checklist

- [ ] Named table, indexes and constraints; tenant columns and restrict FKs on tenant data
- [ ] Indexes lead with the tenant, then the filter, then the sort
- [ ] Money as `bigint` whole kip or `numeric`; no new `doublePrecision`; no `parseFloat` sums
- [ ] Migration generated, read, committed; not applied to a shared database
- [ ] Every query filtered by tenant; no `sql.raw` with input; `LIKE` escaped
- [ ] Multi-row writes in one transaction; lock before check; no network call inside
- [ ] No N+1; aggregates in SQL
