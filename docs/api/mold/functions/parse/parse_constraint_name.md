# `parse_constraint_name`

Parses a string assuming it contains a column name, a table name, or a
constraint name and returns the resolved object, parent object, and column as a
row. Returns no rows when the input is empty or the resolved database is not
the current database.

---

## Signature

```sql
create or alter function parse_constraint_name
(
    @name $(SchemaName).object_name,
    @type nvarchar(2)
)
returns @result table
(
    [object_id]        int     null,
    [parent_object_id] int     null,
    [column]           sysname null
)
```

| Parameter | Type                         | Description                                                    |
|-----------|------------------------------|----------------------------------------------------------------|
| `@name`   | `$(SchemaName).object_name`  | Column, table, or constraint reference. See "Input formats".   |
| `@type`   | `nvarchar(2)`                | Object type code passed to `parse_object_name` when the input is treated as a constraint/object name. |

**Returns:** a table with at most one row.

| Column             | Type      | Description                                                    |
|--------------------|-----------|----------------------------------------------------------------|
| `object_id`        | `int`     | Resolved object id (column, table, or constraint).             |
| `parent_object_id` | `int`     | Parent table object id when resolved as a column or table; `null` otherwise. |
| `column`           | `sysname` | Column name when resolved as a column; `null` otherwise.        |

---

## Input formats

| Input                            | Resolves to                              |
|----------------------------------|------------------------------------------|
| `'Table.Column'`                 | `{db_name()}.dbo.Table.Column`           |
| `'Schema.Table.Column'`          | `{db_name()}.Schema.Table.Column`        |
| `'Db.Schema.Table.Column'`       | `{db_name()}.Db.Schema.Table.Column`     |
| `'[sales].[My.Table].[Column]'`   | `{db_name()}.sales.[My.Table].[Column]`  |
| `'Table'`                        | `{db_name()}.dbo.Table`                  |
| `'Schema.Table'`                 | `{db_name()}.Schema.Table`               |
| `'Db.Schema.Table'`              | `{db_name()}.Db.Schema.Table`            |
| `'[sales].[My.Table]'`           | `{db_name()}.sales.[My.Table]`           |
| `'DF_Users_IsActive'`            | constraint name resolved via `parse_object_name` |
| `'CK_Users_AgeGt0'`              | constraint name resolved via `parse_object_name` |
| `'UC_Users_username'`            | constraint name resolved via `parse_object_name` |

---

## Behavior

- Does not support temp tables.
- Applies to the current database only. If the parsed database is not
  `db_name()`, no row is returned.
- First attempts to resolve `@name` as a column via `parse_column_name`
  (requiring non-null `object_id` and `column`).
- If not a column, attempts to resolve it as a table via `parse_table_name`
  (requiring non-null `object_id` and `column` from the table parser to be
  `null`).
- If neither resolves, clears the column and resolves the name via
  `parse_object_name(@name, @type)`, taking the first matching row.
- Returns no row when `@name` is empty (via `is_empty`) or when neither the
  parent object nor the object resolves.
- Never raises.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select * from m.parse_constraint_name(N'dbo.Users', N'U');

select * from m.parse_constraint_name(N'dbo.Users.Age', N'U');
```

---

## Related

- [`parse_column_name`](parse_column_name.md) — single column parser
- [`parse_table_name`](parse_table_name.md) — table name parser
- [`parse_object_name`](parse_object_name.md) — object name parser
