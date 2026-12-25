# `set_column_description`

Sets the `MS_Description` extended property on a column. Adds the property when absent, updates it when present.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure set_column_description
    @name        object_name,
    @description nvarchar(4000)
```

| Parameter      | Type             | Description                              |
|----------------|------------------|------------------------------------------|
| `@name`        | `object_name`    | Full column reference.                   |
| `@description` | `nvarchar(4000)` | Description text to store.               |

**Returns:** nothing (no result set). Prints a summary line on success.

On error, the procedure `throw`s instead.

---

## Specification

`@name` accepts `Table.Column`, `Schema.Table.Column`,
`Db.Schema.Table.Column`, or `[sales].[My.Table].[My.Column]`.

---

## Behavior

- Parses `@name` via `parse_column_name`; a missing schema, table, or column
  raises error `50000`.
- Adds the `MS_Description` extended property when the column has none.
- Updates the `MS_Description` extended property when the column already has one.
- Prints `schema.table.column : description added` or
  `schema.table.column : description updated`.

> Temp tables are not supported.

---

## Errors

On error, no row is returned; the procedure `throw`s with one of these states:

| State | Meaning |
|-------|---------|
| `50000` | Column not found (invalid `@name` reference) |

---

## Examples

### Set a column description

```sql
exec m.set_column_description
    @name = N'sales.Products.Price',
    @description = N'Unit selling price, excluding tax.';
```

### Update an existing description

```sql
exec m.set_column_description
    @name = N'sales.Products.Price',
    @description = N'Unit selling price, excluding tax and shipping.';
```

---

## Convergence

Convergent. Re-running with the same description is safe: the property is
updated to the same value and produces no side effects beyond the update.

---

## Related

- [`create_column`](create_column.md) — create or sync a column
- [`column_exists`](column_exists.md) — check a column