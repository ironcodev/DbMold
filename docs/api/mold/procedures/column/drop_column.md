# `drop_column`

Drops a column (and, as needed, its default and foreign keys) from a JSON
specification. Idempotent: a missing column is a silent no-op.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure drop_column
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
  "name":     "sales.Products.OldPrice",
  "dropFk":   true,
  "dropData": false,
  "dryRun":   false,
  "timeout":  10000
}
```

| Property   | Type    | Required | Default | Description                                        |
|------------|---------|----------|---------|----------------------------------------------------|
| `name`     | string  | yes      | —       | Full column reference.                             |
| `dropFk`   | boolean | no       | `true`  | Drop foreign keys (incoming and outgoing).         |
| `dropData` | boolean | no       | `false` | Allow dropping a column that contains non-null data. |
| `dryRun`   | boolean | no       | `false` | Generate SQL without executing it.                 |
| `timeout`  | integer | no       | `10000` | App-lock timeout in ms.                            |

`name` accepts `Table.Column`, `Schema.Table.Column`,
`Db.Schema.Table.Column`, or `[sales].[My.Table].[My.Column]`.

---

## Behavior

- A missing column (or missing table) is a silent `NO CHANGE` — no error.
- The default constraint is dropped first when present.
- Foreign keys on the column (incoming and outgoing) are dropped only when
  `dropFk` is `true`; otherwise the call is refused.
- A column holding non-null data is dropped only when `dropData` is `true`;
  otherwise the call is refused.
- Owns a transaction and an application lock on the table.

> Primary-key / unique constraints, ordinary indexes, and computed-column
> dependencies are not handled here; SQL Server reports those as its own error
> if they block the drop.

---

---

## Examples

### Drop a column

```sql
exec m.drop_column @spec = N'{
  "name": "sales.Products.OldPrice"
}';
```

### Drop a column that has data

```sql
exec m.drop_column @spec = N'{
  "name": "sales.Products.OldPrice",
  "dropData": true
}';
```

### Keep foreign keys (refuse if any exist)

```sql
exec m.drop_column @spec = N'{
  "name": "sales.Products.OldPrice",
  "dropFk": false
}';
```

---

## Errors

On error, no row is returned; the procedure `throw`s with one of these states:

| State | Meaning |
|-------|---------|
| `50000` | Invalid `@spec` (missing/invalid `name`, cross-database reference, column contains data with `dropData: false`, or column participates in foreign keys with `dropFk: false`) |
| `50003` | Could not acquire app lock within timeout |
| `50020` | Caller transaction is not committable |

## Convergence

Convergent. Dropping an already-missing column is a no-op; re-running is safe.

---

## Related

- [`create_column`](create_column.md) — create or sync a column
- [`create_foreign_key`](create_foreign_key.md) — create or sync a foreign key
- [`column_exists`](column_exists.md) — check a column
