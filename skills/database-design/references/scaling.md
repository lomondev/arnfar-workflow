# Growth

## Contents

- [Estimate first](#estimate-first)
- [The ladder](#the-ladder)
- [Connections and timeouts](#connections-and-timeouts)
- [Partitioning](#partitioning)
- [Read replicas and caches](#read-replicas-and-caches)
- [Changing a big live table](#changing-a-big-live-table)

## Estimate first

`rows in 3 years = rows per tenant per day × tenants × 1,095`. Add the average row size and about the same again for indexes. Measure on the real database with `pg_total_relation_size('claim')` and `pg_stat_statements` before changing anything.

## The ladder

Take the first step that meets the target. The numbers are starting points for judgement, not limits of PostgreSQL.

| Step | Take it when | Price |
|---|---|---|
| 1. Fix queries and indexes, keyset pagination, no N+1 | always | none |
| 2. Rollup table (daily totals), updated in the write's transaction or by a job | a report sums millions of rows on each view | a second copy to keep right; a rebuild script |
| 3. Partition by time | tens of millions of rows, queries filter by date, old data is detached or dropped | keys change (below), hand-written migrations |
| 4. Read replica | reads saturate the primary after steps 1 to 3 | replication lag |
| 5. Archive old rows | most rows are never read | a second read path |
| 6. Shard by tenant | one primary cannot take the writes | no cross-shard transactions or unique keys; last resort |

Tenant-leading keys (`hof_id` first) keep step 6 possible without re-keying.

## Connections and timeouts

Connections are a shared, small resource: `pool max × app instances + jobs + migrations < max_connections − reserved`. A bigger pool does not make queries faster. Many instances need PgBouncer in transaction mode; then postgres.js needs `prepare: false` (unless PgBouncer is set up for prepared statements), and session settings (`SET`, advisory session locks, `LISTEN`) do not survive: use `set_config(..., true)` inside a transaction.

Set timeouts on the application role, so no code path can forget them (`database-security` `references/roles-and-rls.md`): `statement_timeout`, `lock_timeout`, `idle_in_transaction_session_timeout`. Give a long report its own transaction with `SET LOCAL statement_timeout`.

## Partitioning

Decide before the table is large: converting later means copying it. Limits:

- The primary key and every unique constraint must include the partition column. "`claim_no` unique per branch" across years can then not be enforced by one constraint: keep a small unpartitioned numbering table for it.
- A query without the partition column in `WHERE` visits every partition.
- Row level security on the parent does **not** apply to a query on a partition by name: enable it on each partition or revoke direct access.
- Drizzle cannot declare it: write the migration by hand and keep the parent in the schema file for types and queries.

```sql
CREATE TABLE ledger_entry (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  hof_id uuid NOT NULL,
  posted_on date NOT NULL,
  amount_lak bigint NOT NULL,
  CONSTRAINT ledger_entry_pkey PRIMARY KEY (hof_id, posted_on, id)
) PARTITION BY RANGE (posted_on);
CREATE TABLE ledger_entry_2027 PARTITION OF ledger_entry FOR VALUES FROM ('2027-01-01') TO ('2028-01-01');
CREATE TABLE ledger_entry_default PARTITION OF ledger_entry DEFAULT;
```

Create next period's partition before it starts (a scheduled job with an alert). Rows that land in `default` block the creation of the partition that should hold them. `CREATE INDEX CONCURRENTLY` does not work on the parent: create the index `ON ONLY` the parent, build each partition's index concurrently, then `ALTER INDEX ... ATTACH PARTITION`.

## Read replicas and caches

- A replica is behind. Read from the primary after a write the user must see, for anything that decides a write (balance, stock, permission, uniqueness), and inside transactions.
- A cache is a copy that can leak and go stale: the key contains the tenant (and the user when the answer depends on permissions), it has a TTL, a write invalidates it, and authorization is never cached longer than the guard's own rule.

## Changing a big live table

Deploys overlap, so old and new code run on the same schema: **expand** (add, nullable or defaulted) → deploy code that writes both → **backfill** → switch reads → **contract** (drop) in a later release.

| Change | Safe way |
|---|---|
| any `ALTER TABLE` | `SET lock_timeout = '5s'` and retry, so a waiting lock does not queue all traffic behind it |
| new column with a constant default | fast; a volatile default (`gen_random_uuid()`) rewrites the table |
| new foreign key or check | `ADD CONSTRAINT ... NOT VALID`, then `VALIDATE CONSTRAINT` in a **separate run**: in one transaction the strong lock is held through the scan |
| `SET NOT NULL` | add `CHECK (col IS NOT NULL) NOT VALID`, validate, `SET NOT NULL`, drop the check |
| new unique constraint | check for duplicates, `CREATE UNIQUE INDEX CONCURRENTLY`, `ADD CONSTRAINT ... UNIQUE USING INDEX` |
| change a type, rename | new column and backfill; do not rewrite or rename in place |

Drizzle's `migrate()` applies all pending migrations in one transaction, so splitting files does not split the locks. Steps that must commit on their own are run by the owner as in `indexing.md`.

Backfill in small batches that commit, so locks stay short and a failure resumes:

```sql
-- Repeat until it reports UPDATE 0; each run is its own transaction.
WITH batch AS (
  SELECT id FROM claim WHERE total_lak IS NULL ORDER BY id LIMIT 5000 FOR UPDATE SKIP LOCKED
)
UPDATE claim c SET total_lak = (SELECT coalesce(sum(l.amount_lak), 0) FROM claim_line l WHERE l.claim_id = c.id)
FROM batch WHERE c.id = batch.id;
```

Back up first, try the restore, and write the rollback limit in the plan (`backend-postgres` §3).
