# `default_info`

Returns detailed default constraint information as a table when the given
table/column/default constraint matches, otherwise returns no rows.

> Alias: [`def_info`](#alias-def_info) returns the same rows.

---

## Signature

```sql
create or alter function default_info
(
    @name $(SchemaName).object_name
)
returns table
```

| Parameter | Type                        | Description                                 |
|-----------|-----------------------------|---------------------------------------------|
| `@name`   | `$(SchemaName).object_name` | Column, table, or default constraint name.  |

**Returns:** a table with one row per matching default constraint.

| Column                 | Type                        | Description                              |
|------------------------|-----------------------------|------------------------------------------|
| `constraint_name`      | `sysname`                   | Default constraint name.                |
| `constraint_object_id` | `int`                       | Default constraint object id.           |
| `parent_object_id`     | `int`                       | Parent table object id.                 |
| `parent_object`        | `$(SchemaName).object_name` | Quoted `schema.table` name.             |
| `parent_column_id`     | `int`                       | Parent column id.                       |
| `parent_column`        | `sysname`                   | Parent column name.                     |
| `definition`           | `nvarchar(max)`             | Default constraint definition.          |
| `create_date`          | `datetime`                  | Constraint create date.                 |
| `modify_date`          | `datetime`                  | Constraint modify date.                 |
| `ms_shipped`           | `bit`                       | `is_ms_shipped` flag.                   |
| `published`            | `bit`                       | `is_published` flag.                    |
| `schema_published`     | `bit`                       | `is_schema_published` flag.             |
| `system_named`         | `bit`                       | `is_system_named` flag.                 |

---

## Specification

`@name` is resolved through `parse_constraint_name(@name, 'D')`:

| Input                  | Resolves to                |
|------------------------|----------------------------|
| `'Age'`                | `dbo.Age` (constraint name)|
| `'Users'`              | `dbo.Users`                |
| `'sales.Products'`     | `sales.Products`           |
| `'db.sales.Products'`  | `db.sales.Products`        |
| `'[sales].[My.Table]'` | `sales.[My.Table]`         |

- A **column name** (with its table), e.g. `dbo.Users.Age`, returns the
  default constraint on that column.
- A **table name**, e.g. `dbo.Users`, returns all default constraints on the
  table.
- A **constraint name**, e.g. `DF_Users_Age`, returns that default constraint.

---

## Behavior

- Current database only; temp tables are not supported.
- Check is done against rows in `sys.default_constraints`.
- Returns no rows when `@name` is null/empty, nothing resolves, or no default
  constraint matches.
- Matches by `constraint object_id` or `parent_object_id`, optionally narrowed
  by `parent_column_id` when a column was specified.
- `parent_object` is `quotename(schema) + '.' + quotename(table)`.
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
select * from m.default_info(N'dbo.Users.Age');

select * from m.default_info(N'dbo.Users');

select * from m.default_info(N'DF_Users_Age');
```

---

## Alias: `def_info`

```sql
create or alter function def_info
(
    @name $(SchemaName).object_name
)
returns table
```

Table-valued wrapper that returns `select * from default_info(@name)`. Same
parameters, result columns, behavior, and errors as `default_info`.

---

## Related

- [`default_summary`](default_summary.md) — summarized default constraint metadata
- [`parse_constraint_name`](../parse/parse_constraint_name.md) — constraint name parser
- [`check_constraint_info`](../check_constraint/check_constraint_info.md) — full check constraint metadata
- [`create_default`](../../procedures/default/create_default.md) — create or converge a default constraint
