# `column_xml_info`

Returns a single row with XML metadata for a column, or an empty result set if
the specified column or table does not exist. `col_xml_info` is an alias.

---

## Signature

```sql
create or alter function column_xml_info
(
    @column $(SchemaName).object_name
)
returns table
```

Alias:

```sql
create or alter function col_xml_info
(
    @column $(SchemaName).object_name
)
returns table
```

| Parameter | Type                        | Description                                  |
|-----------|-----------------------------|----------------------------------------------|
| `@column` | `$(SchemaName).object_name` | Column reference. See "Input formats".       |

**Returns:** a table with one row per matching column, or no rows.

| Column                              | Type      | Description                                              |
|-------------------------------------|-----------|----------------------------------------------------------|
| `is_xml`                            | `bit`     | 1 for the xml system type.                               |
| `is_xml_document`                   | `bit`     | XML document flag.                                       |
| `xml_schema_collection_id`          | `int`     | XML schema collection id.                                |
| `xml_schema_collection_name`        | `sysname` | XML schema collection name.                              |
| `xml_schema_collection_schema_id`   | `int`     | XML schema collection schema id.                         |
| `xml_schema_collection_schema_name` | `sysname` | XML schema collection schema name.                       |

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

- Selects from `$(SchemaName).column_info(@column)`; does not support temp tables.
- Returns no rows when the column or table does not exist.
- Returns the XML metadata columns for any column; for non-XML columns
  `is_xml` is 0 and the schema collection columns reflect the stored column
  metadata (typically `null`/0).
- `is_xml` is 1 for the xml system type; `is_xml_document` is the separate flag.
- `col_xml_info` is a thin wrapper selecting `*` from `column_xml_info`; all
  behavior and errors are those of `column_xml_info`.
- Current database only; cross-database queries are not supported.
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
select * from m.column_xml_info(N'dbo.Docs.Payload');

select * from m.col_xml_info(N'dbo.Users.Name');
```

---

## Related

- [`column_info`](column_info.md) — full column metadata
- [`column_type_info`](column_type_info.md) — type metadata for a column
- [`is_xml`](column_api.md) — scalar xml-type predicate
