# `drop_foreign_key`

Drops foreign key constraints from a JSON specification. Idempotent: a missing
foreign key is a silent no-op.

**Alias:** `drop_fk`.



---

## Signature

```sql
create or alter procedure drop_foreign_key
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
  "name":    "FK_OrderDetails_OrderId",
  "column":  "sales.OrderDetails.OrderId",
  "dryRun":  false,
  "timeout": 10000
}
```

| Property  | Type    | Required | Default | Description                                     |
|-----------|---------|----------|---------|-------------------------------------------------|
| `name`    | string  | yes*     | —       | Foreign-key constraint name.                    |
| `column`  | string  | yes*     | —       | Column (single or `(col1,col2)`) in the FK.     |
| `dryRun`  | boolean | no       | `false` | Generate SQL without executing it.              |
| `timeout` | integer | no       | `10000` | Accepted for consistency (no app-lock is taken). |

\* At least one of `name` / `column` is required.

---

## Behavior

| Input             | Behavior                                                          |
|-------------------|-------------------------------------------------------------------|
| `name` only       | Drops **every** FK in the database with that name.                |
| `column` only     | Drops every FK whose child **or** parent side matches the columns. |
| `name` + `column` | Cross-checks that the FKs named `name` are exactly the FKs on `column`; a mismatch raises. |

- A missing FK, or a missing table/column, is a silent `NO CHANGE`.
- A `column` that is only a **subset** of a composite FK raises (you cannot drop
  a composite FK by naming one of its columns).
- `column` accepts `schema.table.column` and `schema.table(col1,col2)`.
- Uses a transaction; no application lock (SQL Server's `Sch-M` locks serialize
  the `alter table`).

---

## Errors

On error, no row is returned; the procedure `throw`s with one of these states:

| State | Meaning |
|-------|---------|
| `50000` | Invalid `@spec` (neither `name` nor `column` supplied, invalid column reference, cross-database reference, `column` is a subset of a composite FK, or `name` and `column` do not correspond to the same foreign key) |

## Examples

### Drop by name

```sql
exec m.drop_foreign_key @spec = N'{
  "name": "FK_OrderDetails_OrderId"
}';
```

### Drop every FK touching a column (either side)

```sql
exec m.drop_foreign_key @spec = N'{
  "column": "sales.Orders.Id"
}';
```

### Cross-checked drop

```sql
exec m.drop_foreign_key @spec = N'{
  "name":   "FK_OrderDetails_OrderId",
  "column": "sales.OrderDetails.OrderId"
}';
```

---

## Convergence

Convergent. Dropping an already-missing FK is a no-op; re-running is safe.

---

## Related

- [`create_foreign_key`](create_foreign_key.md) — create or sync a foreign key
- [`disable_foreign_key`](disable_foreign_key.md) — disable a foreign key
- [`enable_foreign_key`](enable_foreign_key.md) — enable a foreign key
- [`drop_column`](drop_column.md) — drop a column (and its FKs)
- [`column_foreign_keys`](column_foreign_keys.md) — list FKs on a column
