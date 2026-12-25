# `drop_table`

Drops a table (and, as needed, its incoming foreign keys) from a JSON
specification. Idempotent: a missing table is a silent no-op.

---

## Signature

```sql
create or alter procedure drop_table
    @spec nvarchar(max)
```

| Parameter | Type            | Description                              |
|-----------|-----------------|------------------------------------------|
| `@spec`   | `nvarchar(max)` | JSON specification. See "Specification". |

**Returns:** one row — `status`, `detail`.

| Column   | Type            | Description                                              |
|----------|-----------------|----------------------------------------------------------|
| `status` | `nvarchar(20)`  | `DROPPED` · `NO CHANGE` · `DRY RUN`                      |
| `detail` | `nvarchar(max)` | Human summary, or the SQL for a dry run.                 |

On error, no row is returned; the procedure `throw`s instead.

---

## Specification

```json
{
  "name": "sales.Products",
  "dropFk": true,
  "dropData": false,
  "allowLogicalDependencies": false,
  "dryRun": false,
  "timeout": 10000
}
```

| Property                   | Type    | Required | Default | Description |
|----------------------------|---------|----------|---------|-------------|
| `name`                     | string  | yes      | —       | Table reference: `Table`, `Schema.Table`, or `Db.Schema.Table`. |
| `dropFk`                   | boolean | no       | `true`  | Drop incoming/self-referencing foreign keys before dropping the table. |
| `dropData`                 | boolean | no       | `false` | Allow dropping a table that contains rows. |
| `allowLogicalDependencies` | boolean | no       | `false` | Allow dropping despite non-schema-bound (logical) dependents. |
| `dryRun`                   | boolean | no       | `false` | Generate SQL without executing it. |
| `timeout`                  | integer | no       | `10000` | App-lock timeout in ms. |

---

## Behavior

- A missing table is a silent `NO CHANGE` — no DDL is generated or executed.
- Cross-database references are not supported.
- Incoming foreign keys (including self-referencing FKs) are dropped first
  only when `dropFk` is `true`; otherwise the call is refused. Outgoing
  foreign keys disappear with the table and are not dropped separately.
- A nonempty table is dropped only when `dropData` is `true`.
- Schema-bound dependencies and security policies always prevent the drop.
- Logical dependencies (for example, non-schema-bound views and modules)
  prevent the drop unless `allowLogicalDependencies` is `true`.
- Owns a transaction and an application lock on the table; inside a
  caller-owned transaction it uses a savepoint.
- `dryRun: true` returns the generated SQL (FK drops followed by the
  `drop table`) instead of executing it.

---

## Convergence

Convergent. Dropping an already-missing table is a no-op, and re-running a
successful drop returns `NO CHANGE`; re-running is safe.

---

## Errors

| Error   | When                                                              |
|---------|-------------------------------------------------------------------|
| `50000` | Invalid `@spec` (bad JSON, missing/invalid `name`, cross-database name), security policy present, schema-bound dependencies present, logical dependencies present without `allowLogicalDependencies`, table contains data without `dropData`, incoming FKs present without `dropFk`. |
| `50003` | Could not acquire the application lock within `timeout`.          |
| `50020` | The caller-owned transaction is not committable.                  |

---

## Examples

```sql
exec m.drop_table @spec = N'{
  "name": "sales.Products"
}';
```

```sql
exec m.drop_table @spec = N'{
  "name": "sales.Products",
  "dropFk": true,
  "dropData": true,
  "dryRun": true
}';
```

---

## Related

- [`table_exists`](table_exists.md) — check whether a table exists
- [`table_dependencies`](table_dependencies.md) — inspect dependents
- [`create_table`](create_table.md) — create or converge a table