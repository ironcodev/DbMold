---
name: sql-server-developer
description: Use when writing or reviewing T-SQL for Microsoft SQL Server. Covers idempotent DDL patterns, catalog views, the type system, JSON, dynamic SQL, transactions/locking, UDF restrictions, and common gotchas.
---

# SQL Server Developer — Skill (for AI Agents)

You are writing or reviewing T-SQL for Microsoft SQL Server. Apply these rules.
Assume the target version is the one stated by the project; never use features
newer than it.

## Version gates

- `JSON_*` (`OPENJSON`, `JSON_VALUE`, `JSON_QUERY`, `ISJSON`): 2016+
- `DROP INDEX IF EXISTS`, `DROP TABLE IF EXISTS`: 2016+
- `STRING_AGG`, `STRING_ESCAPE`, `TRANSLATE`, `TRIM`: 2017+
- `OPTIMIZE_FOR_SEQUENTIAL_KEY`: 2019+

## Idempotent DDL

Make DDL safe to re-run. Pattern:

```sql
IF OBJECT_ID(N'dbo.Foo', N'U') IS NULL
    CREATE TABLE dbo.Foo (...);
```

- Check `sys.objects` / `sys.schemas` / `sys.types` before `CREATE`.
- Wrap multi-statement changes in a transaction with `SET XACT_ABORT ON` +
  `BEGIN TRY/CATCH`; check `XACT_STATE()` before COMMIT/ROLLBACK.

## Catalog views (know these)

- `sys.objects` — `type`: `U` table, `V` view, `P` proc, `FN`/`IF`/`TF`
  function, `TR` trigger, `SN` synonym.
- `sys.schemas`, `sys.tables`, `sys.columns`, `sys.types`.
- `sys.indexes` — `type`: `0` heap, `1` clustered, `2` nonclustered, `3` xml,
  `4` spatial, `5/6` columnstore. Flags: `is_unique`, `is_primary_key`,
  `is_unique_constraint`, `is_disabled`, `has_filter`, `filter_definition`.
- `sys.index_columns` — `key_ordinal`, `is_included_column`, `is_descending_key`.
- `sys.foreign_keys`, `sys.foreign_key_columns`, `sys.key_constraints` (PK/UQ),
  `sys.default_constraints`, `sys.check_constraints`.
- `sys.stats` (`no_recompute`), `sys.partitions` (`data_compression`),
  `sys.data_spaces` (filegroups / partition schemes).
- `sys.sql_expression_dependencies`, `sys.extended_properties` (`MS_Description`).

## Type system

- `sys.columns.max_length` is in **bytes**; `-1` means `(max)`; for
  `nchar`/`nvarchar` divide by 2 to get characters.
- `system_type_id` = base type; `user_type_id` may be a UDT/alias.
- `sys.types` flags: `is_user_defined`, `is_table_type`, `is_assembly_type`.

## Name handling

- `QUOTENAME(name)` to quote an identifier; `PARSENAME(name, n)` to split a
  dotted name (`1` object, `2` schema, `3` db, `4` server).
- `OBJECT_ID(N'db.schema.object', N'U')` returns the id or NULL.
- Resolve unqualified names against `dbo` explicitly for portability.

## JSON

- `JSON_VALUE(path)` = scalar; `JSON_QUERY(path)` = object/array; `OPENJSON(...)`
  = rowset.
- `ISJSON(text)` = 1/0. JSON functions return NULL (not an error) on invalid
  JSON in lax mode.
- `STRING_AGG(expr, sep) WITHIN GROUP (ORDER BY ...)` — order is significant.
- In an inline TVF, use `OPENJSON` via `CROSS APPLY`.

## Dynamic SQL

- Use `sp_executesql` with parameters; never concatenate untrusted values.
- Build identifiers with `QUOTENAME`; keep the dynamic string minimal.

## Transactions & locking

- `SET XACT_ABORT ON`; `BEGIN TRY/CATCH`; check `XACT_STATE()` before COMMIT.
- `SAVE TRANSACTION name` + `ROLLBACK TRANSACTION name` to undo only your own
  work inside a caller-owned transaction.
- `sp_getapplock @LockOwner='Transaction'` to serialize concurrent helpers;
  acquire it only after a transaction is open.

## UDF restrictions (important)

- Scalar UDFs: **no `THROW`/`RAISERROR`, no side effects, no dynamic SQL, no
  temp tables** (use table variables), no non-deterministic functions without
  care.
- Inline TVFs are a single `RETURN (SELECT ...)`; they can `CROSS APPLY`
  `OPENJSON` and other TVFs but cannot `THROW`.
- Flag invalid input with a returned `bit` (e.g. `*_valid`) instead of raising.

## Common gotchas

- `DROP INDEX name ON schema.table` requires the table; index names are unique
  per table only.
- You cannot `DROP INDEX` a PK or unique-constraint backing index — use
  `ALTER TABLE ... DROP CONSTRAINT`.
- Cross-database foreign keys are not supported.
- String comparisons follow the database collation (often case-insensitive).
- Dropping a table removes its own indexes/constraints; incoming FKs on other
  tables must be dropped first.
