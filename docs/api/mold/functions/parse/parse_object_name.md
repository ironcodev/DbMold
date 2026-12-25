# `parse_object_name`

Parses a string assuming it contains an object name, and returns its
database, schema, name, and resolved `object_id` as a single row.

---

## Signature

```sql
create or alter function parse_object_name
(
    @object_name $(SchemaName).object_name,
    @type        nvarchar(2)
)
returns table
```

| Parameter     | Type                         | Description                                              |
|---------------|------------------------------|----------------------------------------------------------|
| `@object_name`| `$(SchemaName).object_name`  | Object reference. See "Input formats".                   |
| `@type`       | `nvarchar(2)`                | Object type code forwarded to `object_id` (for example `'U'`, `'P'`, `'PK'`). |

**Returns:** a table with a single row (or no rows when `@object_name` is
null or empty).

| Column        | Type                        | Description                                            |
|---------------|-----------------------------|--------------------------------------------------------|
| `object_id`   | `int`                       | Resolved `object_id`, or `null` if not found.          |
| `db`          | `sysname`                   | Resolved database name.                                |
| `schema`      | `sysname`                   | Resolved schema name.                                  |
| `name`        | `sysname`                   | Object name segment (or last two segments joined).     |
| `quoted_name` | `$(SchemaName).object_name` | Fully quoted object reference from `quote_name`.       |

---

## Input formats

The input is split with `parsename` into up to four segments:

| Input                             | Resolves to                                              |
|-----------------------------------|----------------------------------------------------------|
| `'Suffix_Name'`                   | `{db_name()}.dbo.Suffix_Name`                            |
| `'Schema.Suffix_Name'`            | `{db_name()}.Schema.Suffix_Name`                         |
| `'Db.Schema.Suffix_Name'`         | `Db.Schema.Suffix_Name`                                  |
| `'A.B.C.D'`                       | db `A`, schema `B`, name `C.D`                           |
| `'[sales].[My.Object]'`           | `{db_name()}.sales.My.Object`                            |

### Default database and schema

- Missing database defaults via `_resolve_db`.
- Missing schema defaults via `_resolve_schema`.
- Intended for names of primary keys, foreign keys, indexes, constraints,
  procedures, functions, and similar objects. Not intended for tables and
  columns that can have more than two significant parts.

---

## Behavior

- Returns no rows when `@object_name` is null or empty.
- One-part input sets `name`; two-part sets `schema` and `name`; three-part
  sets `db`, `schema`, and `name`.
- Four-part input sets `db` to the first segment, `schema` to the second,
  and `name` to the third and fourth segments joined with `'.'`.
- `object_id` is resolved via `object_id(db, schema, name, @type)` and may
  be `null` when no matching object exists.
- `quoted_name` is produced by `quote_name(db, schema, name, null)`.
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
select * from m.parse_object_name(N'MyObject', N'P');

select * from m.parse_object_name(N'sales.MyObject', N'PK');

select * from m.parse_object_name(N'Db.sales.MyObject', N'U');

select * from m.parse_object_name(N'[sales].[My.Object]', N'U');
```

---

## Related

- [`parse_table_name`](parse_table_name.md) — parse a table reference
- [`parse_column_name`](parse_column_name.md) — parse a column reference
- [`object_id`](../other/object_id.md) — resolve an object id
- [`quote_name`](../other/quote_name.md) — quote a qualified name
- [`_resolve_db`](../_internals/_resolve_db.md) — resolve database name
- [`_resolve_schema`](../_internals/_resolve_schema.md) — resolve schema name
