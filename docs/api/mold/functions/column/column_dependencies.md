# `column_dependencies`

Returns every dependency on a column: indexes, user-created statistics, foreign keys (on either side), computed columns, views, and other referencing modules.

---

## Signature

```sql
create or alter function column_dependencies
(
    @column $(SchemaName).object_name
)
returns table
```

| Parameter | Type                        | Description                     |
|-----------|-----------------------------|---------------------------------|
| `@column` | `$(SchemaName).object_name` | Column reference. See "Input formats". |

**Returns:** a table with one row per dependency.

| Column       | Type            | Description                                                                 |
|--------------|-----------------|-----------------------------------------------------------------------------|
| `object_id`  | `int`           | Object id of the index, constraint, statistics object, or referencing object. |
| `dependency` | `nvarchar(1000)`| Dependency name (may be schema-qualified).                                   |
| `type`       | `nvarchar(64)`  | Dependency type: `index`, `statistics`, `foreign key`, `computed column`, `view`, or `module`. |

### Dependency types

| `type`            | `dependency` / `object_id`                                                    |
|-------------------|-------------------------------------------------------------------------------|
| `index`           | Quoted index name / index `object_id`. Primary key and unique constraints are reported as `index` (the underlying index is what blocks `alter column`). Heaps and hypothetical indexes are excluded. |
| `statistics`      | Schema-qualified `table.stats` name / table `object_id`. User-created statistics only; auto-created statistics are excluded. |
| `foreign key`     | Quoted FK constraint name / FK `object_id`. Reported once per constraint (not the table name), for the column on either the child or parent side. |
| `computed column` | Schema-qualified `table.column` name / table `object_id`. Computed columns in the same table that reference this column. |
| `view`            | Schema-qualified view name / view `object_id`.                                |
| `module`          | Schema-qualified module name / module `object_id`. Stored procedures, scalar/inline/table-valued functions, and triggers. |

Alias: `col_deps` — thin wrapper over `column_dependencies` with the same parameters, columns, and behavior.

---

## Specification

`@column` accepts the same forms as `parse_column_name` / `parse_table_name`:

| Input                              | Resolves to                        |
|------------------------------------|------------------------------------|
| `'Table.Column'`                   | `dbo.Table.Column`                 |
| `'Schema.Table.Column'`            | `Schema.Table.Column`              |
| `'Db.Schema.Table.Column'`         | `Db.Schema.Table.Column`           |
| `'[sales].[My.Table].[My.Column]'` | `sales.[My.Table].[My.Column]`     |

---

## Behavior

- Current database only; cross-database queries are not supported. Temp tables are not supported.
- Returns no rows when the column or table does not exist.
- Primary key and unique constraints are reported as `index` because the underlying index is what blocks `alter column`.
- A column that participates in a foreign key is reported once per constraint, with the constraint name (not the table name), on both the child (referencing) and parent (referenced) side.
- Auto-created statistics are excluded; only user-created statistics are reported.
- Computed columns in the same table that reference the column are reported as `computed column`.
- Views (`type = 'view'`) and stored procedures, functions, and triggers (`type = 'module'`) are discovered from `sys.sql_expression_dependencies`. That catalog is authoritative for schema-bound objects and best-effort for non-schema-bound objects, so non-schema-bound dependencies may be missing or incomplete.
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
select * from m.column_dependencies(N'dbo.Users.Id');
select * from m.col_deps(N'sales.Products.Price');
```

---

## Related

- [`column_info`](column_info.md) — column metadata
- [`column_exists`](column_exists.md) — check whether a column exists
- [`column_filter`](column_filter.md) — filter columns by attributes
- [`drop_column`](../../procedures/column/drop_column.md) — drop a column
