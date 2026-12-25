# `table_api`

Table-level convenience functions and table-valued wrappers that summarize the
columns, presence flags, and foreign keys of a table.

Every function takes a table reference as `@table`; scalar predicates return a
`bit`, and the table-valued wrappers return the same rows and columns as the
function they wrap. Read-only: none of these functions change the schema.

---

## Signature

All functions accept `@table $(SchemaName).object_name`; the scalar flags take
only `@table`, while `has_col_type` and `table_foreign_keys` add one argument:

```sql
create or alter function <function_name>
(
    @table $(SchemaName).object_name
    -- has_col_type:       , @type nvarchar(517)
    -- table_foreign_keys: , @dir  varchar(8)
)
returns <type>
```

| Parameter | Type                        | Description                                        |
|-----------|-----------------------------|----------------------------------------------------|
| `@table`  | `$(SchemaName).object_name` | Table reference. See "Specification".              |
| `@type`   | `nvarchar(517)`             | Column type to test (`has_col_type` only).         |
| `@dir`    | `varchar(8)`                | Foreign-key direction, passed to `column_foreign_keys` (`table_foreign_keys` only). |

**Returns:** `bit` for the scalar flags; `table` for `table_summary`,
`table_foreign_keys`, and `table_fks`.

### Functions

| Function                  | Alias           | Returns | Description                                                                 |
|---------------------------|-----------------|---------|-----------------------------------------------------------------------------|
| `has_primary_key`         | `has_pk`        | `bit`   | 1 when any column of the table is part of the primary key, else 0.          |
| `has_identity`            | -               | `bit`   | 1 when the table has an identity column (`col_filter` `identity` filter).   |
| `has_filestream`          | -               | `bit`   | 1 when the table has a FILESTREAM column (`col_filter` `filestream` filter). |
| `has_xml`                 | -               | `bit`   | 1 when the table has an `xml` column (`col_filter` `xml` filter).           |
| `has_sparse`              | -               | `bit`   | 1 when the table has a sparse column (`col_filter` `sparse` filter).        |
| `has_persisted`           | -               | `bit`   | 1 when the table has a persisted computed column (`col_filter` `persisted` filter). |
| `has_rowguid`             | -               | `bit`   | 1 when the table has a `rowguidcol` column (`col_filter` `rowguid` filter). |
| `has_col_type`            | -               | `bit`   | 1 when the table has a column matching `@type` (`col_filter` `type` filter). |
| `has_user_defined_type`   | `has_udt`       | `bit`   | 1 when any column of the table has `has_user_defined_type = 1`, else 0.     |
| `table_summary`           | -               | `table` | Same rows and columns as `column_summary(@table)`.                          |
| `table_foreign_keys`      | `table_fks`     | `table` | Same rows and columns as `column_foreign_keys(@table, @dir)`.               |

### Aliases

Alias functions are thin wrappers; all behavior and errors are those of their
target function.

| Alias       | Target               |
|-------------|----------------------|
| `has_pk`    | `has_primary_key`    |
| `has_udt`   | `has_user_defined_type` |
| `table_fks` | `table_foreign_keys` |

---

## Specification

`@table` accepts the same forms as `parse_table_name` / `parse_column_name`:

| Input                              | Resolves to                          |
|------------------------------------|--------------------------------------|
| `'Table'`                          | `dbo.Table`                          |
| `'Schema.Table'`                   | `Schema.Table`                       |
| `'Db.Schema.Table'`                | `Db.Schema.Table`                    |
| `'[sales].[My.Table]'`             | `sales.[My.Table]`                   |

---

## Behavior

- `has_primary_key` scans `column_info(@table)` for a row with
  `is_primary_key = 1`; it returns 1 when one exists, otherwise 0. A missing
  table or a table without a primary key returns 0.
- `has_identity`, `has_filestream`, `has_xml`, `has_sparse`, `has_persisted`,
  and `has_rowguid` each delegate to `col_filter(@table, <filter>)` with a
  single-property JSON filter: `{ "identity": true }`, `{ "filestream": true }`,
  `{ "xml": true }`, `{ "sparse": true }`, `{ "persisted": true }`, and
  `{ "rowguid": true }` respectively.
- `has_col_type` delegates to `col_filter` with `{ "type": <@type> }`. The value
  is interpolated as `isnull(@type, 'null')`, so a `null` `@type` produces
  `{ "type": null }`.
- `has_user_defined_type` scans `column_info(@table)` for a row with
  `has_user_defined_type = 1`; it returns 1 when one exists, otherwise 0.
- `table_summary` is a pass-through over `column_summary(@table)`; its result
  columns and missing-table behavior are those of `column_summary`.
- `table_foreign_keys` is a pass-through over `column_foreign_keys(@table, @dir)`;
  `@dir` is forwarded unchanged, and its rows, columns, and errors are those of
  `column_foreign_keys`.
- These functions do not parse or normalize `@table` themselves; resolution and
  current-database semantics come from the wrapped function (`column_info`,
  `col_filter`, `column_summary`, or `column_foreign_keys`).

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

No explicit `throw`. Errors, if any, are those raised by the wrapped function
when resolving the table reference.

---

## Examples

```sql
select m.has_primary_key(N'dbo.Orders');
select m.has_pk(N'sales.Products');
select m.has_identity(N'dbo.Orders');
select m.has_filestream(N'dbo.Documents');
select m.has_xml(N'dbo.Orders');
select m.has_sparse(N'dbo.Orders');
select m.has_persisted(N'dbo.Orders');
select m.has_rowguid(N'dbo.Orders');
select m.has_col_type(N'dbo.Orders', N'nvarchar(50)');
select m.has_user_defined_type(N'dbo.Orders');
select m.has_udt(N'dbo.Orders');
select * from m.table_summary(N'dbo.Orders');
select * from m.table_foreign_keys(N'dbo.Orders', 'out');
select * from m.table_fks(N'dbo.Orders', 'out');
```

---

## Related

- [`column_info`](../column/column_info.md) - detailed column metadata used by `has_primary_key` and `has_user_defined_type`
- [`col_filter`](../column/column_filter.md) - column filtering used by the `has_*` predicates
- [`column_summary`](../column/column_summary.md) - column summary returned by `table_summary`
- [`column_foreign_keys`](../column/column_foreign_keys.md) - foreign-key rows returned by `table_foreign_keys`
- [`table_primary_key`](table_primary_key.md) - primary-key metadata and summary
- [`table_exists`](table_exists.md) - check whether a table exists
