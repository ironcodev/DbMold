# `create_index`

Creates or converges a b-tree index on a table from a JSON specification.
Idempotent: re-running the same spec is safe.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure create_index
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
  "name":      "IX_products_code",
  "table":     "products",
  "columns":   [ "code" ],
  "include":   [ "price" ],
  "unique":    false,
  "clustered": false,
  "filter":    "code is not null",
  "filegroup": "primary",
  "rebuild":   false,
  "dryRun":    false,
  "timeout":   10000,
  "options": {
    "fillfactor": 0,
    "pad_index": false,
    "statistics_norecompute": false,
    "sort_in_tempdb": false,
    "ignore_dup_key": false,
    "online": false,
    "allow_row_locks": true,
    "allow_page_locks": true,
    "optimize_for_sequential_key": false,
    "data_compression": "NONE"
  }
}
```

### Top-level properties

| Property    | Type             | Required | Default | Description                                                        |
|-------------|------------------|----------|---------|--------------------------------------------------------------------|
| `name`      | string           | no       | derived | Index name. Defaults to `IX_<table>_<col1>X<col2>…`.               |
| `table`     | string           | yes      | —       | Table: `Tbl`, `Schema.Tbl`, or `Db.Schema.Tbl`.                    |
| `columns`   | array            | yes      | —       | Key columns; each is `"name"` or `{"name":"…","sort":"asc"/"desc"}`. |
| `include`   | string[]         | no       | —       | `INCLUDE` columns (nonclustered only).                             |
| `unique`    | boolean          | no       | `false` | Unique index.                                                      |
| `clustered` | boolean          | no       | `false` | Clustered index.                                                   |
| `filter`    | string           | no       | —       | Filtered-index `where` predicate.                                  |
| `filegroup` | string           | no       | inherit | Target filegroup; omit to inherit the table's filegroup.           |
| `rebuild`   | boolean          | no       | `false` | Force a rebuild even when the definition already matches.          |
| `dryRun`    | boolean          | no       | `false` | Generate SQL without executing it.                                 |
| `timeout`   | integer          | no       | `10000` | App-lock timeout in ms.                                            |

### `options`

| Property                        | Type    | Default | Description                                        |
|---------------------------------|---------|---------|----------------------------------------------------|
| `fillfactor`                    | integer | `0`     | `0` = server default (100).                        |
| `pad_index`                     | boolean | `false` | `PAD_INDEX`.                                       |
| `statistics_norecompute`        | boolean | `false` | `STATISTICS_NORECOMPUTE`.                          |
| `sort_in_tempdb`                | boolean | `false` | `SORT_IN_TEMPDB`.                                  |
| `ignore_dup_key`                | boolean | `false` | `IGNORE_DUP_KEY` (requires `unique`).              |
| `online`                        | boolean | `false` | `ONLINE` (Enterprise/Developer only).              |
| `allow_row_locks`               | boolean | `true`  | `ALLOW_ROW_LOCKS`.                                 |
| `allow_page_locks`              | boolean | `true`  | `ALLOW_PAGE_LOCKS`.                                |
| `optimize_for_sequential_key`   | boolean | `false` | `OPTIMIZE_FOR_SEQUENTIAL_KEY` (SQL Server 2019+).  |
| `data_compression`              | string  | `NONE`  | `NONE` (default, omit clause) · `ROW` · `PAGE`.    |

---

## Behavior

- **Absent** → `create` (`CREATED`).
- **Present & identical** → `NO CHANGE` (unless `rebuild: true`).
- **Present & different** → rebuild atomically via `with (DROP_EXISTING = on)` (`ALTERED`).

The index is keyed by its **name** (explicit, or the derived default). Two indexes with
different names are treated as different indexes; create_index does not detect
"same definition under a different name".

### Validation

- `table` and a non-empty `columns` array are required.
- Every key and include column must exist on the table.
- `include` is rejected on a `clustered` index.
- `ignore_dup_key` requires `unique: true`.
- `data_compression` must be `NONE`, `ROW`, or `PAGE`; `fillfactor` must be `0` or `1..100`.
- A column cannot be both a key and an include column.
- If the resolved name collides with a primary-key or unique-constraint index, the call raises.

### Convergence notes

- Only catalog-visible attributes participate in convergence. `sort_in_tempdb` and
  `online` are **build-time-only** (SQL Server does not store them), so they are applied
  only when the index is actually created or rebuilt — they never, by themselves, trigger
  a rebuild.
- `filter` is compared after stripping outer parentheses, brackets, and case
  (best-effort). Write bracket-quoted identifiers in the filter (e.g. `[code] is not null`)
  to match SQL Server's stored form exactly.
- `data_compression: "NONE"` is the default and means "no compression, do not
  specify it"; it does **not** participate in convergence (an existing compressed
  index is left alone). `ROW` and `PAGE` are compared and applied on create/rebuild.
- Clustered ↔ nonclustered and filegroup changes cannot be done with `DROP_EXISTING`;
  a mismatch raises rather than being silently ignored.
- A disabled index that otherwise matches is rebuilt (re-enabled).

---

## Examples

### Add a covering index

```sql
exec m.create_index @spec = N'{
  "table": "sales.Products",
  "columns": [ "Code" ],
  "include": [ "Price" ]
}';
```

### Add a unique filtered index

```sql
exec m.create_index @spec = N'{
  "name": "UX_Products_Code_active",
  "table": "sales.Products",
  "columns": [ "Code" ],
  "unique": true,
  "filter": "[DeletedAt] is null"
}';
```

### Preview without creating

```sql
exec m.create_index @spec = N'{
  "table": "sales.Products",
  "columns": [ { "name": "CreatedAt", "sort": "desc" }, "Id" ],
  "dryRun": true
}';
```

---

## Errors

On error, no row is returned; the procedure `throw`s with one of these states:

| State | Meaning |
|-------|---------|
| `50000` | Invalid `@spec` (missing `table`/`columns`, invalid column or include list, duplicate key column, bad option, bad enum, invalid sort order) |
| `50001` | Target table does not exist |
| `50003` | Could not acquire app lock within timeout |
| `50010` | Existing index cannot be converged (clustered/filegroup/constraint) |
| `50011` | Table already has a clustered index |
| `50020` | Caller transaction is not committable |

## Convergence

Convergent. Creating an already-matching index is a no-op; re-running is safe.

---

## Related

- [`index_exists`](index_exists.md) — check an index by name
- [`create_table`](create_table.md) — create or sync a table
