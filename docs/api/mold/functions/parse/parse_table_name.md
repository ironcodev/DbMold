# `parse_table_name`

Parses a string containing a table reference and returns its database,
schema, and table parts as a single row.

---

## Signature

```sql
create or alter function parse_table_name
(
    @name $(SchemaName).object_name
)
returns table
```

| Parameter | Type                     | Description                          |
|-----------|--------------------------|--------------------------------------|
| `@name`   | `$(SchemaName).object_name` | Table reference. See "Input formats". |

**Returns:** a table with a single row (or no rows when `@name` is null or empty).

| Column          | Type                     | Description                                              |
|-----------------|--------------------------|----------------------------------------------------------|
| `object_id`     | `int`                    | `object_id` of the user table, or `null` if not found.    |
| `db`            | `sysname`                | Resolved database name.                                  |
| `schema`        | `sysname`                | Resolved schema name.                                    |
| `table`         | `sysname`                | Table name segment.                                      |
| `column`        | `sysname`                | Extra segment when a 3/4-part name is reinterpreted, else `null`. |
| `real_table`    | `sysname`                | Resolved table name; for temp tables, the `tempdb.sys.tables` name. |
| `quoted_table`  | `$(SchemaName).object_name` | Fully quoted table reference.                        |
| `quoted_column` | `$(SchemaName).object_name` | Always `null` (not populated by this function).     |

---

## Input formats

The input is split with `parsename` into up to four segments:

| Input                   | Resolves to                          |
|-------------------------|--------------------------------------|
| `'Table'`               | `{db_name()}.dbo.Table`              |
| `'#Table'`              | `tempdb.dbo.#Table`                  |
| `'##Table'`             | `tempdb.dbo.##Table`                 |
| `'Schema.Table'`        | `{db_name()}.Schema.Table`           |
| `'Db.Schema.Table'`     | `Db.Schema.Table`                    |
| `'[sales].[My.Table]'`  | `{db_name()}.sales.[My.Table]`       |

### Default database and schema

- Missing database defaults via `_resolve_db` (current database, or `tempdb` for temp tables).
- Missing schema defaults via `_resolve_schema` against the caller's `DEFAULT_SCHEMA` or **`dbo`**.

### Quoted names

Each segment must either be unbracketed or fully bracketed. Mixed forms and
whitespace around dots are not supported. A missing opening or closing bracket
causes all segments to be `null` (a built-in `parsename` limitation).

---

## Behavior

- Returns no rows when `@name` is null or empty.
- For a three-part input where the middle segment matches an existing schema in
  `sys.schemas`, the input is reinterpreted as `Schema.Table.Column` (the first
  segment is treated as a schema, not a database).
- For four-part input, the first three segments are `db.schema.table` and the
  fourth is stored in `column`.
- Temp tables (`#Table`, `##Table`) are supported; when found in `tempdb`,
  `real_table` is read from `tempdb.sys.tables`, otherwise it equals `table`.
- `object_id` is resolved as a user table (`U`) via `object_id(db, schema, table, 'U')`.
- `quoted_table` is produced by `quote_name`; `quoted_column` is left `null`.
- Never raises.

---

## Convergence

Pure read — safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select * from m.parse_table_name(N'Users');

select * from m.parse_table_name(N'sales.Products');

select * from m.parse_table_name(N'[sales].[My.Table]');
```

---

## Related

- [`parse_column_name`](parse_column_name.md) — parse a column reference
- [`table_exists`](../table/table_exists.md) — check whether a table exists
