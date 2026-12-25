# `drop_index`

Drops an index from a JSON specification. Idempotent: a missing index (or no
match) is a silent no-op.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure drop_index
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
  "name":      "IX_products_code",
  "table":     "products",
  "columns":   [ "code" ],
  "forceDrop": false,
  "dryRun":    false,
  "timeout":   10000
}
```

| Property  | Type      | Required | Default | Description                                  |
|-----------|-----------|----------|---------|----------------------------------------------|
| `name`    | string    | yes*    | —       | Index name.                                  |
| `columns` | array     | yes*    | —       | Key columns; each is `"name"` or `{"name":"…","sort":"asc"/"desc"}`. |
| `table`   | string    | no**    | —       | Table: `Tbl`, `Schema.Tbl`, or `Db.Schema.Tbl`. |
| `dryRun`  | boolean   | no       | `false` | Generate SQL without executing it.           |
| `forceDrop` | boolean | no       | `false` | Drop a PK/unique constraint via `drop constraint`. |
| `timeout` | integer   | no       | `10000` | Accepted for consistency (no app-lock is taken). |

* Exactly one of `name` / `columns` is required; they are mutually exclusive.
** `table` is required when using `columns`, and optional when using `name`.

---

## Resolution

| Spec                        | Behavior                                                        |
|-----------------------------|-----------------------------------------------------------------|
| `columns` + `table`         | Drop the single index on the table whose key columns match.     |
| `name` + `table`            | Drop that index if it exists; otherwise a silent `NO CHANGE`.   |
| `name` only                 | Search the whole database: **0** → `NO CHANGE`; **1** → drop; **2+** → error (specify `table`). |

- `columns` matching ignores the index name — handy when you only know the
  table and columns.
- A primary-key or unique-constraint backing index is **refused** unless
  `forceDrop` is `true`, in which case it is dropped with
  `alter table ... drop constraint`. This applies to both `name` and `columns`
  matching.

---

## Behavior

- A missing table, missing index, or no match is a silent `NO CHANGE`.
- The drop is `drop index if exists ... on ...`, so re-running is safe even
  under concurrent drops.
- With `forceDrop: true`, a PK/unique constraint is dropped via
  `alter table ... drop constraint`. Note the engine still refuses to drop a
  primary key that foreign keys reference.
- Uses a transaction; no application lock (`drop index` takes a Sch-M lock).

---

## Examples

### Drop by name and table

```sql
exec m.drop_index @spec = N'{
  "name": "IX_Products_Code",
  "table": "sales.Products"
}';
```

### Drop by name only (unique name)

```sql
exec m.drop_index @spec = N'{ "name": "IX_Products_Code_Unique" }';
```

### Drop by columns (no need to know the index name)

```sql
exec m.drop_index @spec = N'{
  "table": "sales.Products",
  "columns": [ "Code" ]
}';
```

### Preview without dropping

```sql
exec m.drop_index @spec = N'{
  "name": "IX_Products_Code",
  "table": "sales.Products",
  "dryRun": true
}';
```

---

## Errors

On error, no row is returned; the procedure `throw`s with one of these states:

| State | Meaning |
|-------|---------|
| `50000` | Invalid `@spec` (neither `name` nor `columns` supplied, `name` and `columns` mutually exclusive, `columns` without `table`, invalid sort order, `columns`/`name` match more than one index, or PK/unique constraint without `forceDrop`) |

## Convergence

Convergent. Dropping an already-missing index is a no-op; re-running is safe.

---

## Related

- [`create_index`](create_index.md) — create or sync an index
- [`index_exists`](index_exists.md) — check an index by name
- [`drop_table`](drop_table.md) — drop a table (and its indexes)