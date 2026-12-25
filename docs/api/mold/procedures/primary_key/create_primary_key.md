# `create_primary_key`

Creates or converges the primary key of a table from a JSON specification.
Idempotent: re-running the same spec is safe.

A table has at most **one** primary key, so the primary key is identified by its
**table**, not by its constraint name. A supplied `name` is compared like any other
attribute; when it differs the constraint is renamed by dropping and re-adding it.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure create_primary_key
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
  "name":      "PK_products_id",
  "table":     "products",
  "columns":   [ "id" ],
  "clustered": true,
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
| `name`      | string           | no       | derived | Constraint name. Defaults to `PK_<table>_<col1>X<col2>…`.          |
| `table`     | string           | yes      | —       | Table: `Tbl`, `Schema.Tbl`, or `Db.Schema.Tbl`.                    |
| `columns`   | array            | yes      | —       | Key columns; each is `"name"` or `{"name":"…","sort":"asc"/"desc"}`. |
| `clustered` | boolean          | no       | `true`  | Clustered primary key.                                             |
| `filegroup` | string           | no       | inherit | Target filegroup; omit to inherit the table's filegroup.           |
| `rebuild`   | boolean          | no       | `false` | Force a drop + re-add even when the definition already matches.    |
| `dryRun`    | boolean          | no       | `false` | Generate SQL without executing it.                                 |
| `timeout`   | integer          | no       | `10000` | App-lock timeout in ms.                                            |

When `name` is omitted, the constraint name is derived as
`PK_<table>_<col1>X<col2>…` and truncated to 128 characters with a
`_` + 8 hex characters of `HASHBYTES('SHA2_256', <base>)` suffix when too long.

### `options`

| Property                        | Type    | Default | Description                                        |
|---------------------------------|---------|---------|----------------------------------------------------|
| `fillfactor`                    | integer | `0`     | `0` = server default (100).                        |
| `pad_index`                     | boolean | `false` | `PAD_INDEX`.                                       |
| `statistics_norecompute`        | boolean | `false` | `STATISTICS_NORECOMPUTE`.                          |
| `sort_in_tempdb`                | boolean | `false` | `SORT_IN_TEMPDB`.                                  |
| `ignore_dup_key`                | boolean | `false` | `IGNORE_DUP_KEY`.                                  |
| `online`                        | boolean | `false` | `ONLINE` (Enterprise/Developer only).              |
| `allow_row_locks`               | boolean | `true`  | `ALLOW_ROW_LOCKS`.                                 |
| `allow_page_locks`              | boolean | `true`  | `ALLOW_PAGE_LOCKS`.                                |
| `optimize_for_sequential_key`   | boolean | `false` | `OPTIMIZE_FOR_SEQUENTIAL_KEY` (SQL Server 2019+).  |
| `data_compression`              | string  | `NONE`  | `NONE` (default, omit clause) · `ROW` · `PAGE`.    |

---

## Behavior

- **Absent primary key** → `alter table … add constraint …` (`CREATED`).
- **Present & identical** → `NO CHANGE` (unless `rebuild: true`).
- **Present & different** → `drop constraint` + `add constraint` in the same
  transaction (`ALTERED`).

The primary key is keyed by its **table**. When `name` is omitted, an existing
constraint is not renamed just because its columns or options changed; the existing
name is kept on the converge path. A supplied `name` is compared, so a different
name renames the constraint.

### Validation

- `table` and a non-empty `columns` array are required.
- Every key column must exist on the table, cannot be nullable, and cannot be
  listed twice.
- `sort` must be `asc` or `desc`.
- `data_compression` must be `NONE`, `ROW`, or `PAGE`; `fillfactor` must be `0` or `1..100`.
- If the resolved name collides with any constraint or index on the table, the call raises.

### Convergence notes

- Compared attributes: key columns and their sort order, `fillfactor` (existing `0`
  is treated as `100`), `pad_index`, `ignore_dup_key`, `allow_row_locks`,
  `allow_page_locks`, `optimize_for_sequential_key`, `statistics_norecompute`,
  `data_compression`, the filegroup when supplied, a disabled index, and `name`
  when supplied.
- Clustered ↔ nonclustered changes are **refused** (`50010`) rather than converged:
  a drop + re-add would silently decide the table's clustering.
- A foreign key that references this primary key blocks the converge (`50010`)
  before any drop is attempted.
- Only catalog-visible attributes participate in convergence. `sort_in_tempdb` and
  `online` are **build-time-only** (SQL Server does not store them), so they are applied
  only when the constraint is actually created or rebuilt — they never, by themselves,
  trigger a rebuild.
- `data_compression: "NONE"` is the default and means "no compression, do not
  specify it"; it does **not** participate in convergence. `ROW` and `PAGE` are
  compared and applied on create/rebuild.
- `rebuild: true` forces the drop + re-add even when unchanged.

---

## Examples

### Add a clustered primary key

```sql
exec m.create_primary_key @spec = N'{
  "table": "sales.Products",
  "columns": [ "Id" ]
}';
```

### Add a composite nonclustered primary key

```sql
exec m.create_primary_key @spec = N'{
  "name": "PK_Products_Tenant_Code",
  "table": "sales.Products",
  "columns": [
    "TenantId",
    { "name": "Code", "sort": "desc" }
  ],
  "clustered": false
}';
```

### Rename the constraint

```sql
exec m.create_primary_key @spec = N'{
  "name": "PK_Products_Id",
  "table": "sales.Products",
  "columns": [ "Id" ]
}';
```

### Preview without changing anything

```sql
exec m.create_primary_key @spec = N'{
  "table": "sales.Products",
  "columns": [ "Id" ],
  "dryRun": true
}';
```

---

## Errors

On error, no row is returned; the procedure `throw`s with one of these states:

| State | Meaning |
|-------|---------|
| `50000` | Invalid `@spec` (missing `table`/`columns`, bad option, bad enum, invalid sort order, unknown/duplicate/nullable key column) |
| `50001` | Target table does not exist |
| `50003` | Could not acquire app lock within timeout |
| `50010` | Cannot converge: clustered-ness differs, the requested name is already taken on the table, or a foreign key references the PK |
| `50011` | The table already has a clustered index (clustered PK requested) |
| `50020` | Caller transaction is not committable |

## Convergence

Convergent. Creating an already-matching primary key is a no-op; re-running is safe.

---

## Related

- [`drop_primary_key`](drop_primary_key.md) — drop a table's primary key
- [`primary_key_info`](primary_key_info.md) — inspect the primary key
- `primary_key_exists` — check a primary key by its key columns
- [`create_table`](create_table.md) — create or sync a table
