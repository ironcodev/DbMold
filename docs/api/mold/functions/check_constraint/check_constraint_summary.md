# `check_constraint_summary`

Returns summarized check constraint information as a table when the given
table has a CHECK CONSTRAINT matching the given column/table/constraint name;
otherwise returns no rows.

---

## Signature

```sql
create or alter function check_constraint_summary
(
    @name $(SchemaName).object_name
)
returns table
```

| Parameter | Type                        | Description                           |
|-----------|-----------------------------|---------------------------------------|
| `@name`   | `$(SchemaName).object_name` | Column, table, or constraint name.    |

**Returns:** a table with one row per matching check constraint.

| Column                 | Type            | Description                                      |
|------------------------|-----------------|--------------------------------------------------|
| `constraint_object_id` | `int`           | Check constraint object id.                      |
| `constraint_name`      | `sysname`       | Check constraint name.                           |
| `parent_object`        | `$(SchemaName).object_name` | Quoted `schema.table` name.        |
| `parent_column`        | `sysname`       | Parent column name.                              |
| `definition`           | `nvarchar(max)` | Normalized check constraint expression.          |
| `disabled`             | `bit`           | Whether the constraint is disabled.              |
| `options`              | `nvarchar(max)` | JSON object with the boolean constraint flags.   |

`options` JSON properties: `ms_shipped`, `not_for_replication`, `not_trusted`,
`published`, `schema_published`, `system_named`, `uses_database_collation`.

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
  constraints on that column.
- A **table name**, e.g. `dbo.Users`, returns all check constraints on the
  table.
- A **constraint name**, e.g. `CK_Users_Age`, returns that check constraint.

---

## Behavior

- Current database only; temp tables are not supported.
- Check is done against rows in `sys.check_constraints`.
- `definition` is normalized via `_normalize_check_constraint_for_compare`.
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
select * from m.check_constraint_summary(N'dbo.Users.Age');

select * from m.check_constraint_summary(N'dbo.Users');

select * from m.check_constraint_summary(N'CK_Users_Age');
```

---

## Related

- [`check_constraint_info`](check_constraint_info.md) — full check constraint metadata
- [`check_constraint_exists`](check_constraint_exists.md) — check whether a check constraint exists
- [`create_check_constraint`](create_check_constraint.md) — create or converge a check constraint