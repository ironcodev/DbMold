# `create_foreign_key`

Creates or converges a FOREIGN key constraint from a JSON specification.
Idempotent: re-running the same spec is safe.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure create_foreign_key
    @spec nvarchar(max)
```

| Parameter | Type             | Description                              |
|-----------|------------------|------------------------------------------|
| `@spec`   | `nvarchar(max)`  | JSON specification. See "Specification". |

**Returns:** one row — `status`, `detail`.

| Column   | Type            | Description                                       |
|----------|-----------------|---------------------------------------------------|
| `status` | `nvarchar(20)`  | `CREATED` · `ALTERED` · `NO CHANGE` · `DRY RUN`   |
| `detail` | `nvarchar(max)` | Human summary, or the SQL for a dry run.          |

On error, no row is returned; the procedure `throw`s instead.

---

## Specification

```json
{
  "name":       "FK_OrderDetails_Orders",
  "child":      "sales.OrderDetails.OrderId",
  "parent":     "sales.Orders.Id",
  "onDelete": "cascade",
  "onUpdate": "no_action",
  "dryRun":     false,
  "timeout":    10000
}
```

| Property     | Type    | Required | Default               | Description                                        |
|--------------|---------|----------|-----------------------|----------------------------------------------------|
| `name`       | string  | no       | `FK_<child>_<parent>` | Constraint name.                                   |
| `child`      | string  | yes      | —                     | Referencing column(s).                             |
| `parent`     | string  | yes      | —                     | Referenced column(s).                              |
| `onDelete` | string  | no       | `no_action`            | `no_action` · `cascade` · `set_null` · `set_default`. |
| `onUpdate` | string  | no       | `no_action`            | `no_action` · `cascade` · `set_null` · `set_default`. |
| `dryRun`     | boolean | no       | `false`               | Generate SQL without executing it.                 |
| `timeout`    | integer | no       | `10000`               | App-lock timeout in ms.                            |

`child` is the referencing (foreign-key) side; `parent` is the referenced
(primary-key / unique) side. Both accept `schema.table.column` or, for
composite keys, `schema.table(col1,col2)`.

---

## Behavior

- **Absent** — adds the FK with one `alter table … ADD constraint`.
- **Present** — if the rules (and name, when supplied) already match, this is a
  `NO CHANGE`; otherwise the old constraint is dropped and re-created in one
  transaction (`ALTERED`), so a failed re-add rolls back to the original.
- The referenced (`parent`) columns must form a primary key or UNIQUE
  constraint; otherwise the call is refused.
- Owns a transaction and an application lock on the child table.

---

## Examples

### Create a foreign key

```sql
exec m.create_foreign_key @spec = N'{
  "child":  "sales.OrderDetails.OrderId",
  "parent": "sales.Orders.Id"
}';
```

### Composite key with cascade delete

```sql
exec m.create_foreign_key @spec = N'{
  "name":       "FK_OrderLines_Orders",
  "child":      "sales.OrderLines(OrderId,LineNo)",
  "parent":     "sales.Orders(Id,Version)",
  "onDelete": "cascade"
}';
```

### Dry run

```sql
exec m.create_foreign_key @spec = N'{
  "child":  "sales.OrderDetails.OrderId",
  "parent": "sales.Orders.Id",
  "dryRun": true
}';
-- status = DRY RUN, detail = the alter table statement
```

---

## Errors

On error, no row is returned; the procedure `throw`s with one of these states:

| State | Meaning |
|-------|---------|
| `50000` | Invalid `@spec` (missing `child`/`parent`, invalid `onDelete`/`onUpdate`, invalid column list, child/parent column count mismatch, cross-database reference, missing column, or parent columns do not form a primary key or unique constraint) |
| `50001` | Child or parent table does not exist |
| `50003` | Could not acquire app lock within timeout |
| `50020` | Caller transaction is not committable |

## Convergence

Convergent. Re-running the same spec is a no-op; changing the rules or the
constraint name replaces the constraint.

---

## Related

- [`create_table`](create_table.md) — create or sync a table
- [`create_column`](create_column.md) — create or sync a column
- [`table_exists`](table_exists.md) — check a table
- [`column_exists`](column_exists.md) — check a column
