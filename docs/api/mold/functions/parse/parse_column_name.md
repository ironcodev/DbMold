# `parse_column_name`

Parses a string containing a column reference and returns its database,
schema, table, and column parts as a single row.

---

## Signature

```sql
create or alter function parse_column_name
(
    @name $(SchemaName).object_name
)
returns table
```

| Parameter | Type                     | Description                          |
|-----------|--------------------------|--------------------------------------|
| `@name`   | `$(SchemaName).object_name` | Column reference. See "Input formats". |

**Returns:** a table with a single row (or no rows when `@name` is null or empty).

| Column          | Type                     | Description                                              |
|-----------------|--------------------------|----------------------------------------------------------|
| `object_id`     | `int`                    | `object_id` of the user table, or `null` if not found.    |
| `db`            | `sysname`                | Resolved database name.                                  |
| `schema`        | `sysname`                | Resolved schema name.                                    |
| `table`         | `sysname`                | Table name segment.                                      |
| `column`        | `sysname`                | Column name segment.                                     |
| `real_table`    | `sysname`                | Resolved table name; for temp tables, the `tempdb.sys.tables` name. |
| `quoted_table`  | `$(SchemaName).object_name` | Fully quoted table reference.                        |
| `quoted_column` | `$(SchemaName).object_name` | Fully quoted column reference.                       |

---

## Input formats

The input is split with `parsename` into up to four segments:

| Input                              | Resolves to                              |
|------------------------------------|------------------------------------------|
| `'Column'`                         | Column only; `table` is `null`, column is `Column` |
| `'Table.Column'`                   | `{db_name()}.dbo.Table.Column`           |
| `'#Table.Column'`                  | `tempdb.dbo.#Table.Column`               |
| `'##Table.Column'`                 | `tempdb.dbo.##Table.Column`              |
| `'Schema.Table.Column'`            | `{db_name()}.Schema.Table.Column`        |
| `'Db.Schema.Table.Column'`         | `Db.Schema.Table.Column`                 |
| `'[sales].[My.Table].[My.Column]'` | `{db_name()}.sales.[My.Table].[My.Column]` |

### Default database and schema

- Missing database defaults via `_resolve_db` (current database, or `tempdb` for temp tables).
- Missing schema defaults via `_resolve_schema` against the caller's `DEFAULT_SCHEMA` or **`dbo`**.

### Quoted names

Each segment must either be unbracketed or fully bracketed. Mixed forms such as
`'[a]b'` and `'a [b]'` are not supported. Whitespace before or after a dot is not
allowed. A missing opening or closing bracket causes all segments to be `null`
(a built-in `parsename` limitation).

---

## Behavior

- Returns no rows when `@name` is null or empty.
- Temp tables (`#Table`, `##Table`) are supported; when found in `tempdb`,
  `real_table` is read from `tempdb.sys.tables`, otherwise it equals `table`.
- `object_id` is resolved as a user table (`U`) via `object_id(db, schema, table, 'U')`.
- `quoted_table` and `quoted_column` are produced by `quote_name`.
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
select * from m.parse_column_name(N'Users.Age');

select * from m.parse_column_name(N'sales.Products.Price');

select * from m.parse_column_name(N'[sales].[My.Table].[My.Column]');
```

---

## Related

- [`parse_table_name`](parse_table_name.md) — parse a table reference
- [`column_info`](../column/column_info.md) — column metadata
- [`column_exists`](../column/column_exists.md) — check whether a column exists
