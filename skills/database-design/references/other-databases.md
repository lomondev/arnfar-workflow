# Other databases and second connections

The Arnfar backends and this plugin's database agent are built and checked for PostgreSQL with Drizzle. For anything else these are the rules to start from; say in the plan that the store is outside the checked stack, and follow the driver's current documentation.

## Choose the store

| Data | Store |
|---|---|
| records with relations, money, transactions | PostgreSQL (default) |
| cache, rate limit, short-lived session or lock | Redis, never the only copy |
| files | object storage (Drive service), the database keeps the key |
| full-text or vector search beyond `pg_trgm`, `tsvector`, `pgvector` | a search engine, fed from PostgreSQL |
| events between services | RabbitMQ (`backend-events`) |

A second store is a second thing to back up, secure and keep consistent. Add one only for a need PostgreSQL was measured to miss.

## Rules for every connection

- One client (pool) per database per process, created after Vault has loaded secrets. Never one per request.
- A bounded pool, a connect timeout and a statement timeout; close the pool on shutdown.
- TLS with certificate verification outside localhost; credentials from Vault; a least-privilege user per service.
- Parameters are always bound by the driver, never joined into the query text.
- Errors from the driver are mapped to typed errors; their text and values never reach a client or a log (`database-security`).

## A second PostgreSQL database

A separate postgres.js client, `drizzle()` instance, schema folder, `drizzle.config` and migration history. There is no join, foreign key or transaction across the two: writing both needs an outbox row written in the first database's transaction and an idempotent consumer for the second (`backend-events`). Another service's database is not yours to connect to: call its API.

## MySQL / MariaDB

- The primary key is the table's physical order (InnoDB): random uuid keys cost far more than in PostgreSQL. Use `bigint auto_increment` or time-ordered ids stored as `binary(16)`.
- Foreign keys get an index automatically. There are no partial indexes and no row level security: tenant isolation rests on the queries.
- Use `utf8mb4` (Lao text), strict SQL mode, `?` placeholders; keep `multipleStatements` off.

## MongoDB

- Operator injection is its SQL injection: `{ "password": { "$ne": null } }` in a JSON body matches anything. A strict schema (`t.String()`) on every input stops it; never pass `body` or `query` objects into a filter; no `$where` or server-side JavaScript.
- Every filter includes the tenant; every query shape has a compound index that starts with it; validation rules on the collection; transactions need a replica set.

## Redis

- Keys start with the tenant (`hof:{id}:...`), values have a TTL, keys built from user input are validated.
- ACL user with only the commands needed, TLS, never exposed to a public network.
- No `KEYS` in production (use `SCAN`). A lock is a lease: the write it protects still needs a database constraint.

## SQLite

- Foreign keys are off until `PRAGMA foreign_keys = ON` on each connection; enable WAL for concurrent readers; one writer at a time.
- The file is the database: file permissions and backups are its whole access control.
