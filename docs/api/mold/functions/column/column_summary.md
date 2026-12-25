# `column_summary`

Returns one compact summary row per column, or an empty result set if the
specified column or table does not exist.

`col_summary` is an alias with identical behavior.

---

## Signature

```sql
create or alter function column_summary
(
    @column $(SchemaName).object_name
)
returns table
```

| Parameter | Type                        | Description                                   |
|-----------|-----------------------------|-----------------------------------------------|
| `@column` | `$(SchemaName).object_name` | Column reference. See "Input formats".        |

**Returns:** a table with one row per matching column.

| Column       | Type            | Description                                                        |
|--------------|-----------------|--------------------------------------------------------------------|
| `column_id`  | `int`           | Column id.                                                         |
| `pk`         | `bit`           | 1 when the column is part of the primary key.                      |
| `fk`         | `bit`           | 1 when the column is the child side of an outgoing foreign key.    |
| `name`       | `sysname`       | Column name.                                                       |
| `type`       | `nvarchar(517)` | Formatted T-SQL type declaration, e.g. `varchar(100)`.             |
| `max_length` | `int`           | Raw `sys.columns.max_length` in bytes; `-1` = max.                 |
| `length`     | `int`           | Character or byte length; `-1` = max.                              |
| `nullable`   | `bit`           | Nullable flag.                                                     |
| `identity`   | `bit`           | Identity flag.                                                     |
| `computed`   | `bit`           | Computed column flag.                                              |
| `persisted`  | `bit`           | Persisted computed column flag.                                    |
| `sparse`     | `bit`           | Sparse column flag.                                                |
| `filestream` | `bit`           | Filestream flag.                                                   |
| `xml`        | `bit`           | 1 for the xml system type.                                         |
| `default`    | `nvarchar(max)` | Normalized default expression (via `_normalize_default_for_compare`). |
| `formula`    | `nvarchar(max)` | Normalized computed definition; `null` when not computed.          |
| `description`| `nvarchar(max)` | `MS_Description` extended property value.                          |
| `parent`     | `nvarchar(max)` | Fully qualified referenced column(s) for outgoing FKs.             |

> **Note:** the SQL header comment describes `default` as `bit`, but the
> function actually returns `_normalize_default_for_compare(c.default_value)`,
> which is the normalized default expression as `nvarchar(max)`.

---

## Specification

`@column` accepts the same forms as `parse_column_name` / `parse_table_name`:

| Input                            | Resolves to                        |
|----------------------------------|------------------------------------|
| `'Table.Column'`                 | `dbo.Table.Column`                 |
| `'Schema.Table.Column'`          | `Schema.Table.Column`              |
| `'Db.Schema.Table.Column'`       | `Db.Schema.Table.Column`           |
| `'[sales].[My.Table].[My.Column]'` | `sales.[My.Table].[My.Column]`   |

If a two-part table name is given instead of a column reference, all columns
of that table are returned (via `column_info`).

---

## Behavior

- Built on `column_info`; each returned row maps directly to a `column_info`
  row.
- Supports passing a table name to return all columns of that table.
- `fk` is 1 when `column_info.parent_column` is not null, else 0.
- `type` is resolved lazily per row via `column_type` using the fully qualified
  column reference.
- `default` is the normalized default expression, not a `bit` flag and not the
  raw `sys.default_constraints` definition.
- `formula` is the normalized computed definition; `null` when the column is
  not computed.
- Temp tables are not supported.
- Current database only; cross-database references are not supported.
- Returns no rows when the column or table does not exist.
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
select * from m.column_summary(N'dbo.Users.Age');

select * from m.column_summary(N'sales.Products');

select name, type, nullable, [default]
from m.col_summary(N'dbo.Users.CreatedAt');
```

---

## Related

- [`column_info`](column_info.md) — detailed column metadata
- [`column_api`](column_api.md) — scalar column property functions
- [`column_exists`](column_exists.md) — check whether a column exists
- [`parse_column_name`](parse_column_name.md) — column name parser
