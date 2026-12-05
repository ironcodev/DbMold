---
name: sql-server-developer
description: Use when writing or reviewing T-SQL for Microsoft SQL Server. Covers idempotent DDL patterns, catalog views, the type system, JSON, dynamic SQL, transactions/locking, UDF restrictions, and common gotchas.
---

# SQL Server Developer — Skill (for AI Agents)

You are writing or reviewing `T-SQL` for `Microsoft SQL Server`. Apply these rules.
Assume the target version is the one stated by the project; never use features
newer than it.

## T-SQL stored procedure & function authoring
- writing `create or alter procedure/function` with proper error handling (`try...catch`, `throw`, `raiserror`), `return` values, and table-valued UDFs.

## Metadata introspection
querying `sys.tables`, `sys.columns`, `sys.types`, `sys.default_constraints`, `sys.foreign_keys`, `sys.foreign_key_columns`, `sys.schemas`, and `object_id/COL_LENGTH/COLUMNPROPERTY`.

## Version gates

- `JSON_*` (`openjson`, `json_value`, `json_query`, `isjson`): 2017+
- `drop index if exists`, `drop table if exists`: 2017+
- `string_agg`, `string_escape`, `translate`, `trim`: 2017+
- `OPTIMIZE_FOR_SEQUENTIAL_KEY`: 2019+

## Idempotent DDL

- "check → compare → create/alter/no-op" logic;
- Make DDL safe to re-run. example pattern:

```sql
if object_id(N'dbo.Foo', N'U') is null
    create table dbo.Foo (...);
```

- Check `sys.objects` / `sys.schemas` / `sys.types` before `create`.
- Wrap multi-statement changes in a transaction with `set xact_abort on` +
  `begin try/catch`; check `xact_state()` before commit/rollback.
- do not rely on auto-generated names for defaults and constraints that differ per server, use a contract for naming if no name specified.

## SQL Server Version Compatibility
`SQL Server 2017+` feature matrix — `JSON` functions, `create or alter`, `string_agg`, `trim`, `drop ... if exists`. Know which features are safe for the stated minimum.

### Cross-version testing
- validating behavior on 2017, 2019, 2022 (and ideally Azure SQL / SQL Server on Linux).

### Collation & case-sensitivity
— metadata queries must work under case-sensitive collations (`Latin1_General_CS_AS`).

## Catalog views (know these)

- `sys.objects` — `type`: `U` table, `V` view, `P` proc, `FN`/`if`/`TF`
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

- `quotename(name)` to quote an identifier;
- `object_id(N'db.schema.object', N'U')` returns the id or null.
- Resolve unqualified names against `dbo` explicitly for portability.

## JSON in T-SQL (SQL Server 2017+)

- `json_value(path)` = scalar; `JSON_QUERY(path)` = object/array; `openjson(...)`
  = rowset.
- `ISJSON(text)` = 1/0. JSON functions return null (not an error) on invalid
  JSON in lax mode.
- `string_agg(expr, sep) within group (order by ...)` — order is significant.
- In an inline TVF, use `openjson` via `cross apply`.
- handling nested arrays (e.g., columns array in `m.create_table`), defaults, and type coercion (`bit`, `int`).

## Dynamic SQL

- Use `sp_executesql` with parameters; never concatenate untrusted values.
- Build identifiers with `quotename`; keep the dynamic string minimal.

## Transactions & locking

- `set xact_abort on`; `begin try/catch`; check `xact_state()` before commit.
- `save transaction name` + `rollback transaction name` to undo only your own
  work inside a caller-owned transaction.
- `sp_getapplock @LockOwner='Transaction'` to serialize concurrent helpers;
  acquire it only after a transaction is open.

## UDF restrictions

- Scalar UDFs: **no `throw`/`raiserror`, no side effects, no dynamic SQL, no
  temp tables** (use table variables), no non-deterministic functions without
  care.
- Inline TVFs are a single `return (select ...)`; they can `cross apply`
  `openjson` and other TVFs but cannot `throw`.
- Flag invalid input with a returned `bit` (e.g. `*_valid`) instead of raising.

## Common gotchas

- `drop index name on schema.table` requires the table; index names are unique
  per table only.
- You cannot `drop index` a PK or `unique-constraint` backing index — use
  `alter table ... drop constraint`.
- Cross-database foreign keys are not supported.
- String comparisons follow the database collation (often case-insensitive).
- Dropping a table removes its own indexes/constraints; incoming FKs on other
  tables must be dropped first.

## Permissions & security
- `create procedure`, `create function`, `alter`, `EXECUTE`; avoiding SQL injection via whitelisting identifier characters before `quotename`.