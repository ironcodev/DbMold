# `default_summary`

Returns summarized default constraint information as a table when the given
table/column/default constraint matches, otherwise returns no rows.

> Alias: [`def_summary`](#alias-def_summary) returns the same rows.

---

## Signature

```sql
create or alter function default_summary
(
    @name $(SchemaName).object_name
)
returns table
```

| Parameter | Type                        | Description                                 |
|-----------|-----------------------------|---------------------------------------------|
| `@name`   | `$(SchemaName).object_name` | Column, table, or default constraint name.  |

**Returns:** a table with one row per matching default constraint.

| Column                 | Type                        | Description                                      |
|------------------------|-----------------------------|--------------------------------------------------|
| `constraint_object_id` | `int`                       | Default constraint object id.                    |
| `constraint_name`      | `sysname`                   | Default constraint name.                         |
| `parent_object`        | `$(SchemaName).object_name` | Quoted `schema.table` name.                      |
| `parent_column`        | `sysname`                   | Parent column name.                              |
| `definition`           | `nvarchar(max)`             | Normalized default constraint definition.        |
| `options`              | `nvarchar(max)`             | JSON object with the boolean constraint flags.   |

`options` JSON properties: `ms_shipped`, `published`, `schema_published`,
`system_named`.

---

## Specification

`@name` accepts the same forms as `parse_constraint_name`:

| Input                  | Resolves to                |
|------------------------|----------------------------|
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
- Reads from `default_info(@name)`.
- `definition` is normalized via `_normalize_default_for_compare`.
- `options` is a JSON object with the four boolean flags: `ms_shipped`,
  `published`, `schema_published`, `system_named`.
- Returns no rows when `@name` is null/empty or no default constraint matches.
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
select * from m.default_summary(N'dbo.Users.Age');

select * from m.default_summary(N'dbo.Users');

select * from m.default_summary(N'DF_Users_Age');
```

---

## Alias: `def_summary`

```sql
create or alter function def_summary
(
    @name $(SchemaName).object_name
)
returns table
```

Table-valued wrapper that returns `select * from default_summary(@name)`. Same
parameters, result columns, behavior, and errors as `default_summary`.

---

## Related

- [`default_info`](default_info.md) — full default constraint metadata
- [`parse_constraint_name`](../parse/parse_constraint_name.md) — constraint name parser
- [`check_constraint_summary`](../check_constraint/check_constraint_summary.md) — summarized check constraint metadata
- [`create_default`](../../procedures/default/create_default.md) — create or converge a default constraint
