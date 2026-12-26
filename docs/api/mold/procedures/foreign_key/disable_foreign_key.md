# `disable_foreign_key`

Disables one or more foreign key constraints from a JSON specification.
Idempotent: a missing or already-disabled foreign key is a no-op.

**Alias:** `disable_fk` (thin wrapper; all behavior and errors are those of
`disable_foreign_key`).

---

## Signature

```sql
create or alter procedure $(SchemaName).disable_foreign_key
    @spec nvarchar(4000)
```

| Parameter | Type             | Description                              |
|-----------|------------------|------------------------------------------|
| `@spec`   | `nvarchar(4000)` | JSON specification. See "Specification". |

**Returns:** one row — `status`, `detail`.

| Column   | Type            | Description                                       |
|----------|-----------------|---------------------------------------------------|
| `status` | `nvarchar(20)`  | `DISABLED` · `NO CHANGE` · `DRY RUN` · `NOT FOUND` |
| `detail` | `nvarchar(max)` | Human summary, or the SQL for a dry run.          |

| Status      | `detail`                   | Meaning                                                        |
|-------------|----------------------------|----------------------------------------------------------------|
| `NOT FOUND` | `foreign key not found`    | `@spec` / `name` is null or empty, or no FK matches.            |
| `NO CHANGE` | `foreign key already disabled` | Every matched FK is already disabled.                      |
| `DISABLED`  | `foreign key disabled`     | Matching enabled FKs were disabled.                            |
| `DRY RUN`   | generated `alter table` SQL | `dryRun` is `true`; the SQL was not executed.                  |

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

| Property  | Type    | Required | Default | Description                                    |
|-----------|---------|----------|---------|------------------------------------------------|
| `name`    | string  | yes      | —       | FK constraint name, schema-qualified FK name, or column reference. |
| `dryRun`  | boolean | no       | `false` | Generate SQL without executing it.             |
| `timeout` | integer | no       | `10000` | Accepted for consistency (no app-lock is taken). |

---

## Behavior

`"name"` accepts:

- A foreign key constraint name, e.g. `FK_ProductPrice_Products_ProductId`
  (unqualified names are searched across all schemas), or a schema-qualified
  name, e.g. `sales.FK_OrderDetails_OrderId`.
- A column reference identifying the foreign key, e.g.
  `ProductPrice.ProductId` or `dbo.UserRoleHistory(UserId,RoleId)`.
  When `"name"` is a column reference, foreign keys matching on either the
  child side or the parent side are considered (same as `drop_foreign_key`).

Additional rules:

- A column list that is only a **subset** of a composite foreign key raises.
- A cross-database column reference raises.
- Missing `@spec`, missing/empty `"name"`, a missing FK, or a missing
  table/column returns `NOT FOUND` without raising.
- Disabling an already-disabled foreign key returns `NO CHANGE`.
- Uses `alter table ... nocheck constraint ...` inside a transaction when
  applying changes (only starts a transaction if none is active).

---

## Errors

On error, no row is returned; the procedure `throw`s with one of these states:

| State  | Meaning |
|--------|---------|
| `50000` | Invalid `@spec` (invalid column reference, cross-database reference, or `name` is a column list that is only a subset of a composite foreign key) |

## Examples

### Disable by constraint name

```sql
exec m.disable_foreign_key @spec = N'{
  "name": "FK_ProductPrice_Products_ProductId"
}';
```

### Disable by column reference

```sql
exec m.disable_foreign_key @spec = N'{
  "name": "dbo.ProductPrice(ProductId)"
}';
```

### Preview the generated SQL

```sql
exec m.disable_foreign_key @spec = N'{
  "name": "FK_OrderDetails_OrderId",
  "dryRun": true
}';
```

### Using the alias

```sql
exec m.disable_fk @spec = N'{
  "name": "FK_OrderDetails_OrderId"
}';
```

---

## Idempotency

Idempotent. A missing or already-disabled foreign key is a no-op, so re-running
is safe.

---

## Related

- [`create_foreign_key`](create_foreign_key.md) — create or sync a foreign key
- [`drop_foreign_key`](drop_foreign_key.md) — drop a foreign key
- [`enable_foreign_key`](enable_foreign_key.md) — re-enable a foreign key
