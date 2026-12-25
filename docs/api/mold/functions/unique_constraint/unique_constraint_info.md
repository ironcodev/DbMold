# `unique_constraint_info`

Returns unique constraint information as a table when the given
table/column(s)/constraint name matches; otherwise returns no rows.

---

## Signature

```sql
create or alter function unique_constraint_info
(
    @name $(SchemaName).object_name
)
returns @result table
(
    constraint_name         sysname                     null,
    constraint_object_id    int                         null,
    parent_object_id        int                         null,
    parent_object           $(SchemaName).object_name   null,
    parent_columns          nvarchar(max)               null,
    [definition]            nvarchar(max)               null,
    create_date             datetime                    null,
    modify_date             datetime                    null,
    enforced                bit                         null,
    ms_shipped              bit                         null,
    published               bit                         null,
    schema_published        bit                         null,
    system_named            bit                         null,
    index_id                int                         null
)
```

Alias: `m.uc_info` — inline table-valued wrapper returning
`select * from unique_constraint_info(@name)` with the same return columns.

| Parameter | Type                        | Description                            |
|-----------|-----------------------------|----------------------------------------|
| `@name`   | `$(SchemaName).object_name` | Table, column(s), or constraint name.  |

**Returns:** a table with one row per matching unique constraint.

| Column                 | Type                        | Description                                            |
|------------------------|-----------------------------|--------------------------------------------------------|
| `constraint_name`      | `sysname`                   | Unique constraint name.                                |
| `constraint_object_id` | `int`                       | Unique constraint object id.                           |
| `parent_object_id`     | `int`                       | Parent table object id.                                |
| `parent_object`        | `$(SchemaName).object_name` | Quoted `schema.table` name.                            |
| `parent_columns`       | `nvarchar(max)`             | Key-ordinal-ordered, comma-separated column list.      |
| `definition`           | `nvarchar(max)`             | `parent_columns` with each column followed by `asc`/`desc`. |
| `create_date`          | `datetime`                  | Creation date.                                         |
| `modify_date`          | `datetime`                  | Last modification date.                                |
| `enforced`             | `bit`                       | `is_enforced`.                                         |
| `ms_shipped`           | `bit`                       | `is_ms_shipped`.                                       |
| `published`            | `bit`                       | `is_published`.                                        |
| `schema_published`     | `bit`                       | `is_schema_published`.                                 |
| `system_named`         | `bit`                       | `is_system_named`.                                     |
| `index_id`             | `int`                       | Backing unique index id.                               |

---

## Specification

`@name` accepts the same forms as `parse_object_name` (`'UQ'`),
`parse_table_name`, and `parse_column_names`:

| Input                                     | Resolves to                                      |
|-------------------------------------------|--------------------------------------------------|
| `'dbo.Users'`                             | `dbo.Users` (all unique constraints on table)    |
| `'dbo.Users.Email'`                       | single column `Email` on `dbo.Users`             |
| `'dbo.Users(Email desc, TenantId)'`       | column list with sort order on `dbo.Users`       |
| `'sales.Orders'`                          | `sales.Orders`                                   |
| `'db.sales.Orders'`                       | `db.sales.Orders`                                |
| `'[sales].[My.Table]'`                    | `sales.[My.Table]`                               |
| `'UQ_Users_Email'`                        | the named unique constraint                      |

- A **constraint name** returns that unique constraint.
- A **table name** returns all unique constraints on the table.
- A **column name** or **column list with sort order** returns unique
  constraints whose key columns match the supplied columns, key ordinal, and
  sort direction (default `asc`).

---

## Behavior

- Current database only; temp tables are not supported.
- Check is done against rows in `sys.key_constraints` (`type = 'uq'`) joined to
  `sys.index_columns` and `sys.columns`, excluding included columns
  (`is_included_column = 0`).
- Result resolution order: constraint name first (`parse_object_name` with
  `'UQ'`), then table name (`parse_table_name`, only when no column is given),
  then column list (`parse_column_names`).
- Column-list matching uses `key_ordinal` for order and
  `is_descending_key` for direction; an invalid sort marker causes no match.
- `parent_columns` joins column names with `','`; `definition` joins each
  `quotename(column) + ' ' + 'asc'/'desc'` with `','`.
- Returns no rows when `@name` is null/empty, the database does not match
  `db_name()`, the object does not exist, or no unique constraint matches.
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
select * from m.unique_constraint_info(N'dbo.Users');

select * from m.unique_constraint_info(N'dbo.Users.Email');

select * from m.unique_constraint_info(N'UQ_Users_Email');

select * from m.unique_constraint_info(N'dbo.Users(Email, TenantId desc)');

select * from m.uc_info(N'dbo.Users');
```

---

## Related

- [`unique_constraint_equals`](unique_constraint_equals.md) — compare two unique constraint definitions
- [`unique_constraint_exists`](unique_constraint_exists.md) — check whether a unique constraint exists
- [`create_unique_constraint`](create_unique_constraint.md) — create or converge a unique constraint
- [`drop_unique_constraint`](drop_unique_constraint.md) — drop a unique constraint
