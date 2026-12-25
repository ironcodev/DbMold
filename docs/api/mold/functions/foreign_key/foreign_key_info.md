# `foreign_key_info`

Returns foreign key constraint information as a table for a given constraint
name, table/column reference, or composite column list, optionally filtered by
direction. Each row describes one FK constraint column pair.

---

## Signature

```sql
create or alter function foreign_key_info
(
    @name $(SchemaName).object_name,
    @dir  varchar(8)
)
returns table
```

| Parameter | Type                         | Description                                            |
|-----------|------------------------------|--------------------------------------------------------|
| `@name`   | `$(SchemaName).object_name`  | Foreign key constraint name, or table/column reference. See "Input formats". |
| `@dir`    | `varchar(8)`                 | Direction filter. See "Direction values".              |

**Returns:** a table with zero or more FK rows.

| Column                | Type         | Description                                                                 |
|-----------------------|--------------|-----------------------------------------------------------------------------|
| `direction`           | `varchar(8)` | `'outgoing'` for the child side, `'incoming'` for the referenced side.       |
| `constraint_name`     | `sysname`    | Foreign key constraint name.                                                |
| `constraint_object_id`| `int`        | `sys.foreign_keys.object_id` of the constraint.                             |
| `child_schema`        | `sysname`    | Child (referencing) schema name.                                            |
| `child_table`         | `sysname`    | Child (referencing) table name.                                             |
| `child_column`        | `sysname`    | Child (referencing) column name.                                            |
| `parent_schema`       | `sysname`    | Parent (referenced) schema name.                                            |
| `parent_table`        | `sysname`    | Parent (referenced) table name.                                             |
| `parent_column`       | `sysname`    | Parent (referenced) column name.                                            |
| `key_index_id`        | `int`        | Index id of the referenced key on the parent table.                         |
| `constraint_column_id`| `int`        | Ordinal position of this column pair within the FK constraint.              |
| `create_date`         | `datetime`   | Constraint creation date.                                                   |
| `modify_date`         | `datetime`   | Constraint last-modified date.                                              |
| `ms_shipped`          | `bit`        | `sys.foreign_keys.is_ms_shipped`.                                           |
| `disabled`            | `bit`        | `1` when the constraint is disabled.                                        |
| `not_for_replication` | `bit`        | `1` when the constraint is marked not for replication.                      |
| `not_trusted`         | `bit`        | `1` when the constraint is not trusted.                                     |
| `published`           | `bit`        | `1` when the constraint is published for replication.                      |
| `schema_published`    | `bit`        | `sys.foreign_keys.is_schema_published`.                                     |
| `system_named`        | `bit`        | `1` when the constraint was system-named.                                  |
| `delete_rule`         | `varchar(12)`| `ON DELETE` referential action description (`NO_ACTION`, `CASCADE`, `SET_NULL`, `SET_DEFAULT`). |
| `update_rule`         | `varchar(12)`| `ON UPDATE` referential action description.                                |

### Alias

| Alias     | Target             |
|-----------|--------------------|
| `fk_info` | `foreign_key_info` |

`fk_info` takes the same `(@name, @dir)` arguments and returns the same rows.

### Direction values

| `@dir` value            | Rows returned                                                       |
|-------------------------|---------------------------------------------------------------------|
| `null` or `''`          | Both `outgoing` and `incoming` rows.                                |
| `'out'` / `'outgoing'`  | Only rows where the target is on the child (referencing) side.      |
| `'in'` / `'incoming'`   | Only rows where the target is on the parent (referenced) side.      |

Any other value is ignored by the filter and returns both directions.

---

## Specification

`@name` accepts the same forms as `parse_column_names` / `parse_object_name`:

| Input                              | Resolves to                          |
|------------------------------------|--------------------------------------|
| `'FK_OrderDetails_OrderId'`        | Foreign key constraint name          |
| `'Table'`                          | `dbo.Table`                          |
| `'Schema.Table'`                   | `Schema.Table`                       |
| `'Db.Schema.Table'`                | `Db.Schema.Table`                    |
| `'[sales].[My.Table]'`             | `sales.[My.Table]`                   |
| `'OrderDetails.OrderId'`           | `dbo.OrderDetails.OrderId`           |
| `'UserRoles(UserId,RoleId)'`       | Composite column list on a table     |

- A **foreign key constraint name** resolves via `parse_object_name(@name, 'F')`
  and returns both `outgoing` and `incoming` rows for that constraint.
- A **column reference** (including a parenthesized composite list) returns
  `outgoing` rows where the input matches the child side and `incoming` rows
  where it matches the parent side.
- A **table name** matches all columns of that table on each side.

---

## Behavior

- Current database only; temp tables are not supported.
- When `@name` resolves to an existing foreign key object, all column pairs of
  that constraint are emitted twice: once with `direction = 'outgoing'` and
  once with `direction = 'incoming'`.
- Otherwise `sys.foreign_key_columns` is joined to `parse_column_names(@name)` on
  the child side (`outgoing`) and on the parent side (`incoming`).
- For a composite FK, each constraint column pair produces its own row, ordered
  by `constraint_column_id` where returned by the base query.
- When `@dir` is one of `'in'`, `'out'`, `'incoming'`, or `'outgoing'`, rows for
  the other direction are deleted from the result; `null`, `''`, and unrecognized
  values leave both directions in place.
- Returns no rows when `@name` does not match any constraint or column.
- Never raises.

---

## Convergence

Pure read — safe to call any number of times.

---

## Errors

None. The function does not `throw`. Unrecognized `@dir` values return both
directions.

---

## Examples

```sql
-- All rows for a constraint, incoming and outgoing
select * from m.foreign_key_info(N'FK_OrderDetails_OrderId', null);

-- Outgoing rows for a column
select * from m.foreign_key_info(N'OrderDetails.OrderId', 'out');

-- Incoming rows for a column
select * from m.foreign_key_info(N'Orders.Id', 'incoming');

-- Composite foreign key columns
select * from m.foreign_key_info(N'UserRoles(UserId,RoleId)', null);

-- Alias
select * from m.fk_info(N'OrderDetails.OrderId', 'outgoing');
```

---

## Related

- [`foreign_key_exists`](foreign_key_exists.md) — bit predicate for FK existence
- [`column_foreign_keys`](../column/column_foreign_keys.md) — incoming and outgoing FK rows for a column or table
- [`parse_column_names`](../parse/parse_column_names.md) — column reference parser
- [`parse_object_name`](../parse/parse_object_name.md) — object name parser
