# `column_type_info`

Returns a single row with type information for a column, or an empty result set
if the specified column or table does not exist. `col_type_info` is an alias.

---

## Signature

```sql
create or alter function column_type_info
(
    @column $(SchemaName).object_name
)
returns table
```

Alias:

```sql
create or alter function col_type_info
(
    @column $(SchemaName).object_name
)
returns table
```

| Parameter | Type                        | Description                                  |
|-----------|-----------------------------|----------------------------------------------|
| `@column` | `$(SchemaName).object_name` | Column reference. See "Input formats".       |

**Returns:** a table with one row per matching column, or no rows.

| Column                    | Type            | Description                                        |
|---------------------------|-----------------|----------------------------------------------------|
| `type`                    | `nvarchar(max)` | Formatted T-SQL type declaration.                  |
| `type_name`               | `sysname`       | System or user-defined type name.                  |
| `type_schema_id`          | `int`           | Type schema id.                                    |
| `type_schema_name`        | `sysname`       | Type schema name.                                  |
| `user_type_id`            | `int`           | User type id.                                      |
| `system_type_id`          | `int`           | System type id.                                    |
| `has_user_defined_type`   | `bit`           | Whether the type is user-defined.                  |
| `has_assembly_type`       | `bit`           | Whether the type is a CLR/assembly type.           |

---

## Specification

`@column` accepts the same forms as `parse_column_name` / `parse_table_name`:

| Input                              | Resolves to                          |
|------------------------------------|--------------------------------------|
| `'Table.Column'`                   | `dbo.Table.Column`                   |
| `'Schema.Table.Column'`            | `Schema.Table.Column`                |
| `'Db.Schema.Table.Column'`         | `Db.Schema.Table.Column`             |
| `'[sales].[My.Table].[My.Column]'` | `sales.[My.Table].[My.Column]`       |

---

## Behavior

- Selects from `$(SchemaName).column_info(@column)`; does not support temp tables.
- Returns no rows when the column or table does not exist.
- `type` is the formatted T-SQL type declaration from `column_info`.
- `has_user_defined_type` is 1 for user-defined types; `has_assembly_type` is 1
  for CLR/assembly types.
- `col_type_info` is a thin wrapper selecting `*` from `column_type_info`;
  all behavior and errors are those of `column_type_info`.
- Current database only; cross-database queries are not supported.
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
select * from m.column_type_info(N'dbo.Users.Age');

select * from m.col_type_info(N'sales.Products.Price');
```

---

## Related

- [`column_info`](column_info.md) — full column metadata
- [`column_xml_info`](column_xml_info.md) — XML metadata for a column
- [`column_type`](column_api.md) — scalar formatted type declaration
