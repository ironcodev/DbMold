# `check_constraint_info`

Returns check constraint information as a table when the given table has a
CHECK CONSTRAINT matching the given column/table/constraint name; otherwise
returns no rows.

---

## Signature

```sql
create or alter function check_constraint_info
(
    @name $(SchemaName).object_name
)
returns table
```

| Parameter | Type                    | Description                           |
|-----------|-------------------------|---------------------------------------|
| `@name`   | `$(SchemaName).object_name` | Column, table, or constraint name. |

**Returns:** a table with one row per matching check constraint.

| Column                    | Type                    | Description                                   |
|---------------------------|-------------------------|-----------------------------------------------|
| `constraint_name`         | `sysname`               | Check constraint name.                        |
| `constraint_object_id`    | `int`                   | Check constraint object id.                   |
| `parent_object_id`        | `int`                   | Parent table object id.                       |
| `parent_object`           | `$(SchemaName).object_name` | Quoted `schema.table` name.               |
| `parent_column_id`        | `int`                   | Parent column id (`0` for table-level).       |
| `parent_column`           | `sysname`               | Parent column name.                           |
| `definition`              | `nvarchar(max)`         | Check constraint expression.                  |
| `create_date`             | `datetime`              | Creation date.                                |
| `modify_date`             | `datetime`              | Last modification date.                       |
| `ms_shipped`              | `bit`                   | `is_ms_shipped`.                              |
| `disabled`                | `bit`                   | `is_disabled`.                                |
| `not_for_replication`     | `bit`                   | `is_not_for_replication`.                     |
| `not_trusted`             | `bit`                   | `is_not_trusted`.                             |
| `published`               | `bit`                   | `is_published`.                               |
| `schema_published`        | `bit`                   | `is_schema_published`.                        |
| `system_named`            | `bit`                   | `is_system_named`.                            |
| `uses_database_collation` | `bit`                   | `uses_database_collation`.                    |

---

## Specification

`@name` accepts the same forms as `parse_constraint_name`:

| Input                  | Resolves to                |
|------------------------|----------------------------|
| `'Products'`           | `dbo.Products`             |
| `'sales.Products'`     | `sales.Products`           |
| `'db.sales.Products'`  | `db.sales.Products`        |
| `'[sales].[My.Table]'` | `sales.[My.Table]`         |

- A **column name** (with its table), e.g. `dbo.Users.Age`, returns check
  constraints on that column (and table-level constraints whose normalized
  definition mentions the column).
- A **table name**, e.g. `dbo.Users`, returns all check constraints on the
  table.
- A **constraint name**, e.g. `CK_Users_Age`, returns that check constraint.

---

## Behavior

- Current database only; temp tables are not supported.
- Check is done against rows in `sys.check_constraints`.
- For a table-level check constraint (`parent_column_id = 0`), a column-name
  filter matches when the normalized definition contains the column name.
- Returns no rows when `@name` is null/empty, the table does not exist, or no
  check constraint matches.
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
select * from m.check_constraint_info(N'dbo.Users.Age');

select * from m.check_constraint_info(N'dbo.Users');

select * from m.check_constraint_info(N'CK_Users_Age');
```

---

## Related

- [`check_constraint_exists`](check_constraint_exists.md) — check whether a check constraint exists
- [`create_check_constraint`](create_check_constraint.md) — create or converge a check constraint
- [`drop_check_constraint`](drop_check_constraint.md) — drop a check constraint