# `drop_check_constraint`

Drops a check constraint from a JSON specification. Idempotent: a missing
table, a missing constraint (or no match) is a silent no-op.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure drop_check_constraint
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
  "name":       "CK_products_price",
  "table":      "products",
  "definition": "[price] > 0",
  "dryRun":     false,
  "timeout":    10000
}
```

| Property     | Type      | Required | Default | Description                                  |
|--------------|-----------|----------|---------|----------------------------------------------|
| `name`       | string    | yes\*    | —       | Check constraint name.                       |
| `definition` | string    | yes\*    | —       | Raw check expression (the text after `check`). |
| `table`      | string    | no\*\*   | —       | Table: `Tbl`, `Schema.Tbl`, or `Db.Schema.Tbl`. |
| `dryRun`     | boolean   | no       | `false` | Generate SQL without executing it.           |
| `timeout`    | integer   | no       | `10000` | Accepted for consistency (no app-lock is taken). |

\* Exactly one of `name` / `definition` is required; they are mutually exclusive.
\*\* `table` is required when using `definition`, and optional when using `name`.

- `definition` is compared after structural normalization, so letter case,
  whitespace, identifier quoting and parentheses do not matter.
  `"[price] > 0"` matches `([price]>(0))`.
- An empty `definition` is treated as absent. A non-string `definition`
  (array / object) yields `null` and is treated as absent as well.

Only **check constraints** (`sys.check_constraints`) are candidates. Defaults,
foreign keys and indexes are never touched.

---

## Resolution

| Spec                        | Behavior                                                        |
|-----------------------------|-----------------------------------------------------------------|
| `definition` + `table`      | Drop the single check constraint on the table whose normalized definition matches. 0 → `NO CHANGE`; 2+ → error (specify `name`). |
| `name` + `table`            | Drop that check constraint if it exists; otherwise a silent `NO CHANGE`. |
| `name` only                 | Search the whole database: **0** → `NO CHANGE`; **1** → drop; **2+** → error (specify `table`). |

- `definition` matching ignores the constraint name — handy when you only know
  the table and the expression.
- A definition that names a missing table simply matches nothing (silent
  `NO CHANGE`).

---

## Behavior

- A missing table, missing constraint, or no match is a silent `NO CHANGE`.
- More than one check constraint matched by `definition` is an error — specify
  `name`.
- The drop is `alter table <Schema>.<Tbl> drop constraint <Name>;` (a check
  constraint has no `drop ... if exists` form).
- Uses a transaction; no application lock (the drop takes a Sch-M lock).
- Temp tables (`"table": "#t"`) are supported: their catalogs are read from
  `tempdb` and the DDL targets `tempdb.<schema>.<#t>`. A temp table must be
  named with `table`; a `name`-only search covers the current database only.

---

## Errors

| Error   | When                                                              |
|---------|-------------------------------------------------------------------|
| `50000` | Invalid JSON specification.                                       |
| `50000` | Neither `name` nor `definition` given.                            |
| `50000` | `name` and `definition` both given.                               |
| `50000` | `definition` without `table`.                                     |
| `50000` | `definition` matches more than one check constraint.              |
| `50000` | `name` matches more than one check constraint.                    |

---

## Examples

### Drop by name and table

```sql
exec m.drop_check_constraint @spec = N'{
  "name": "CK_Products_Price",
  "table": "sales.Products"
}';
```

### Drop by name only (unique name)

```sql
exec m.drop_check_constraint @spec = N'{ "name": "CK_Products_Price_Unique" }';
```

### Drop by definition (no need to know the constraint name)

```sql
exec m.drop_check_constraint @spec = N'{
  "table": "sales.Products",
  "definition": "[Price] > 0"
}';
```

### Preview without dropping

```sql
exec m.drop_check_constraint @spec = N'{
  "name": "CK_Products_Price",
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

- [`drop_unique_constraint`](drop_unique_constraint.md) — drop a unique
  constraint by name or key columns
- [`drop_index`](drop_index.md) — drop an index (with `forceDrop` for
  constraint-backing indexes)
- [`drop_table`](drop_table.md) — drop a table (and its constraints/indexes)
