---
name: database-security
description: >-
  Preventing data leaks and SQL injection in Drizzle and PostgreSQL backends. Use when writing or reviewing a query, a route that returns data, a database role or connection, a migration with personal or financial columns, or on "is this safe", security or privacy. For permissions use backend-auth.
---

# Database and data security

No single measure prevents a leak, and no checklist can promise there will be none. Each layer below assumes the one before it failed. Guards, permissions and tenant resolution are in `backend-auth`; errors in `backend-error-validation`; schema in `database-design`.

| Need | Read |
|---|---|
| database users, grants, row level security, connection TLS | `references/roles-and-rls.md` |
| encrypting a column, searching it, rotating keys, passwords | `references/encryption.md` |

## 1. Never (each one is a blocker in review)

1. Input of any kind inside SQL text: string concatenation, an untagged template, `sql.raw()`, `client.unsafe()`.
2. A query on tenant data without the tenant the guard verified.
3. A row fetched, changed or deleted by `id` alone.
4. A database row returned or spread into a response.
5. A password, token, key or personal value in a log, an error message, a URL or a commit.
6. The application connecting as a superuser, the schema owner or a role that can bypass row security.
7. TLS without certificate verification to a database outside the machine or a private network the owner accepts.
8. Production data copied to a laptop, a test database or a fixture without masking.

## 2. SQL injection

The `sql` template and the query builder send values as parameters: `sql\`... where code = ${code}\`` is safe. What is not:

| Surface | Why | Instead |
|---|---|---|
| `sql.raw(x)` | pasted into the statement | a bound value, or a constant chosen from an allowlist |
| `client.unsafe(x)` | same, in postgres.js | `client\`...\`` |
| `execute(\`... ${x}\`)` without the `sql` tag | plain string building | `execute(sql\`... ${x}\`)` |
| `sql.identifier(x)`, `.as(x)` with input | drizzle-orm from 0.37.0 up to 0.45.1 does not escape quotes (CVE-2026-39356) | upgrade to 0.45.2+, and still map input to a known column |
| `orderBy` from a query string | column and direction cannot be bound | allowlist |
| a stored value used to build SQL later | second-order injection | same rules as fresh input |
| PL/pgSQL `EXECUTE` | concatenation inside the database | `format('%I', name)` for identifiers, `USING` for values; `SECURITY DEFINER` functions set `search_path` and revoke `EXECUTE` from `PUBLIC` |

Sorting and filtering from input:

```ts
import { asc, desc, sql, type SQL } from "drizzle-orm";
import { t } from "elysia";
import { claim } from "../../database/schema/tables/claim";

const SORT = { claimNo: claim.claimNo, claimDate: claim.claimDate, createdAt: claim.createdAt } as const;

export const ClaimListQuery = t.Object({
  sort: t.Optional(t.Union([t.Literal("claimNo"), t.Literal("claimDate"), t.Literal("createdAt")])),
  dir: t.Optional(t.Union([t.Literal("asc"), t.Literal("desc")])),
  q: t.Optional(t.String({ maxLength: 100 })),
});

export function claimOrder(sort: keyof typeof SORT = "createdAt", dir: "asc" | "desc" = "desc"): SQL[] {
  const column = SORT[sort];
  return dir === "asc" ? [asc(column), asc(claim.id)] : [desc(column), desc(claim.id)];
}

/** `%`, `_` and `\` in the search text are literal characters, not wildcards. */
export function claimNoContains(q: string): SQL {
  return sql`${claim.claimNo} ilike ${`%${q.replace(/[\\%_]/g, "\\$&")}%`} escape '\\'`;
}
```

A lookup object indexed by unvalidated input is not an allowlist: `SORT["constructor"]` exists. Use a `t.Union` of literals, or `Object.hasOwn(SORT, key)`. In a repo that has an `ilike` helper, use it.

## 3. Access control: where most leaks happen

- The tenant comes from the guard (`backend-auth` §2), never from the body, a query parameter or an unchecked header. Repository methods take `Tenant` as their first argument.
- Filter every path, not only get-by-id: lists, counts, sums, search, autocomplete, exports, reports, nested relations, background jobs, event consumers, file downloads.
- A join keeps the tenant: composite foreign keys (`database-design` §6), or the tenant in the join condition.
- Another tenant's row is `404`. A unique error must not reveal it either: unique keys lead with the tenant.
- Cache keys, object storage paths and search indexes carry the tenant.
- Permission is checked for the action on this row (owner, status, branch), not only for the route.

## 4. What leaves the service

- Select the columns you need; never a bare `select()` on a table with sensitive columns.
- Map every row through `toXxxDto`. A new column must not appear in a response because it was added to a table.
- A `response` schema on the route is a second net: Elysia 1.4 strips fields the schema does not name (default `normalize`).
- Mask on the way out (`****5678`); the full value needs its own permission and an audit entry.
- Lists and exports have a maximum size, a rate limit, and an audit entry for exports. Public endpoints that look things up (login, reset, invite, search) are rate limited and answer the same whether the record exists.
- Write bodies use `additionalProperties: false` with no tenant, owner, role, status or price-computed field: Elysia drops unknown fields, so a client cannot set them. Never spread `body` into `insert` or `update`.

## 5. Logs and errors

`DrizzleQueryError.message` (and so its `stack`) contains **every bound value**: `Failed query: ... params: <values>`. Printing the error object writes passwords, tokens and personal data to the log.

- Log errors only through `errField` (`structured-logging` `references/elysia.md`), which cuts the parameters. Never `console.error(error)` or `log.error({ error })`.
- In an existing repo, check the error handler's unhandled branch and `errField` for this, and report it when the task does not cover it.
- Never `drizzle(client, { logger: true })`: it prints every parameter. The server's `log_statement = all` does the same unless `log_parameter_max_length = 0`.
- Postgres `detail` holds row values: it never reaches a response or a log line.

## 6. The database itself

- One role per purpose: owner (no login), migrator, application, read-only. The application cannot create, alter or drop (`references/roles-and-rls.md`).
- Row level security as a second wall for tenant data, decided in the plan: adopting it in a live repo is its own change.
- The port is not public. Credentials come from Vault, differ per environment and service, and are rotated after staff or host changes.
- TLS with `verify-full`: postgres.js `ssl: "require"` (and `sslmode=require` in the URL) encrypts but does **not** check the certificate.
- Backups are encrypted, access to them is as tight as to the database, and a restore is tested.

## 7. Data at rest

Classify each column when you design it, and write it in the plan:

| Class | Examples | Protection |
|---|---|---|
| public | product name | none beyond tenant scoping |
| internal | prices, stock | tenant scoping, permission |
| confidential | phone, address, salary, date of birth | the above, explicit permission, masked in lists, not in logs |
| restricted | national id, passport, bank account, API secret | the above, encrypted column, audited reads |

Collect and keep only what a feature needs. Card numbers and CVVs are never stored: use the provider's tokens. Passwords belong to CIAM. For personal or banking data, ask the owner which rules apply (Lao law on electronic data protection, Bank of the Lao PDR and partner bank terms); this skill is not legal advice.

## 8. Audit trail

Sensitive reads, exports, permission changes and money movements write an audit row (who, tenant, what, which record, when, request id) in the same transaction as the write. The application role may insert and select it, not update or delete it. The row holds ids and field names, not the secret values.

## 9. Proof

- Run the scan on the files you changed: `bash <plugin-root>/tools/db-security-scan.sh <backend folder> <file>...`; without files it audits the whole folder. One file per argument. With files its last line ends with `<r> of <n> named files read`, and each file it did not read has a `SKIP` line (a test file, a file below `tests/` or `build/`, another kind of file, a wrong path). Exit 3 means files were named and none was read: nothing was checked, so it is not a pass. Exit 0 means no `BLOCK` pattern matched (`WARN` lines may still be printed), which is not the same as secure. Accept a finding only with `// db-scan: allow <reason>` on that line.
- Tests through `app.handle`: another tenant's id → 404 for read, update and delete; a list never contains another tenant's row; `' OR 1=1 --` and `%` in every search and sort parameter change nothing (422 or an empty match); extra body fields (`hofId`, `status`) have no effect; the response has no unlisted field; a forced database error leaks no SQL or value in the response or the log line.
- `bun audit` for known vulnerable packages.
- A suspected leak or exposed secret: tell the owner at once, rotate the secret, keep the logs. Do not quietly fix and move on.

## Checklist

A line that cites section 1 is a blocker.

- [ ] No input in SQL text: no `sql.raw`, `client.unsafe`, untagged template or string concatenation, also in a PL/pgSQL `EXECUTE`; a stored value counts as input (sections 1, 2)
- [ ] Sort columns, directions and identifiers come from a checked allowlist (`t.Union` of literals or `Object.hasOwn`), not a bare lookup object; `sql.identifier` and `.as` take no input; search wildcards escaped (section 2)
- [ ] Every query scoped by the tenant the guard verified, never one from the body, a query parameter or an unchecked header: joins, lists, counts, sums, search, exports, reports, jobs, consumers and file downloads too; cache keys, storage paths and search indexes carry the tenant (sections 1, 3)
- [ ] No row fetched, changed or deleted by `id` alone; another tenant's row is 404; permission is checked for the action on this row (sections 1, 3)
- [ ] Explicit columns, no bare `select()` on a table with sensitive columns; every row goes through a DTO, never returned or spread into a response; sensitive values masked (sections 1, 4)
- [ ] Write bodies cannot set tenant, owner, role, status or computed fields; `body` is never spread into `insert` or `update` (section 4)
- [ ] Lists and exports have a maximum size and exports an audit entry; a public lookup endpoint is rate limited and answers the same whether the record exists (section 4)
- [ ] No password, token, key, bound value or personal data in a log, an error message, a URL or a commit: errors logged only through `errField`, no `logger: true`, no Postgres `detail` in a response or a log (sections 1, 5)
- [ ] The application role is no superuser, schema owner or role that bypasses row security; TLS verifies the certificate (`ssl: "require"` does not); secrets from Vault (sections 1, 6)
- [ ] New sensitive columns classified and protected (masked, or encrypted with audited reads); no card number, CVV or password stored (section 7)
- [ ] Sensitive reads, exports, permission changes and money movements write an audit row in the same transaction, with ids and no secret values (section 8)
- [ ] No production data in a fixture, seed or test database without masking (section 1)
- [ ] Scan run; cross-tenant and injection tests written (section 9)
