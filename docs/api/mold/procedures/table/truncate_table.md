# `truncate_table`

Truncates a table from a JSON specification, temporarily dropping and
re-creating incoming foreign keys and schema-bound/indexed views that
prevent the truncate. Idempotent: a missing table is a silent no-op.

---

## Signature

```sql
create or alter procedure truncate_table
    @spec nvarchar(4000)
```

Alias: `truncate_tbl`.

| Parameter | Type             | Description                              |
|-----------|------------------|------------------------------------------|
| `@spec`   | `nvarchar(4000)` | JSON specification. See "Specification". |

**Returns:** one row — `status`, `detail`.

| Column   | Type            | Description                                              |
|----------|-----------------|----------------------------------------------------------|
| `status` | `nvarchar(20)`  | `NOT FOUND` �?" `TRUNCTAED` �?" `DRY RUN`                   |
| `detail` | `nvarchar(max)` | Human summary, or the SQL for a dry run.                 |

On error, no row is returned; the procedure `throw`s instead.

---

## Specification

```json
{
  "name": "sales.Products",
  "dryRun": false,
  "timeout": 10000
}
```

| Property  | Type    | Required | Default | Description |
|-----------|---------|----------|---------|-------------|
| `name`    | string  | no       | �?"       | Table reference: `Table`, `Schema.Table`, or `Db.Schema.Table`. |
| `dryRun`  | boolean | no       | `false` | Generate SQL without executing it. |
| `timeout` | integer | no       | `10000` | App-lock timeout in ms (`-1` waits indefinitely). |

---

## Behavior

- A null/empty `name`, an empty `@spec`, or a table that does not exist is a
  silent `NOT FOUND` no-op — no error is raised and no DDL is generated.
- Cross-database references are not supported.
- Incoming foreign keys (from other tables), schema-bound views and indexed
  views are dropped before the truncate and re-created from catalog metadata
  afterwards, including indexes on indexed views. Dependency chains of such
  views are handled in drop/re-create order.
- Self-referencing foreign keys and outgoing foreign keys do not block
  `truncate table` and are left untouched.
- Tables published by transactional/merge replication, enabled for CDC,
  system-versioned or history temporal tables, or referenced by an enabled
  edge constraint (SQL Server 2019+) cannot be truncated and raise `50010`.
- Permissions and extended properties on dropped/re-created foreign keys and
  views are not preserved.
- Owns a transaction and an application lock on the table; inside a
  caller-owned transaction it uses a savepoint. All DDL runs in one
  transaction, so a failed re-create rolls back the entire operation.
- `dryRun: true` returns the generated DDL without executing it. Hard
  dependency checks still apply.

---

## Convergence

Convergent. Re-running on an already-empty table is safe; blocking foreign
keys and views are re-created after each truncate, so repeat runs follow the
same deterministic drop/truncate/re-create path with no cumulative effect.

---

## Errors

| Error   | When                                                              |
|---------|-------------------------------------------------------------------|
| `50000` | Invalid `@spec` (bad JSON, invalid table reference, cross-database name, invalid `timeout`). |
| `50003` | Could not acquire the application lock within `timeout`.          |
| `50010` | The table cannot be truncated because of replication, CDC, temporal or edge-constraint dependencies. |
| `50020` | The caller-owned transaction is not committable.                  |

---

## Examples

```sql
exec m.truncate_table @spec = N'{
  "name": "sales.Products"
}';
```

```sql
exec m.truncate_table @spec = N'{
  "name": "sales.Products",
  "dryRun": true,
  "timeout": 5000
}';
```

```sql
exec m.truncate_tbl @spec = N'{ "name": "sales.Products" }';
```

---

## Related

- [`drop_table`](drop_table.md) �?" drop a table
- [`table_exists`](../../functions/table/table_exists.md) �?" check whether a table exists
- [`table_dependencies`](../../functions/table/table_dependencies.md) �?" inspect dependents
