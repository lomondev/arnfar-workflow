# Indexing

## Contents

- [Choose from the query](#choose-from-the-query)
- [Index kinds](#index-kinds)
- [Keyset pagination](#keyset-pagination)
- [Verify with EXPLAIN](#verify-with-explain)
- [Cost and clean-up](#cost-and-clean-up)
- [Adding an index to a live table](#adding-an-index-to-a-live-table)

## Choose from the query

Order the columns as: **equality filters → sort or range → `id`**. For a list of one branch's approved claims, newest first:

```sql
SELECT id, claim_no, claim_date FROM claim
WHERE hof_id = $1 AND com_id = $2 AND branch_id = $3 AND status = 'approved'
ORDER BY claim_date DESC, id DESC
LIMIT 50;
-- index: (hof_id, com_id, branch_id, status, claim_date, id), read backwards
```

- A B-tree serves any left prefix of its columns. `(a, b, c)` already covers `(a)` and `(a, b)`: do not add them again.
- A range column (`claim_date >= $4`) ends the part that narrows the scan; columns after it only filter.
- An optional filter does not need its own index. Index the common combinations and let the rest filter.
- A column with few values (`status`, `is_active`) is useful after the tenant, useless alone.

## Index kinds

| Need | Index | Drizzle |
|---|---|---|
| equality, range, sort | B-tree (default) | `index("n").on(t.a, t.b)` |
| only some rows are queried (open items, active rows) | partial | `index("n").on(t.a).where(sql`${t.status} = 'draft'`)` |
| case-insensitive lookup | expression | `uniqueIndex("n").on(t.hofId, sql`lower(${t.email})`)` |
| "contains" search (`ilike '%x%'`) | GIN + `pg_trgm` | `index("n").using("gin", sql`${t.name} gin_trgm_ops`)` |
| `jsonb` containment (`@>`) | GIN | `index("n").using("gin", t.attrs)` |
| answer from the index alone | `INCLUDE (cols)` | not in the Drizzle builder: hand-written migration |
| huge append-only table filtered by time | BRIN | `index("n").using("brin", t.createdAt)` |

`pg_trgm` and `btree_gist` need `CREATE EXTENSION` in a migration run by a role that may create it. A partial index is used only when the query's `WHERE` implies its condition.

## Keyset pagination

`OFFSET 100000` reads and throws away 100,000 rows. Past a few thousand rows per tenant, page by the last row seen, comparing the tuple in the same order as the index:

```ts
import { and, desc, eq, sql } from "drizzle-orm";
import type { Tenant } from "../../domain/valueObjects/Tenant";
import type { Database } from "../../database";
import { claim } from "../../database/schema/tables/claim";

export type ClaimCursor = { claimDate: string; id: string };

export async function listClaims(db: Database, tenant: Tenant, limit: number, after?: ClaimCursor) {
  const rows = await db
    .select({ id: claim.id, claimNo: claim.claimNo, claimDate: claim.claimDate, status: claim.status })
    .from(claim)
    .where(
      and(
        eq(claim.hofId, tenant.hofId),
        eq(claim.comId, tenant.comId),
        eq(claim.branchId, tenant.branchId),
        after ? sql`(${claim.claimDate}, ${claim.id}) < (${after.claimDate}, ${after.id})` : undefined,
      ),
    )
    .orderBy(desc(claim.claimDate), desc(claim.id))
    .limit(limit + 1);

  const items = rows.slice(0, limit);
  const last = items.at(-1);
  return { items, next: rows.length > limit && last ? { claimDate: last.claimDate, id: last.id } : null };
}
```

The cursor is client input: validate both fields with a `t` schema. The tenant filter comes from the guard, never from the cursor. Keyset gives no page numbers and no total; keep `page`/`limit` where the screen needs them and the data stays small, and say which in the contract.

## Verify with EXPLAIN

`EXPLAIN (ANALYZE, BUFFERS)` on a local copy with realistic volume and more than one tenant (`ANALYZE` runs the statement: wrap a write in `BEGIN; ... ROLLBACK;`). With a few rows the planner rightly scans the table, so a plan on seed data proves nothing about scale.

| Sign | Meaning |
|---|---|
| `Seq Scan` on a large table for a selective filter | missing index, or a type cast or function hides the column |
| large `Rows Removed by Filter` | the index does not cover the filter |
| `Sort` above the scan for a list | index order does not match `ORDER BY` |
| estimated rows far from actual | run `ANALYZE`; correlated columns may need `CREATE STATISTICS` |
| `Nested Loop` with a huge `loops` | missing index on the join column |

The same query issued once per row by the application (N+1) never shows in one plan: count the queries per request.

## Cost and clean-up

Every index is written on each insert, on each delete's vacuum, and on updates of its columns (and it stops the cheap HOT update). Drop duplicates and prefixes. `references/audit.sql` lists foreign keys without an index, duplicate, unused and invalid indexes. "Unused" counts only since the statistics were last reset and per server: check replicas and month-end jobs before dropping, and never drop an index that enforces uniqueness.

## Adding an index to a live table

A plain `CREATE INDEX` blocks writes while it builds. `CREATE INDEX CONCURRENTLY` does not, but cannot run inside a transaction, and Drizzle's `migrate()` runs all pending migrations in one transaction: the migration fails. So (also for `.concurrently()` in the schema builder):

1. Declare the index in the schema and generate the migration.
2. Change the generated statement to `CREATE INDEX IF NOT EXISTS` (not `CONCURRENTLY`).
3. Before the deploy, the owner runs once per shared database, outside any transaction:

```sql
SET lock_timeout = '5s';
CREATE INDEX CONCURRENTLY IF NOT EXISTS claim_branch_date_idx ON claim (hof_id, com_id, branch_id, claim_date, id);
SELECT indisvalid FROM pg_index WHERE indexrelid = 'claim_branch_date_idx'::regclass;
```

4. `false` means the build failed and left an invalid index: `DROP INDEX CONCURRENTLY`, fix the cause, run again. `IF NOT EXISTS` would otherwise skip over it.

The migration then does nothing on that database and builds the index normally on a fresh one.
