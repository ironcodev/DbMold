# `enable_foreign_key`

Enables one or more foreign key constraints from a JSON specification.
Idempotent: a missing or already-enabled foreign key is a no-op.

**Alias:** `enable_fk`.

---

## Signature

```sql
create or alter procedure enable_foreign_key
    @spec nvarchar(4000)
```

| Parameter | Type             | Description                              |
|-----------|------------------|------------------------------------------|
| `@spec`   | `nvarchar(4000)` | JSON specification. See "Specification". |

**Returns:** one row — `status`, `detail`.

| Column   | Type            | Description                                                       |
|----------|-----------------|-------------------------------------------------------------------|
| `status` | `nvarchar(20)`  | `NOT FOUND` · `ENABLED` · `NO CHANGE` · `DRY RUN`                 |
| `detail` | `nvarchar(max)` | Human summary, or the SQL for a dry run.                          |

On error, no row is returned; the procedure `throw`s instead.

---

## Specification

```json
{
  "name":    "FK_ProductPrice_Products_ProductId",
  "dryRun":  false,
  "timeout": 10000
}
```

| Property  | Type    | Required | Default | Description                                              |
|-----------|---------|----------|---------|----------------------------------------------------------|
| `name`    | string  | yes      | —       | Foreign-key constraint name or a column reference.       |
| `dryRun`  | boolean | no       | `false` | Generate SQL without executing it.                       |
| `timeout` | integer | no       | `10000` | Accepted for consistency (no application lock is taken). |

`name` accepts:

- a foreign key constraint name, e.g. `FK_ProductPrice_Products_ProductId` or a schema-qualified name, e.g. `sales.FK_OrderDetails_OrderId`;
- a column reference identifying the foreign key, e.g. `ProductPrice.ProductId` or `dbo.UserRoleHistory(UserId,RoleId)`.

---

## Behavior

| Input             | Behavior                                                                 |
|-------------------|--------------------------------------------------------------------------|
| FK name           | Enables the matching foreign key (an unqualified name is looked up across all schemas). |
| `schema.name`     | Enables the matching foreign key in that schema.                         |
| Column reference  | Enables foreign keys matching on either the child side or the parent side (same as `drop_foreign_key`). |

- If `@spec` is null/empty, `name` is null/empty, or the foreign key does not exist, the procedure returns `NOT FOUND` and does not raise.
- Idempotent: enabling an already-enabled foreign key returns `NO CHANGE`.
- Uses `with check check constraint`, so the constraint is revalidated and becomes trusted when the data is valid.
- A column list that is only a **subset** of a composite foreign key raises (you cannot target a composite FK by naming some of its columns).
- Uses a transaction when applying changes.

---

## Errors

On error, no row is returned; the procedure `throw`s with one of these states:

| State | Meaning |
|-------|---------|
| `50000` | Invalid `@spec` (invalid column reference, cross-database column reference, or `name` is a subset of a composite foreign key's columns) |

## Examples

### Enable by foreign key name

```sql
exec m.enable_foreign_key @spec = N'{
  "name": "FK_ProductPrice_Products_ProductId"
}';
```

### Enable by column reference

```sql
exec m.enable_foreign_key @spec = N'{
  "name": "dbo.ProductPrice(ProductId)"
}';
```

### Dry run

```sql
exec m.enable_foreign_key @spec = N'{
  "name": "FK_OrderDetails_OrderId",
  "dryRun": true
}';
```

---

## Convergence

Convergent. Enabling a missing or already-enabled foreign key is a no-op; re-running is safe.

---

## Related

- [`create_foreign_key`](create_foreign_key.md) — create or sync a foreign key
- [`drop_foreign_key`](drop_foreign_key.md) — drop a foreign key
- [`disable_foreign_key`](disable_foreign_key.md) — disable a foreign key
