# `column_api`

Scalar column property functions that wrap `column_info` to make it easy to
check or read a single property of a column.

Every function takes one `@column` argument and returns a scalar value. When the
column does not exist, most functions return `null`; the two existence-style
predicates `is_foreign_key` and `is_user_defined_type` return `0`.

---

## Signature

All functions share this shape (the return type varies per function):

```sql
create or alter function <function_name>
(
    @column $(SchemaName).object_name
)
returns <type>
```

| Parameter | Type                        | Description                                  |
|-----------|-----------------------------|----------------------------------------------|
| `@column` | `$(SchemaName).object_name` | Column reference. See "Input formats".       |

**Returns:** a scalar property value; the return type and missing-column result
depend on the function (see "Functions").

### Functions

| Function               | Alias            | Returns           | Description                                                          | Missing column |
|------------------------|------------------|-------------------|----------------------------------------------------------------------|----------------|
| `is_nullable`          | -                | `bit`             | 1 if the column is nullable.                                         | `null`         |
| `is_identity`          | -                | `bit`             | 1 if the column is an identity column.                               | `null`         |
| `is_sparse`            | -                | `bit`             | 1 if the column is sparse.                                           | `null`         |
| `is_computed`          | -                | `bit`             | 1 if the column is computed.                                         | `null`         |
| `is_filestream`        | -                | `bit`             | 1 if the column has the FILESTREAM attribute.                        | `null`         |
| `is_xml`               | -                | `bit`             | 1 if the column is of the `xml` system type.                         | `null`         |
| `is_persisted`         | -                | `bit`             | 1 if the column is a persisted computed column.                      | `null`         |
| `is_rowguidcol`        | -                | `bit`             | 1 if the column is the `rowguidcol`.                                 | `null`         |
| `column_type`          | `col_type`       | `nvarchar(517)`   | Formatted T-SQL type declaration of the column.                      | `null`         |
| `column_typename`      | `col_typename`   | `sysname`         | System or user-defined type name of the column.                      | `null`         |
| `column_collation`     | `col_collation`  | `sysname`         | Collation name of the column.                                        | `null`         |
| `column_desc`          | `col_desc`       | `nvarchar(max)`   | `MS_Description` extended property value of the column.              | `null`         |
| `column_default`       | `col_def`        | `nvarchar(max)`   | Normalized default expression of the column.                         | `null`         |
| `column_scale`         | `col_scale`      | `tinyint`         | Numeric scale of the column.                                         | `null`         |
| `column_precision`     | `col_precision`  | `tinyint`         | Numeric precision of the column.                                     | `null`         |
| `column_formula`       | `col_formula`    | `nvarchar(max)`   | Normalized computed column definition; `null` when not computed.     | `null`         |
| `is_primary_key`       | `is_pk`          | `bit`             | 1 if the column participates in the primary key.                     | `null`         |
| `is_foreign_key`       | `is_fk`          | `bit`             | 1 if the column participates in an outgoing foreign key.             | `0`            |
| `column_parent`        | `col_parent`     | `nvarchar(max)`   | Fully qualified parent column(s) for outgoing FKs, else `null`.      | `null`         |
| `column_default_name`  | `col_def_name`   | `sysname`         | Default constraint name of the column.                               | `null`         |
| `column_fk_name`       | `col_fk_name`    | `nvarchar(max)`   | Foreign key constraint name(s) on the child side of an FK.           | `null`         |
| `column_pk_name`       | `col_pk_name`    | `sysname`         | Primary key constraint name on the column.                           | `null`         |
| `column_max_length`    | `col_max_length` | `int`             | Raw `sys.columns.max_length` in bytes; `-1` means `(max)`.           | `null`         |
| `column_length`        | `col_length`     | `int`             | Logical length of the column.                                        | `null`         |
| `is_user_defined_type` | `is_udt`         | `bit`             | 1 if the column uses a user-defined type.                            | `0`            |

### Aliases

Alias functions are thin wrappers; all behavior and errors are those of their
target function.

| Alias           | Target                 |
|-----------------|------------------------|
| `col_type`      | `column_type`          |
| `col_typename`  | `column_typename`      |
| `col_collation` | `column_collation`     |
| `col_desc`      | `column_desc`          |
| `col_def`       | `column_default`       |
| `col_scale`     | `column_scale`         |
| `col_precision` | `column_precision`     |
| `col_formula`   | `column_formula`       |
| `is_pk`         | `is_primary_key`       |
| `is_fk`         | `is_foreign_key`       |
| `col_parent`    | `column_parent`        |
| `col_def_name`  | `column_default_name`  |
| `col_fk_name`   | `column_fk_name`       |
| `col_pk_name`   | `column_pk_name`       |
| `col_max_length`| `column_max_length`    |
| `col_length`    | `column_length`        |
| `is_udt`        | `is_user_defined_type` |

---

## Specification

`@column` accepts the same forms as `parse_column_name` / `parse_table_name`:

| Input                              | Resolves to                          |
|------------------------------------|--------------------------------------|
| `'Table.Column'`                   | `dbo.Table.Column`                   |
| `'Schema.Table.Column'`            | `Schema.Table.Column`                |
| `'Db.Schema.Table.Column'`         | `Db.Schema.Table.Column`             |
| `'[sales].[My.Table].[My.Column]'` | `sales.[My.Table].[My.Column]`       |

---

## Behavior

- Every function is a scalar wrapper over `column_info`; they expect a single
  column reference.
- `column_default` returns the normalized default expression (via
  `_normalize_default_for_compare`), not the raw `sys.default_constraints`
  definition.
- `column_formula` returns the normalized computed definition (via
  `_normalize_computed_definition_for_compare`); it is `null` when the column is
  not computed.
- `is_foreign_key` returns 1 when the column participates in an outgoing FK or
  appears in `foreign_key_info(@column, 'out')`; otherwise 0. A missing column
  returns 0.
- `column_parent` returns the fully qualified parent column(s) for outgoing FKs.
  If the column participates in more than one FK, the names are returned as a
  comma-separated list. Composite FK columns map to their corresponding
  referenced columns. It is `null` when the column is not the child side of any
  FK.
- `column_fk_name` returns the FK constraint name(s) on the child side as a
  comma-separated list (alphabetical order when more than one). It is `null`
  when the column is not the child side of any FK. Use `column_foreign_keys`
  when you need every FK row and constraint name.
- `column_pk_name` returns the PK constraint name, or `null` when the column is
  not part of the primary key.
- `column_max_length` returns the raw `sys.columns.max_length` value in bytes;
  `-1` means `(max)`.
- `column_length` returns the logical length:
  - byte count for `char` / `varchar` / `binary` / `varbinary`,
  - character count for `nchar` / `nvarchar`,
  - `-1` for `(max)`, `text`, `ntext`, `xml`, `image`,
  - `0` for non-string types such as `int`.
- `is_user_defined_type` returns 1 when `column_info.has_user_defined_type = 1`;
  otherwise 0 (including when the column does not exist).
- All functions are current-database only; cross-database references are not
  supported.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The functions do not `throw`.

---

## Examples

```sql
select m.is_nullable(N'dbo.Users.Age');
select m.is_identity(N'dbo.Users.Id');
select m.column_type(N'dbo.Users.Age');
select m.col_type(N'dbo.Users.Age');
select m.column_default(N'dbo.Users.CreatedAt');
select m.column_parent(N'dbo.Orders.UserId');
select m.column_fk_name(N'dbo.Orders.UserId');
select m.column_length(N'dbo.Users.Name');
```

---

## Related

- [`column_info`](column_info.md) - detailed column metadata
- [`column_exists`](column_exists.md) - check whether a column exists
- [`create_column`](../../procedures/column/create_column.md) - create or sync a column
