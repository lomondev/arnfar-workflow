---
name: database-design
description: >-
  PostgreSQL schema design (Drizzle) that stays fast and correct as data grows. Use before adding or reshaping a table, relation, key or index, changing a live table, picking a data store, or on "design the database", "what keys should this have", "this will get big". For syntax use backend-postgres.
---

# Database design

Syntax, money, time, tenant columns, migrations and locks are in `backend-postgres`; data protection in `database-security`. The repo's schema folder and `backend/CLAUDE.md` win: match the sibling table before applying a default from here.

| Need | Read |
|---|---|
| choosing, ordering or verifying an index; pagination; a slow query | `references/indexing.md` |
| the data will grow; partitioning, pooling, replicas, changing a big live table | `references/scaling.md` |
| a second database, or MySQL, MongoDB, Redis, SQLite | `references/other-databases.md` |
| checking an existing database for design faults (read-only SQL) | `references/audit.sql` |

## 1. Ask before drawing tables

Write these down first. They decide keys, indexes and partitioning; a table designed without them is a guess.

| Question | Example answer |
|---|---|
| Which queries does the contract imply, with filters and sort order? | claims of a branch, newest first, filtered by status |
| Rows per tenant per year, and tenants in 3 years? | 20,000 × 300 = 6 million a year |
| Read-heavy or write-heavy, and any burst? | month-end posting |
| How long are rows kept, and may they be deleted? | 10 years, void only |
| Which columns are personal, financial or secret? | bank account, national id |

Unknown numbers are an open question for the user, not an invented figure. Without them, design the plain normalised schema and say which decisions are pending.

## 2. Modelling

- Third normal form by default: one fact in one place.
- Denormalise only for a named query that was measured slow, and state what keeps the copy correct (same transaction, trigger, or rebuild job).
- A value frozen at the time of an event (price, tax rate, exchange rate, customer name on an issued invoice) is not duplication. Copy it onto the event row.
- `jsonb` for data the database never filters, joins, sums or constrains. Money, tenant ids, statuses and references are columns.

## 3. Primary keys

| Key | Use it when | Cost |
|---|---|---|
| `uuid` v4, `defaultRandom()` | the default in Arnfar repos | random inserts spread over the whole index; matters on large, insert-heavy tables |
| `uuid` v7 | insert-heavy and large tables; keeps index locality | reveals creation time; `uuidv7()` needs PostgreSQL 18, else `.$defaultFn(() => Bun.randomUUIDv7())` (app side only: raw SQL inserts get no default) |
| `bigint generated always as identity` | internal, never leaves the service | guessable, and counts your rows if exposed |
| composite | junction tables, owned line tables, partitioned tables | wider foreign keys and indexes |
| natural key (code, email, phone) | almost never | they change; keep them `unique` instead |

Every table has a primary key. Never use `ctid` (the physical tuple id): it changes on update and vacuum. An unguessable id is not access control: every lookup still filters by tenant (`database-security`).

## 4. Unique and composite keys

- Each business rule "no two X with the same Y" is a unique constraint or index in the database. A check in code alone loses to two concurrent requests.
- Lead with the tenant: `(hof_id, com_id, branch_id, claim_no)`. A global unique key on tenant data also tells one tenant what another holds, through the error.
- Case or spelling insensitive: a unique index on `lower(email)`; decide which spellings are the same before writing it.
- Soft delete or void: a partial unique index (`where is_active`), so a voided row does not block reuse. Ask whether reuse is allowed.
- A nullable column in a unique key allows many `NULL`s. Use `unique().nullsNotDistinct()` (PostgreSQL 15+) when only one is allowed.
- A junction table's key is the pair `(a_id, b_id)`, plus an index on `(b_id, a_id)` for the other direction.

## 5. Relations and foreign keys

| Relation | Build |
|---|---|
| one to many | foreign key on the many side, indexed |
| one to one | foreign key plus a unique constraint on it |
| many to many | junction table with the composite key, its own columns for facts about the link |
| self reference (tree) | nullable `parent_id`; the use case refuses cycles; read with a recursive CTE and a depth limit |
| "belongs to one of several" | one nullable foreign key per target and `check (num_nonnulls(a_id, b_id) = 1)`; never a `type` + `id` pair, which no constraint can guard |

`onDelete`: `restrict` by default and always for tenant, ledger and referenced master data; `cascade` only for rows that cannot exist alone (draft lines of a header); `set null` only for an optional link. PostgreSQL does **not** index foreign key columns: add the index, or deletes and joins on the parent scan the child. One accepted exception: the `com_id` and `branch_id` tenant keys, whose indexes lead with `hof_id`; add their own index only if companies or branches are deleted or queried across head offices.

No foreign key can cross databases or services. Store the id, validate it through the owning service, and handle its deletion event (`backend-events`).

## 6. Keep relations inside one tenant

A plain `claim_line.claim_id → claim.id` lets a line of tenant B point at a claim of tenant A: one missed check in code and data crosses tenants. Put the tenant columns in the foreign key so the database refuses it.

```ts
import { sql } from "drizzle-orm";
import { bigint, check, date, foreignKey, index, pgTable, text, timestamp, unique, uuid, varchar } from "drizzle-orm/pg-core";
import { orgBranch, orgCompany, orgHeadOffice } from "./organization";

export const claim = pgTable(
  "claim",
  {
    id: uuid("id").primaryKey().defaultRandom(),
    hofId: uuid("hof_id").notNull().references(() => orgHeadOffice.id, { onDelete: "restrict" }),
    comId: uuid("com_id").notNull().references(() => orgCompany.id, { onDelete: "restrict" }),
    branchId: uuid("branch_id").notNull().references(() => orgBranch.id, { onDelete: "restrict" }),
    claimNo: varchar("claim_no", { length: 30 }).notNull(),
    claimDate: date("claim_date").notNull(),
    status: text("status", { enum: ["draft", "submitted", "approved", "rejected"] }).notNull().default("draft"),
    createdAt: timestamp("created_at", { withTimezone: true }).notNull().defaultNow(),
  },
  (t) => [
    // unique(), not uniqueIndex(): the migration must create it with the table, before the foreign key that needs it.
    unique("claim_tenant_id_unique").on(t.hofId, t.comId, t.branchId, t.id),
    unique("claim_branch_no_unique").on(t.hofId, t.comId, t.branchId, t.claimNo),
    index("claim_branch_date_idx").on(t.hofId, t.comId, t.branchId, t.claimDate, t.id),
    index("claim_branch_status_date_idx").on(t.hofId, t.comId, t.branchId, t.status, t.claimDate, t.id),
  ],
);

export const claimLine = pgTable(
  "claim_line",
  {
    id: uuid("id").primaryKey().defaultRandom(),
    hofId: uuid("hof_id").notNull(),
    comId: uuid("com_id").notNull(),
    branchId: uuid("branch_id").notNull(),
    claimId: uuid("claim_id").notNull(),
    lineNo: bigint("line_no", { mode: "number" }).notNull(),
    amountLak: bigint("amount_lak", { mode: "bigint" }).notNull(),
  },
  (t) => [
    foreignKey({
      name: "claim_line_claim_fk",
      columns: [t.hofId, t.comId, t.branchId, t.claimId],
      foreignColumns: [claim.hofId, claim.comId, claim.branchId, claim.id],
    }).onDelete("cascade"),
    // Also the index for the foreign key: it starts with the same four columns.
    unique("claim_line_claim_no_unique").on(t.hofId, t.comId, t.branchId, t.claimId, t.lineNo),
    check("claim_line_amount_positive", sql`${t.amountLak} > 0`),
  ],
);
```

- **Adding this to existing tables:** drizzle-kit 0.31 writes `ADD CONSTRAINT ... FOREIGN KEY` before the parent's `ADD CONSTRAINT ... UNIQUE`, and the migration fails. Move the `UNIQUE` statement above the foreign key in the generated SQL, and check existing rows for tenant mismatches first.
- With a nullable column in a composite foreign key the check is skipped for that row (`MATCH SIMPLE`): keep the columns `NOT NULL`.

## 7. Constraints are the last guard

`NOT NULL` unless absence means something. `check` for positive amounts, date order (`end_date >= start_date`), allowed combinations of status and columns, and percent ranges. Overlapping periods (bookings, price validity) need an exclusion constraint (`btree_gist`, hand-written migration), because no unique key can express it. Name every constraint so the error handler can map it (`backend-error-validation`).

## 8. Indexes and growth in one paragraph

One index per real query shape: tenant columns, then equality filters, then the sort or range, then `id` as the tie-breaker. No index "just in case": each one slows every write. Lists use keyset pagination once a tenant can reach tens of thousands of rows. Scale in this order and stop at the first step that meets the target: fix the query and index → rollup tables → partitioning → read replica → archive → shard. Details: `references/indexing.md`, `references/scaling.md`.

## 9. What a design hands over

State for each table: primary key and why; each unique rule; each relation with its `onDelete`; each index with the query it serves; rows expected in 3 years; the next scaling step and the number that triggers it (or `none expected`); sensitive columns and their protection.

## Checklist

- [ ] Access patterns and row estimates written, or listed as open questions, never invented (section 1)
- [ ] No fact stored twice unless a measured query needs it and the plan says what keeps the copy correct; no `jsonb` for money, tenant ids, statuses, references or anything filtered or summed (section 2)
- [ ] Every table has a primary key (not a natural key, never `ctid`; a `bigint` identity key is never exposed); every business uniqueness rule is in the database, led by the tenant (sections 3, 4)
- [ ] A unique key handles case (`lower(...)`), voided rows (a partial index) and `NULL`s (`nullsNotDistinct`) where the rule needs it; a junction table is keyed on the pair and has the reverse index (section 4)
- [ ] Every relation has a foreign key with a chosen `onDelete` (`restrict` for tenant, ledger and master data; `cascade` only for rows that cannot exist alone), and an index that starts with its columns; a one-to-one key is also unique (section 5)
- [ ] No `type` + `id` pair in place of a foreign key: one nullable key per target and a `num_nonnulls` check; a tree has a cycle guard and a depth limit (section 5)
- [ ] Child tables of tenant data use composite tenant foreign keys, or the plan says why not; their columns are `NOT NULL`, and the parent's `(tenant, id)` key is `unique()`, not `uniqueIndex()` (section 6)
- [ ] Rules a column can express are `NOT NULL` or `check` (positive amounts, date order, status combinations); overlapping periods have an exclusion constraint; every constraint is named (section 7)
- [ ] Every index serves a named query, in the order tenant, equality filters, sort, `id`; none is a left prefix of another without a reason (section 8)
- [ ] Growth and sensitive columns are stated (section 9)
