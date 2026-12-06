# `drop_primary_key`

Drops a table's primary key from a JSON specification. Idempotent: a missing
table, a missing primary key, or a supplied name that does not match is a
silent no-op.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure drop_primary_key
    @spec nvarchar(max)
```

| Parameter | Type            | Description                              |
|-----------|-----------------|------------------------------------------|
| `@spec`   | `nvarchar(max)` | JSON specification. See "Specification". |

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
  "table":   "products",
  "name":    "PK_products",
  "dryRun":  false,
  "timeout": 10000
}
```

| Property  | Type    | Required | Default | Description                                  |
|-----------|---------|----------|---------|----------------------------------------------|
| `table`   | string  | yes      | —       | Table: `Tbl`, `Schema.Tbl`, or `Db.Schema.Tbl`. |
| `name`    | string  | no       | —       | Only drop a primary key with this exact name. |
| `dryRun`  | boolean | no       | `false` | Generate SQL without executing it.           |
| `timeout` | integer | no       | `10000` | Accepted for consistency (no app-lock is taken). |

---

## Resolution

| Spec                   | Behavior                                                          |
|------------------------|-------------------------------------------------------------------|
| `table` only           | Drop the table's primary key, whatever its name.                  |
| `table` + `name`       | Drop it only when the table's primary key has this exact name.    |

- The table is resolved with `parse_table_name`; its primary key is read with
  `primary_key_info`.
- A missing table, a table without a primary key, or a name that does not
  match the table's primary key is a silent `NO CHANGE`.

---

## Behavior

- A missing table, missing primary key, or non-matching `name` is a silent
  `NO CHANGE` — never an error.
- A primary key referenced by a foreign key cannot be dropped. The procedure
  raises `50010`; drop the foreign key first.
- The drop is `alter table <Schema>.<Tbl> drop constraint <Name>;` (a
  primary-key constraint has no `drop ... if exists` form).
- With `dryRun: true` the SQL is returned in `detail` and nothing is executed.
- Uses a transaction; no application lock (the drop takes a Sch-M lock).

### Error states

| Number  | Condition                                          |
|---------|----------------------------------------------------|
| `50000` | Invalid JSON specification.                        |
| `50000` | Missing or empty `table`.                          |
| `50000` | Empty `name`.                                      |
| `50010` | The primary key is referenced by a foreign key.    |

---

## Examples

### Drop the table's primary key

```sql
exec m.drop_primary_key @spec = N'{
  "table": "sales.Products"
}';
```

### Drop only a specifically named primary key

```sql
exec m.drop_primary_key @spec = N'{
  "table": "sales.Products",
  "name":  "PK_Products"
}';
```

### Preview without dropping

```sql
exec m.drop_primary_key @spec = N'{
  "table":  "sales.Products",
  "dryRun": true
}';
```

---

## Idempotency

Convergent. Dropping an already-missing primary key (or a table that no longer
exists) is a no-op; re-running is safe.

---

## Related

- [`create_primary_key`](create_primary_key.md) — create or sync a primary key
- [`primary_key_info`](primary_key_info.md) — inspect a table's primary key
- `primary_key_exists` — check a primary key by its key columns
