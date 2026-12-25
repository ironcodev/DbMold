# `column_info`

Returns one row per column with detailed information, or an empty result set
if the specified column or table does not exist.

---

## Signature

```sql
create or alter function column_info
(
    @column $(SchemaName).object_name
)
returns table
```

| Parameter | Type                        | Description                     |
|-----------|-----------------------------|---------------------------------|
| `@column` | `$(SchemaName).object_name` | Column reference. See "Input formats". |

**Returns:** a table with one row per matching column.

| Column                              | Type            | Description                                              |
|-------------------------------------|-----------------|----------------------------------------------------------|
| `object_id`                         | `int`           | Parent table object id.                                  |
| `db`                                | `sysname`       | Database name.                                           |
| `schema_name`                       | `sysname`       | Parent schema name.                                      |
| `table_name`                        | `sysname`       | Parent table name.                                       |
| `original_column_name`              | `sysname`       | Column name from the input reference.                    |
| `column_name`                       | `sysname`       | Column name.                                             |
| `column_id`                         | `int`           | Column id.                                               |
| `type`                              | `nvarchar(max)` | Formatted T-SQL type declaration.                        |
| `type_name`                         | `sysname`       | System or user-defined type name.                        |
| `type_schema_id`                    | `int`           | Type schema id.                                          |
| `type_schema_name`                  | `sysname`       | Type schema name.                                        |
| `user_type_id`                      | `int`           | User type id.                                            |
| `system_type_id`                    | `int`           | System type id.                                          |
| `has_user_defined_type`             | `bit`           | Whether the type is user-defined.                        |
| `has_assembly_type`                 | `bit`           | Whether the type is a CLR/assembly type.                 |
| `max_length`                        | `int`           | Raw `sys.columns.max_length` in bytes; `-1` = max.       |
| `length`                            | `int`           | Character or byte length; `-1` = max.                    |
| `precision`                         | `int`           | Numeric precision.                                       |
| `scale`                             | `int`           | Numeric scale.                                           |
| `collation_name`                    | `sysname`       | Collation name.                                          |
| `is_nullable`                       | `bit`           | Nullable flag.                                           |
| `is_identity`                       | `bit`           | Identity flag.                                           |
| `is_computed`                       | `bit`           | Computed column flag.                                    |
| `is_persisted`                      | `bit`           | Persisted computed column flag.                          |
| `is_sparse`                         | `bit`           | Sparse column flag.                                      |
| `is_filestream`                     | `bit`           | Filestream flag.                                         |
| `is_xml`                            | `bit`           | 1 for the xml system type.                               |
| `is_xml_document`                   | `bit`           | XML document flag.                                       |
| `xml_schema_collection_id`          | `int`           | XML schema collection id.                                |
| `xml_schema_collection_name`        | `sysname`       | XML schema collection name.                              |
| `xml_schema_collection_schema_id`   | `int`           | XML schema collection schema id.                         |
| `xml_schema_collection_schema_name` | `sysname`       | XML schema collection schema name.                       |
| `is_rowguidcol`                     | `bit`           | Rowguidcol flag.                                         |
| `default_value`                     | `nvarchar(max)` | Normalized default expression.                           |
| `default_name`                      | `sysname`       | Default constraint name.                                 |
| `computed_definition`               | `nvarchar(max)` | Computed column expression.                              |
| `column_description`                | `nvarchar(max)` | `MS_Description` extended property value.                |
| `parent_column`                     | `nvarchar(max)` | Fully qualified referenced column(s) for outgoing FKs.   |
| `is_primary_key`                    | `bit`           | 1 when the column is part of the primary key.            |
| `primary_key_constraint`            | `sysname`       | Primary key constraint name.                             |

---

## Specification

`@column` accepts the same forms as `parse_column_name` / `parse_table_name`:

| Input                            | Resolves to                        |
|----------------------------------|------------------------------------|
| `'Table.Column'`                 | `dbo.Table.Column`                 |
| `'Schema.Table.Column'`          | `Schema.Table.Column`              |
| `'Db.Schema.Table.Column'`       | `Db.Schema.Table.Column`           |
| `'[sales].[My.Table].[My.Column]'` | `sales.[My.Table].[My.Column]`   |

If a two-part table name is given instead of a column reference, all columns
of that table are returned.

---

## Behavior

- Current database only; cross-database queries are not supported.
- Returns no rows when the column or table does not exist.
- `max_length` is the raw `sys.columns` value in bytes; `-1` means `(max)`.
- `length` is the character count for `nchar`/`nvarchar`, the byte count for
  `char`/`varchar`/`binary`/`varbinary`, and `-1` for `(max)`. It is determined
  from `system_type_id`, so UDTs based on those types are handled correctly.
- `is_xml` is 1 for the xml system type; `is_xml_document` is the separate flag
  from `sys.columns`.
- `default_value` is normalized via `_normalize_default`; `default_name` is the
  raw constraint name.
- `parent_column` lists the distinct, fully qualified referenced columns when
  the column participates in an outgoing foreign key; null otherwise. For
  composite FKs, each child column maps to its corresponding referenced column.
- `parent_column` is populated only for the child (referencing) side of an FK.
- `is_primary_key` is 1 when the column is part of the primary key;
  `primary_key_constraint` is the PK constraint name.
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
select * from m.column_info(N'dbo.Users.Age');

select * from m.column_info(N'sales.Products');
```

---

## Related

- [`table_info`](table_info.md) — table metadata
- [`column_exists`](column_exists.md) — check whether a column exists
- [`parse_column_name`](parse_column_name.md) — column name parser