# `drop_unique_constraint`

Drops a unique constraint from a JSON specification. Idempotent: a missing
table, a missing constraint (or no match) is a silent no-op.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure drop_unique_constraint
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
  "name":       "UQ_products_code",
  "table":      "products",
  "definition": [ "code", { "name": "price", "sort": "desc" } ],
  "dryRun":     false,
  "timeout":    10000
}
```

| Property     | Type      | Required | Default | Description                                  |
|--------------|-----------|----------|---------|----------------------------------------------|
| `name`       | string    | yes\*    | —       | Unique constraint name.                      |
| `definition` | array     | yes\*    | —       | Exact key columns; each is `"name"` or `{"name":"…","sort":"asc"/"desc"}`. |
| `table`      | string    | no\*\*   | —       | Table: `Tbl`, `Schema.Tbl`, or `Db.Schema.Tbl`. |
| `dryRun`     | boolean   | no       | `false` | Generate SQL without executing it.           |
| `timeout`    | integer   | no       | `10000` | Accepted for consistency (no app-lock is taken). |

\* Exactly one of `name` / `definition` is required; they are mutually exclusive.
\*\* `table` is required when using `definition`, and optional when using `name`.

Only **unique constraints** (`sys.key_constraints.type = 'UQ'`) are candidates.
Plain unique indexes are never touched.

---

## Resolution

| Spec                        | Behavior                                                        |
|-----------------------------|-----------------------------------------------------------------|
| `definition` + `table`      | Drop the single unique constraint on the table whose key columns match exactly, in order and direction. |
| `name` + `table`            | Drop that unique constraint if it exists; otherwise a silent `NO CHANGE`. |
| `name` only                 | Search the whole database: **0** → `NO CHANGE`; **1** → drop; **2+** → error (specify `table`). |

- `definition` matching ignores the constraint name — handy when you only know
  the table and columns.
- `asc`/`desc` direction is part of the match.
- A `definition` that names a column the table does not have simply matches
  nothing (silent `NO CHANGE`).

---

## Behavior

- A missing table, missing constraint, or no match is a silent `NO CHANGE`.
- More than one unique constraint matched by `definition` is an error — specify
  `name`.
- The drop is `alter table <Schema>.<Tbl> drop constraint <Name>;` (a unique
  constraint has no `drop ... if exists` form).
- Uses a transaction; no application lock (the drop takes a Sch-M lock).

---

## Errors

| Error   | When                                                              |
|---------|-------------------------------------------------------------------|
| `50000` | Invalid JSON specification.                                       |
| `50000` | Neither `name` nor `definition` given.                            |
| `50000` | `name` and `definition` both given.                               |
| `50000` | `definition` without `table`.                                     |
| `50000` | A definition key column has an invalid sort order (not `asc`/`desc`). |
| `50000` | `definition` matches more than one unique constraint.             |
| `50000` | `name` matches more than one unique constraint.                   |

---

## Examples

### Drop by name and table

```sql
exec m.drop_unique_constraint @spec = N'{
  "name": "UQ_Products_Code",
  "table": "sales.Products"
}';
```

### Drop by name only (unique name)

```sql
exec m.drop_unique_constraint @spec = N'{ "name": "UQ_Products_Code_Unique" }';
```

### Drop by definition (no need to know the constraint name)

```sql
exec m.drop_unique_constraint @spec = N'{
  "table": "sales.Products",
  "definition": [ "Code", { "name": "Price", "sort": "desc" } ]
}';
```

### Preview without dropping

```sql
exec m.drop_unique_constraint @spec = N'{
  "name": "UQ_Products_Code",
  "table": "sales.Products",
  "dryRun": true
}';
```

---

## Idempotency

Convergent. Dropping an already-missing constraint is a no-op; re-running is
safe.

---

## Related

- [`drop_index`](drop_index.md) — drop an index (with `forceDrop` for
  constraint-backing indexes)
- [`index_exists`](index_exists.md) — check an index by name
- [`drop_table`](drop_table.md) — drop a table (and its constraints/indexes)
