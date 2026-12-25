# `quote_name`

Builds a bracket-quoted, multi-part object name from up to four name parts
(database, schema, table, column). Missing database and schema parts resolve
to defaults, and `#`-prefixed table names are treated as temporary tables.

---

## Signature

```sql
create or alter function m.quote_name
(
    @db     sysname,
    @schema sysname,
    @table  sysname,
    @column sysname
)
returns $(SchemaName).object_name
```

| Parameter | Type     | Description                                                                                       |
|-----------|----------|---------------------------------------------------------------------------------------------------|
| `@db`     | `sysname`| Database name. `null` resolves to the current database (or `tempdb` for `#` tables).              |
| `@schema` | `sysname`| Schema name. `null` resolves to `dbo` (also `dbo` for `#` tables).                                |
| `@table`  | `sysname`| Table name; optional. When `null`, no table segment is appended.                                  |
| `@column` | `sysname`| Column name; optional. When `null`, no column segment is appended.                                |

**Returns:** `$(SchemaName).object_name` - the assembled quoted name.

---

## Behavior

- Resolves the database with `_resolve_db(@db, @table)` and the schema with
  `_resolve_schema(@db, @schema, @table)`.
- Each resolved part is wrapped with `quotename`:
  - database and schema segments are always present,
  - table and column segments are appended only when their argument is not
    `null`.
- When `@db` is `null`, the database defaults to the current database.
- When `@schema` is `null`, the schema defaults to `dbo`.
- Temporary tables are supported: when `@table` starts with `#`, the database
  resolves to `tempdb` and the schema resolves to `dbo`, overriding the supplied
  `@db` / `@schema` values.
- `@table` and `@column` are optional; with both `null`, the result contains
  only the quoted database and schema.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`; name resolution is delegated to
`_resolve_db` and `_resolve_schema`.

---

## Examples

```sql
select m.quote_name(null, null, N'Table', null);
select m.quote_name(N'mydb', null, N'Table', null);
select m.quote_name(null, N'dbo', N'Table', null);
select m.quote_name(null, N'sales', N'Table', null);
select m.quote_name(N'mydb', N'sales', N'Table', null);
select m.quote_name(null, null, N'Table', N'Column');
select m.quote_name(null, null, N'#Table', null);
select m.quote_name(N'mydb', N'sales', N'#Table', N'Column');
```

---

## Related

- [`parse_column_name`](../parse/parse_column_name.md) - parse a column reference into its parts
- `m._resolve_db` - dependency; resolves the database name
- `m._resolve_schema` - dependency; resolves the schema name
