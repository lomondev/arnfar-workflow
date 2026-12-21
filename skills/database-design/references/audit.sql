-- Read-only design and security audit of a PostgreSQL database. Changes nothing.
-- Run against a local or test copy:  psql "$DATABASE_URL" -X -f audit.sql
-- Against a shared or production database only with the owner's yes.
-- An empty result is a pass. A row is a question to answer, not automatically a fault.

\echo '== 1. tables without a primary key'
SELECT n.nspname AS schema, c.relname AS table
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE c.relkind IN ('r', 'p') AND NOT c.relispartition
  AND n.nspname NOT IN ('pg_catalog', 'information_schema', 'drizzle')
  AND NOT EXISTS (SELECT 1 FROM pg_index i WHERE i.indrelid = c.oid AND i.indisprimary)
ORDER BY 1, 2;

\echo '== 2. foreign keys with no index starting with their columns'
-- com_id / branch_id tenant keys are expected here when every index leads with hof_id (database-design section 5).
SELECT k.conrelid::regclass AS table, k.conname AS foreign_key
FROM pg_constraint k
WHERE k.contype = 'f' AND k.conparentid = 0
  AND NOT EXISTS (
    SELECT 1 FROM pg_index i
    WHERE i.indrelid = k.conrelid AND i.indisvalid AND i.indpred IS NULL
      AND (i.indkey::int2[])[0:cardinality(k.conkey) - 1] @> k.conkey
  )
ORDER BY 1, 2;

\echo '== 3. invalid indexes (a failed CONCURRENTLY build)'
SELECT indrelid::regclass AS table, indexrelid::regclass AS index FROM pg_index WHERE NOT indisvalid;

\echo '== 4. plain indexes that are a left prefix of another index on the same table'
SELECT a.indrelid::regclass AS table, a.indexrelid::regclass AS redundant, b.indexrelid::regclass AS covered_by
FROM pg_index a
JOIN pg_index b ON a.indrelid = b.indrelid AND a.indexrelid <> b.indexrelid
JOIN pg_class ac ON ac.oid = a.indexrelid
JOIN pg_class bc ON bc.oid = b.indexrelid AND bc.relam = ac.relam
WHERE NOT a.indisunique AND a.indpred IS NULL AND b.indpred IS NULL
  AND a.indexprs IS NULL AND b.indexprs IS NULL
  AND (b.indkey::text = a.indkey::text AND a.indexrelid > b.indexrelid
       OR b.indkey::text LIKE a.indkey::text || ' %')
ORDER BY 1, 2;

\echo '== 5. indexes never used since statistics were reset (check replicas and month-end jobs first)'
SELECT s.relid::regclass AS table, s.indexrelid::regclass AS index, pg_size_pretty(pg_relation_size(s.indexrelid)) AS size
FROM pg_stat_user_indexes s JOIN pg_index i ON i.indexrelid = s.indexrelid
WHERE s.idx_scan = 0 AND NOT i.indisunique
ORDER BY pg_relation_size(s.indexrelid) DESC;

\echo '== 6. tables with a tenant column and no row level security (fine when RLS was not chosen)'
SELECT c.oid::regclass AS table, c.relrowsecurity AS enabled, c.relforcerowsecurity AS forced
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE c.relkind IN ('r', 'p') AND n.nspname NOT IN ('pg_catalog', 'information_schema')
  AND EXISTS (SELECT 1 FROM pg_attribute a WHERE a.attrelid = c.oid AND a.attname = 'hof_id' AND NOT a.attisdropped)
  AND NOT c.relrowsecurity
ORDER BY 1;

\echo '== 7. login roles that can bypass protections (the application role must not appear)'
SELECT rolname, rolsuper, rolbypassrls, rolcreaterole, rolcreatedb
FROM pg_roles
WHERE rolcanlogin AND (rolsuper OR rolbypassrls OR rolcreaterole OR rolcreatedb)
ORDER BY 1;

\echo '== 8. columns whose name suggests a secret or personal data (check how each is protected)'
SELECT table_schema AS schema, table_name AS table, column_name AS column, data_type AS type
FROM information_schema.columns
WHERE table_schema NOT IN ('pg_catalog', 'information_schema')
  AND column_name ~* '(passw|secret|token|api_?key|private_?key|national_?id|passport|bank_?acc|account_?number|card_?no|salary|birth)'
ORDER BY 1, 2, 3;

\echo '== 9. money in floating point'
SELECT table_schema AS schema, table_name AS table, column_name AS column, data_type AS type
FROM information_schema.columns
WHERE table_schema NOT IN ('pg_catalog', 'information_schema')
  AND data_type IN ('real', 'double precision')
  AND column_name ~* '(amount|price|total|balance|cost|salary|fee|tax|_lak)'
ORDER BY 1, 2, 3;
