# `column_filter`

Filters columns of a table based on JSON criteria. Returns the same columns as `column_info`.

---

## Signature

```sql
create or alter function column_filter
(
    @name   $(SchemaName).object_name,
    @filter varchar(200)
)
returns table
```

| Parameter | Type                     | Description                     |
|-----------|--------------------------|---------------------------------|
| `@name`   | `$(SchemaName).object_name` | Table name.                  |
| `@filter` | `varchar(200)`           | JSON filter criteria. See "Filter format". |

**Returns:** a table with the same columns as `column_info`, one row per matching column.

Alias: `col_filter` — thin wrapper over `column_filter` with the same parameters, columns, and behavior.

---

## Specification

`@name` accepts the same table-name forms as `parse_table_name`:

| Input                              | Resolves to                        |
|------------------------------------|------------------------------------|
| `'Table'`                          | `dbo.Table`                        |
| `'Schema.Table'`                   | `Schema.Table`                     |
| `'Db.Schema.Table'`                | `Db.Schema.Table`                  |
| `'[sales].[My.Table]'`             | `sales.[My.Table]`                 |

### Filter format

`@filter` is a JSON object; omitted or `null` keys are ignored:

```json
{
    "computed":  true,
    "sparse":    null,
    "xml":       false,
    "identity":  null,
    "rowguid":   null,
    "persisted": null,
    "filestream": null,
    "type":      "decimal(10,3)"
}
```

| JSON key     | Matched `column_info` column | Type          | Description                                   |
|--------------|------------------------------|---------------|-----------------------------------------------|
| `computed`   | `is_computed`                | `bit`         | Match computed column flag.                    |
| `sparse`     | `is_sparse`                  | `bit`         | Match sparse column flag.                      |
| `xml`        | `is_xml`                     | `bit`         | Match xml system type flag.                    |
| `identity`   | `is_identity`                | `bit`         | Match identity flag.                           |
| `rowguid`    | `is_rowguidcol`              | `bit`         | Match `rowguidcol` flag.                       |
| `persisted`  | `is_persisted`               | `bit`         | Match persisted computed column flag.          |
| `filestream` | `is_filestream`              | `bit`         | Match filestream flag.                         |
| `type`       | `type`                       | `nvarchar(517)` | Match formatted column type declaration.     |

---

## Behavior

- Current database only; cross-database queries are not supported. Temp tables are not supported.
- A `null` or empty/whitespace `@filter` applies no filtering and returns all columns of the table.
- Filter keys are combined using `AND`.
- A key that is `null` or absent imposes no restriction on that attribute.
- Boolean keys match the corresponding `column_info` bit flag exactly.
- `type` matches when the column's formatted type equals the filter value or contains it (substring `like` match), so e.g. `"decimal"` matches `decimal(10,3)`.
- Returns no rows when the table does not exist.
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
select * from m.column_filter(N'products', '{"sparse": true}');
select * from m.column_filter(N'products', '{"xml": true}');
select * from m.column_filter(N'products', '{"type": "decimal(10,3)"}');
select * from m.col_filter(N'sales.Products', '{"identity": true, "computed": false}');
select * from m.column_filter(N'dbo.Products', null);
```

---

## Related

- [`column_info`](column_info.md) — detailed column metadata
- [`column_dependencies`](column_dependencies.md) — dependencies on a column
- [`column_api`](column_api.md) — scalar column property functions
- [`column_exists`](column_exists.md) — check whether a column exists
