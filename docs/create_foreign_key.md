# `create_foreign_key`

Creates or converges a FOREIGN KEY constraint from a JSON specification.
Idempotent: re-running the same spec is safe.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
CREATE OR ALTER PROCEDURE create_foreign_key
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

On error, no row is returned; the procedure `THROW`s instead.

---

## Specification

```json
{
  "name":       "FK_OrderDetails_Orders",
  "child":      "sales.OrderDetails.OrderId",
  "parent":     "sales.Orders.Id",
  "deleteRule": "cascade",
  "updateRule": "noaction",
  "dryRun":     false,
  "timeout":    10000
}
```

| Property     | Type    | Required | Default               | Description                                        |
|--------------|---------|----------|-----------------------|----------------------------------------------------|
| `name`       | string  | no       | `FK_<child>_<parent>` | Constraint name.                                   |
| `child`      | string  | yes      | —                     | Referencing column(s).                             |
| `parent`     | string  | yes      | —                     | Referenced column(s).                              |
| `deleteRule` | string  | no       | `noaction`            | `noaction` · `cascade` · `setnull` · `setdefault`. |
| `updateRule` | string  | no       | `noaction`            | `noaction` · `cascade` · `setnull` · `setdefault`. |
| `dryRun`     | boolean | no       | `false`               | Generate SQL without executing it.                 |
| `timeout`    | integer | no       | `10000`               | App-lock timeout in ms.                            |

`child` is the referencing (foreign-key) side; `parent` is the referenced
(primary-key / unique) side. Both accept `schema.table.column` or, for
composite keys, `schema.table(col1,col2)`.

---

## Behavior

- **Absent** — adds the FK with one `ALTER TABLE … ADD CONSTRAINT`.
- **Present** — if the rules (and name, when supplied) already match, this is a
  `NO CHANGE`; otherwise the old constraint is dropped and re-created in one
  transaction (`ALTERED`), so a failed re-add rolls back to the original.
- The referenced (`parent`) columns must form a PRIMARY KEY or UNIQUE
  constraint; otherwise the call is refused.
- Owns a transaction and an application lock on the child table.

---

## Examples

### Create a foreign key

```sql
EXEC m.create_foreign_key @spec = N'{
  "child":  "sales.OrderDetails.OrderId",
  "parent": "sales.Orders.Id"
}';
```

### Composite key with cascade delete

```sql
EXEC m.create_foreign_key @spec = N'{
  "name":       "FK_OrderLines_Orders",
  "child":      "sales.OrderLines(OrderId,LineNo)",
  "parent":     "sales.Orders(Id,Version)",
  "deleteRule": "cascade"
}';
```

### Dry run

```sql
EXEC m.create_foreign_key @spec = N'{
  "child":  "sales.OrderDetails.OrderId",
  "parent": "sales.Orders.Id",
  "dryRun": true
}';
-- status = DRY RUN, detail = the ALTER TABLE statement
```

---

## Idempotency

Convergent. Re-running the same spec is a no-op; changing the rules or the
constraint name replaces the constraint.

---

## Related

- [`create_table`](create_table.md) — create or sync a table
- [`create_column`](create_column.md) — create or sync a column
- [`table_exists`](table_exists.md) — check a table
- [`column_exists`](column_exists.md) — check a column
