# `_column_type`

Internal helper that formats the complete T-SQL type declaration for a column
from its raw type metadata: type name plus length, precision, scale, XML schema
collection details, or user-defined type qualification.

Underscore-prefixed and internal; it operates on scalar metadata arguments, not
a column reference. Use [`column_type`](../column/column_api.md) (alias
`col_type`) to read the formatted type of an existing column.

---

## Signature

```sql
create or alter function m._column_type
(
    @type_name                         sysname,
    @max_length                        int,
    @precision                         tinyint,
    @scale                             tinyint,
    @has_user_defined_type             bit,
    @type_schema_name                  sysname,
    @xml_schema_collection_id          int,
    @xml_schema_collection_name        sysname,
    @xml_schema_collection_schema_name sysname,
    @is_xml_document                   bit
)
returns nvarchar(517)
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `@type_name` | `sysname` | Canonical type name from `sys.types` (e.g. `'int'`, `'varchar'`). |
| `@max_length` | `int` | Raw `sys.columns.max_length` in bytes; `-1` means `(max)`. |
| `@precision` | `tinyint` | Column precision; used for `decimal` / `numeric` and `float`. |
| `@scale` | `tinyint` | Column scale; used for `decimal` / `numeric` and temporal types. |
| `@has_user_defined_type` | `bit` | 1 when the column uses a user-defined type. |
| `@type_schema_name` | `sysname` | Schema name of the user-defined type. |
| `@xml_schema_collection_id` | `int` | XML schema collection id; `null` means untyped `xml`. |
| `@xml_schema_collection_name` | `sysname` | XML schema collection name. |
| `@xml_schema_collection_schema_name` | `sysname` | Schema name of the XML schema collection. |
| `@is_xml_document` | `bit` | 1 for `DOCUMENT`, otherwise `CONTENT`. |

**Returns:** `nvarchar(517)` — the formatted type declaration, or `null` when
`@type_name` is `null`.

---

## Specification

Input formats described by the object header (the function itself takes
metadata, not a column reference):

- `'Table.Column'`
- `'Schema.Table.Column'`
- `'Db.Schema.Table.Column'`
- `'[sales].[My.Table].[My.Column]'`

Temp tables are not supported.

---

## Behavior

- If `@type_name is null`, returns `null`.
- If `@has_user_defined_type = 1`, returns
  `quotename(@type_schema_name) + N'.' + quotename(@type_name)`.
- If `@type_name = N'xml'`:
  - when `@xml_schema_collection_id is null`, returns `N'xml'`;
  - otherwise returns `xml(DOCUMENT|CONTENT <quotename(collection_schema)>. <quotename(collection_name)>)`,
    choosing `DOCUMENT` when `@is_xml_document = 1`, else `CONTENT`.
- If `@type_name` is in (`char`, `varchar`, `nchar`, `nvarchar`, `binary`,
  `varbinary`), returns the type name plus `(max)` when `@max_length = -1`, or
  `(<max_length>)` otherwise.
- If `@type_name` is in (`decimal`, `numeric`), returns
  `<type>(<precision>,<scale>)`.
- If `@type_name` is in (`time`, `datetime2`, `datetimeoffset`, `float`), returns
  `<type>(<n>)` where `n` is `@precision` for `float` and `@scale` for the
  temporal types.
- Any other type returns `@type_name` unchanged.

---

## Convergence

Pure scalar function. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m._column_type(N'varchar',  100, 0, 0, 0, null, null, null, null, 0);
-- 'varchar(100)'

select m._column_type(N'decimal',  9,   10, 2, 0, null, null, null, null, 0);
-- 'decimal(10,2)'

select m._column_type(N'nvarchar', -1,  0, 0, 0, null, null, null, null, 0);
-- 'nvarchar(max)'

select m._column_type(N'time',     5,   0, 4, 0, null, null, null, null, 0);
-- 'time(4)'

select m._column_type(N'xml',      -1,  0, 0, 0, null, null, N'MyCollection', N'dbo', 1);
-- 'xml(DOCUMENT [dbo].[MyCollection])'

select m._column_type(NULL,         0,   0, 0, 0, null, null, null, null, 0);
-- null
```

---

## Related

- [`_column_type_change`](_column_type_change.md) - classify a proposed type change
- [`column_type`](../column/column_api.md) - formatted type of an existing column
- [`column_info`](../column/column_info.md) - detailed column metadata
