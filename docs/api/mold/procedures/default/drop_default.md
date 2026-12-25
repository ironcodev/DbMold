# `drop_default`

Drops the `DEFAULT` constraint on a column from a JSON specification.
Idempotent: a missing column, table, or default is a silent no-op.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure drop_default
    @spec nvarchar(max)
```

| Parameter | Type             | Description                              |
|-----------|------------------|------------------------------------------|
| `@spec`   | `nvarchar(max)`  | JSON specification. See "Specification". |

**Returns:** one row — `status`, `detail`.

| Column   | Type            | Description                                       |
|----------|-----------------|---------------------------------------------------|
| `status` | `nvarchar(20)`  | `DROPPED` · `NO CHANGE` · `DRY RUN`               |
| `detail` | `nvarchar(max)` | Human summary, or the SQL for a dry run.          |

On error, no row is returned; the procedure `throw`s instead.

---

## Specification

```json
{
  "name":    "sales.Products.Price",
  "dryRun":  false,
  "timeout": 10000
}
```

| Property  | Type    | Required | Default | Description                     |
|-----------|---------|----------|---------|---------------------------------|
| `name`    | string  | yes      | —       | Full column reference.          |
| `dryRun`  | boolean | no       | `false` | Generate SQL without executing it. |
| `timeout` | integer | no       | `10000` | App-lock timeout in ms.         |

`name` accepts `Table.Column`, `Schema.Table.Column`,
`Db.Schema.Table.Column`, or `[sales].[My.Table].[My.Column]`.

---

## Behavior

- A missing column (or missing table) is a silent `NO CHANGE` — no error.
- A column without a default constraint is a silent `NO CHANGE` — no error.
- When a default constraint exists, it is dropped.
- Owns a transaction and an application lock on the table.

> The default value is not consulted; `drop_default` removes the constraint
> whatever its definition. To add or sync a default instead, use
> [`create_default`](create_default.md).

---

## Examples

### Drop a default

```sql
exec m.drop_default @spec = N'{
  "name": "sales.Products.Price"
}';
```

### Preview the SQL without dropping

```sql
exec m.drop_default @spec = N'{
  "name": "sales.Products.Price",
  "dryRun": true
}';
```

---

## Errors

On error, no row is returned; the procedure `throw`s with one of these states:

| State | Meaning |
|-------|---------|
| `50000` | Invalid `@spec` (missing/invalid `name`, cross-database reference) |
| `50003` | Could not acquire app lock within timeout |
| `50020` | Caller transaction is not committable |

## Convergence

Convergent. Dropping an already-missing default is a no-op; re-running is safe.

---

## Related

- [`create_default`](create_default.md) — create or sync a default
- [`drop_column`](drop_column.md) — drop a column (and its default)
- [`default_exists`](default_exists.md) — check a column's default
