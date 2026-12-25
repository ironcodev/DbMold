# `create_default`

Creates or syncs a DEFAULT constraint on a column. Idempotent: re-running with the same value is a no-op.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure create_default
    @column object_name,
    @value  nvarchar(max),
    @name   sysname = null
```

| Parameter | Type          | Description                                                                 |
|-----------|---------------|-----------------------------------------------------------------------------|
| `@column` | `object_name` | Column reference (`Table.Column`, `Schema.Table.Column`, `Db.Schema.Table.Column`, `[sales].[My.Table].[Col]`). |
| `@value`  | `nvarchar(max)` | SQL expression for the default (e.g. `'0'`, `N''hello''`, `'getdate()'`). Inserted verbatim; the caller is responsible for quoting strings. |
| `@name`   | `sysname`     | Optional constraint name. Defaults to `DF_<table>_<column>`.                 |

**Returns:** nothing (no result set). Prints a summary line on success.

On error, the procedure raises `raiserror` severity 16.

---

## Specification

```json
{
  "column": "sales.Products.Price",
  "value":  "0",
  "name":   "DF_Products_Price"
}
```

| Property | Type    | Required | Default | Description                                      |
|----------|---------|----------|---------|--------------------------------------------------|
| `column` | string  | yes      | —       | Full column reference.                           |
| `value`  | string  | yes      | —       | SQL expression for the default.                  |
| `name`   | string  | no       | `DF_<table>_<column>` | Constraint name.                  |

`column` accepts `Table.Column`, `Schema.Table.Column`,
`Db.Schema.Table.Column`, or `[sales].[My.Table].[My.Column]`.

---

## Behavior

- If the column already has a default with the same (normalized) value, this is
  a no-op.
- If the column has a default with a different value, the old constraint is
  dropped and a new one is created.
- If the column has no default, a new constraint is created.
- If the table or column does not exist, an error is raised.
- Prints a summary line on each action: no-op, drop, or create.

---

## Errors

On error, no row is returned; the procedure raises `raiserror` with severity 16:

| Error | Meaning |
|-------|---------|
| `@column is required` | `@column` is null or empty |
| `@value is required` | `@value` is null |
| `invalid column reference` | `@column` could not be parsed |
| `table does not exist` | Target table does not exist |
| `column does not exist` | Target column does not exist on the table |

---

## Examples

### Set a default of `0`

```sql
exec m.create_default
    @column = N'sales.Products.Price',
    @value  = N'0';
```

### Set a named default for a string column

```sql
exec m.create_default
    @column = N'sales.Products.Code',
    @value  = N'''x''',
    @name   = N'DF_Products_Code';
```

### Change an existing default

```sql
exec m.create_default
    @column = N'sales.Products.Price',
    @value  = N'1';
```

---

## Convergence

Convergent. Re-running with the same value is a no-op; re-running with a
different value drops the old constraint and creates a new one. Re-running the
same call is safe.

---

## Related

- [`create_column`](create_column.md) — create or sync a column
- [`default_exists`](default_exists.md) — check a default constraint
- [`drop_default`](drop_default.md) — drop a default constraint