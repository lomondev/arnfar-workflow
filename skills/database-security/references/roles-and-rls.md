# Database roles, row level security, connections

Creating roles and changing grants on a shared database is the owner's action. Write the SQL in the plan; run it only on a local or disposable database.

## Contents

- [Roles](#roles)
- [Connection](#connection)
- [Row level security](#row-level-security)
- [What row level security does not cover](#what-row-level-security-does-not-cover)

## Roles

Run once per database by an administrator, with `app_db` and the role names replaced. Passwords are set separately and stored in Vault, never in the script.

```sql
CREATE ROLE app_owner NOLOGIN;
CREATE ROLE app_migrator LOGIN IN ROLE app_owner;
CREATE ROLE app_rw LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOBYPASSRLS;
CREATE ROLE app_ro LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOBYPASSRLS;
ALTER ROLE app_migrator SET role = 'app_owner';          -- what it creates is owned by app_owner

REVOKE ALL ON DATABASE app_db FROM PUBLIC;
GRANT CONNECT ON DATABASE app_db TO app_migrator, app_rw, app_ro;
GRANT CREATE ON DATABASE app_db TO app_owner;            -- Drizzle's migrator creates its own schema
ALTER SCHEMA public OWNER TO app_owner;
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO app_rw, app_ro;

ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_rw;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA public GRANT USAGE, SELECT ON SEQUENCES TO app_rw;
ALTER DEFAULT PRIVILEGES FOR ROLE app_owner IN SCHEMA public GRANT SELECT ON TABLES TO app_ro;

ALTER ROLE app_rw SET statement_timeout = '15s';
ALTER ROLE app_rw SET lock_timeout = '5s';
ALTER ROLE app_rw SET idle_in_transaction_session_timeout = '30s';
```

- A repo with its own Postgres schema (`accounting`) needs the same grants on that schema.
- Append-only tables: `REVOKE UPDATE, DELETE, TRUNCATE ON audit_log FROM app_rw;` after creating them.
- `app_ro` above reads every column. When it must not see restricted ones, grant it columns or views instead.

## Connection

```ts
import { drizzle } from "drizzle-orm/postgres-js";
import postgres from "postgres";
import * as schema from "./schema";

const url = process.env.DATABASE_URL;
if (!url) throw new Error("DATABASE_URL is not set");

const client = postgres(url, {
  max: 10,
  idle_timeout: 20,
  connect_timeout: 10,
  ssl: "verify-full",
  transform: { undefined: null },
});

export const db = drizzle(client, { schema });
export type Database = typeof db;
```

`verify-full` checks the certificate chain and the host name, so connect by host name. A private CA: `ssl: { ca, rejectUnauthorized: true }` with `ca` from Vault. In a repo with an existing client, change only what the task asks and report the rest.

## Row level security

The database itself refuses rows of another tenant, even when a query forgets its filter. Keep the filters too: they use the indexes and make the code clear.

```sql
ALTER TABLE claim ENABLE ROW LEVEL SECURITY;
ALTER TABLE claim FORCE ROW LEVEL SECURITY;
CREATE POLICY claim_tenant ON claim
  USING (
    hof_id = (SELECT nullif(current_setting('app.hof_id', true), '')::uuid)
    AND com_id = (SELECT nullif(current_setting('app.com_id', true), '')::uuid)
    AND branch_id = (SELECT nullif(current_setting('app.branch_id', true), '')::uuid)
  )
  WITH CHECK (
    hof_id = (SELECT nullif(current_setting('app.hof_id', true), '')::uuid)
    AND com_id = (SELECT nullif(current_setting('app.com_id', true), '')::uuid)
    AND branch_id = (SELECT nullif(current_setting('app.branch_id', true), '')::uuid)
  );
```

- `nullif` matters: after a transaction that set it, a pooled connection reports the setting as `''`, not `NULL`, and `''::uuid` is an error.
- `(SELECT ...)` evaluates it once per statement, and the index on the tenant columns is still used.
- No setting means no rows: it fails closed.

Set the tenant for one transaction only:

```ts
import { sql } from "drizzle-orm";
import type { Database } from "../database";
import type { Tenant } from "../domain/valueObjects/Tenant";

type Tx = Parameters<Parameters<Database["transaction"]>[0]>[0];

/** Every query inside `work` must use `tx`: the pool's other connections have no tenant set. */
export async function withTenant<T>(db: Database, tenant: Tenant, work: (tx: Tx) => Promise<T>): Promise<T> {
  return db.transaction(async (tx) => {
    await tx.execute(
      sql`select set_config('app.hof_id', ${tenant.hofId}, true), set_config('app.com_id', ${tenant.comId}, true), set_config('app.branch_id', ${tenant.branchId}, true)`,
    );
    return work(tx);
  });
}
```

Never a session-level `SET`: the connection goes back to the pool and the next request inherits the tenant.

## What row level security does not cover

| Gap | Handle it |
|---|---|
| superusers and `BYPASSRLS` roles always bypass | the application is neither |
| the table owner bypasses without `FORCE` | use `FORCE`, and connect as `app_rw` |
| with `FORCE`, a migration backfill run by the owner sees no rows and reports success | a policy for `app_owner`, or a backfill role with `BYPASSRLS` used only for it; check the row count |
| a view runs with its owner's rights | `WITH (security_invoker = true)` (PostgreSQL 15+) |
| materialized views have no row security | do not grant them to `app_rw`, or filter in a view over them |
| a query on a partition by name skips the parent's policy | enable it on each partition, or revoke access to the partitions |
| foreign key and unique checks see all rows | tenant-leading unique keys and composite foreign keys |
| jobs that span tenants | loop over tenants with `withTenant`, or a separate role used only there |

Test as `app_rw`, never as the owner or a superuser: no tenant set → 0 rows; tenant A → only A; writing a row for B → refused.
