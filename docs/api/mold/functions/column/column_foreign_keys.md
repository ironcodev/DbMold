# `column_foreign_keys`

Returns the incoming and/or outgoing foreign key rows for a given column or
table. Each row describes one FK constraint column pair, its direction, and the
constraint's referential actions.

---

## Signature

```sql
create or alter function column_foreign_keys
(
    @column $(SchemaName).object_name,
    @dir    varchar(8)
)
returns table
```

| Parameter | Type                        | Description                                                  |
|-----------|-----------------------------|--------------------------------------------------------------|
| `@column` | `$(SchemaName).object_name` | Column or table reference. See "Input formats".              |
| `@dir`    | `varchar(8)`                | Direction filter. See "Direction values".                    |

**Returns:** a table with zero or more FK rows.

| Column                  | Type         | Description                                                                 |
|-------------------------|--------------|-----------------------------------------------------------------------------|
| `direction`             | `varchar(8)` | `'outgoing'` for the child side, `'incoming'` for the referenced side.       |
| `constraint_name`       | `sysname`    | Foreign key constraint name.                                                |
| `constraint_object_id`  | `int`        | `sys.foreign_keys.object_id` of the constraint.                             |
| `original_child_column` | `sysname`    | Column name from the input reference when the input column is on the child side; else `null`. |
| `child_schema`          | `sysname`    | Child (referencing) schema name.                                            |
| `child_table`           | `sysname`    | Child (referencing) table name.                                             |
| `child_column`          | `sysname`    | Child (referencing) column name.                                            |
| `parent_schema`         | `sysname`    | Parent (referenced) schema name.                                            |
| `parent_table`          | `sysname`    | Parent (referenced) table name.                                             |
| `original_parent_column`| `sysname`    | Column name from the input reference when the input column is on the parent side; else `null`. |
| `parent_column`         | `sysname`    | Parent (referenced) column name.                                            |
| `key_index_id`          | `int`        | Index id of the referenced key on the parent table.                         |
| `constraint_column_id`  | `int`        | Ordinal position of this column pair within the FK constraint.              |
| `create_date`           | `datetime`   | Constraint creation date.                                                   |
| `modify_date`           | `datetime`   | Constraint last-modified date.                                              |
| `ms_shipped`            | `bit`        | `sys.foreign_keys.is_ms_shipped`.                                           |
| `disabled`              | `bit`        | 1 when the constraint is disabled.                                          |
| `not_for_replication`   | `bit`        | 1 when the constraint is marked not for replication.                        |
| `not_trusted`           | `bit`        | 1 when the constraint is not trusted.                                       |
| `published`             | `bit`        | 1 when the constraint is published for replication.                        |
| `system_named`          | `bit`        | 1 when the constraint was system-named.                                     |
| `delete_rule`           | `varchar(120)` | `ON DELETE` referential action description (`NO_ACTION`, `CASCADE`, `SET_NULL`, `SET_DEFAULT`). |
| `update_rule`           | `varchar(120)` | `ON UPDATE` referential action description.                                |

### Alias

| Alias    | Target                |
|----------|-----------------------|
| `col_fks`| `column_foreign_keys` |

`col_fks` takes the same `(@column, @dir)` arguments and returns the same rows.

### Direction values

| `@dir` value            | Rows returned                              |
|-------------------------|--------------------------------------------|
| `null` or `''`          | Both `outgoing` and `incoming` rows.       |
| `'out'` / `'outgoing'`  | Only rows where the target is on the child (referencing) side. |
| `'in'` / `'incoming'`   | Only rows where the target is on the parent (referenced) side. |

Any other value matches neither branch and returns an empty result set.

---

## Specification

`@column` accepts the same forms as `parse_column_names` / `parse_table_name`:

| Input                              | Resolves to                          |
|------------------------------------|--------------------------------------|
| `'Table.Column'`                   | `dbo.Table.Column`                   |
| `'Schema.Table.Column'`            | `Schema.Table.Column`                |
| `'Db.Schema.Table.Column'`         | `Db.Schema.Table.Column`             |
| `'[sales].[My.Table].[My.Column]'` | `sales.[My.Table].[My.Column]`       |

When a two-part table name is given instead of a column reference, all columns
of that table are used as targets.

---

## Behavior

- Current database only; the parsed reference must resolve to `db_name()`.
- Returns no rows when the column or table does not exist, or when the column
  has no matching foreign keys.
- Outgoing rows match target columns against `sys.foreign_key_columns.parent_*`
  (the child side) and report `direction = 'outgoing'`.
- Incoming rows match target columns against
  `sys.foreign_key_columns.referenced_*` (the parent side) and report
  `direction = 'incoming'`.
- For a composite FK, each constraint column pair produces its own row, ordered
  by `constraint_column_id`; both branches join the child and parent columns.
- `original_child_column` is the column name from the input reference only for
  outgoing rows; it is `null` for incoming rows. `original_parent_column` is the
  input column name only for incoming rows; it is `null` for outgoing rows. When
  the input is a table name, both original columns are `null`.
- Temp tables are not supported.
- Never raises.

---

## Convergence

Pure read — safe to call any number of times.

---

## Errors

None. Invalid `@dir` values return an empty result set rather than throwing.

---

## Examples

```sql
-- All foreign keys for a column, incoming and outgoing
select * from m.column_foreign_keys(N'dbo.Orders.UserId', null);

-- Outgoing foreign keys only
select * from m.column_foreign_keys(N'dbo.Orders.UserId', 'out');

-- Incoming foreign keys only
select * from m.column_foreign_keys(N'dbo.Orders.UserId', 'incoming');

-- Alias
select * from m.col_fks(N'dbo.Orders.UserId', 'outgoing');

-- All foreign keys that reference any column of a table
select * from m.column_foreign_keys(N'sales.Products', null);
```

---

## Related

- [`column_info`](column_info.md) — detailed column metadata, including `parent_column`
- [`has_foreign_key`](has_foreign_key.md) — bit predicate for FK involvement
- [`column_exists`](column_exists.md) — check whether a column exists
- [`parse_column_names`](parse_column_names.md) — column name parser
