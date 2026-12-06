# `create_unique_constraint`

Creates or converges a `UNIQUE` constraint on a table from a JSON
specification. Idempotent: re-running the same `@spec` is safe.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure create_unique_constraint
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
  "name":       "UQ_products_code",
  "table":      "products",
  "definition": [ "code", {"name": "price", "sort": "desc"} ],
  "clustered":  false,
  "filegroup":  "primary",
  "rebuild":    false,
  "dryRun":     false,
  "timeout":    10000,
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

| Property     | Type      | Required | Default | Description                                  |
|--------------|-----------|----------|---------|----------------------------------------------|
| `name`       | string    | no       | `UQ_<table>_<col1>X<col2>…` | Constraint name; the default is truncated to 128 chars with a `_` + 8-hex-char hash suffix when too long. |
| `table`      | string    | yes      | —       | Table: `Tbl`, `Schema.Tbl`, or `Db.Schema.Tbl`. |
| `definition` | array     | yes      | —       | Non-empty key columns; each is `"name"` or `{"name":"…","sort":"asc"/"desc"}`. |
| `clustered`  | boolean   | no       | `false` | `true` creates a clustered unique constraint. |
| `filegroup`  | string    | no       | —       | Omit to inherit the table's filegroup.       |
| `rebuild`    | boolean   | no       | `false` | Force the drop + re-add even when unchanged. |
| `dryRun`     | boolean   | no       | `false` | Generate SQL without executing it.           |
| `timeout`    | integer   | no       | `10000` | App-lock timeout in milliseconds.            |

`options`: `fillfactor` (1–100, `0` = server default), `data_compression`
(`NONE` · `ROW` · `PAGE`), and the boolean index options shown above.
`ignore_dup_key` is allowed — the constraint is unique.

---

## Behavior

- The current state is read in one catalog query (`sys.key_constraints` left
  joined to `sys.indexes` on the constraint's unique index).
- Absent constraint → it is created. The generated DDL is:

  ```sql
  alter table [dbo].[products] add constraint [UQ_products_code]
      unique nonclustered ([code]) with (<options>) on [primary];
  ```

  The emitted recommendation order is `unique nonclustered` / `unique
  clustered`.
- `dryRun: true` returns the DDL instead of executing it.
- Takes an exclusive application lock on the table and owns a transaction (or a
  savepoint inside the caller's transaction).
- A `clustered` constraint is refused with `50011` when the table already has a
  clustered index.

---

## Convergence

- Keyed by constraint **name** (explicit or derived). A differently named
  unique constraint on the same columns is not matched.
- Present and identical in key columns (including sort order),
  clustered-ness, `fillfactor`, `pad_index`, `ignore_dup_key`,
  `allow_row_locks`, `allow_page_locks`, `optimize_for_sequential_key`,
  `statistics_norecompute` and `data_compression` → `NO CHANGE`.
- Present and different, `rebuild: true`, or a disabled constraint →
  `alter table … drop constraint <name>;` followed by the add statement, in the
  same transaction → `ALTERED`.
- `sort_in_tempdb` and `online` are build-time only and never trigger a
  rebuild. `data_compression: "NONE"` is the default and never participates;
  it never emits a clause.
- A clustered ↔ nonclustered mismatch is refused with `50010`: the re-add
  would silently decide the table's clustering, so drop the constraint
  manually instead. A `filegroup` mismatch is converged like any other option.

---

## Errors

| Number  | Meaning                                                        |
|---------|----------------------------------------------------------------|
| `50000` | Invalid `@spec`: bad JSON, missing `table`, `definition` not a non-empty array, invalid sort order, unknown or duplicate column, bad option value or enum. |
| `50001` | Target table does not exist.                                   |
| `50003` | Could not acquire the app lock within `timeout`.               |
| `50010` | Existing object cannot be converged: the name is a primary key, a plain index or another constraint type, or the clustered-ness differs. |
| `50011` | The table already has a clustered index (clustered constraint requested and no such constraint exists). |
| `50020` | The caller transaction is not committable.                     |

---

## Examples

### Create a nonclustered unique constraint

```sql
exec m.create_unique_constraint @spec = N'{
  "name": "UQ_products_code",
  "table": "sales.Products",
  "definition": [ "Code" ]
}';
```

### Composite key with a descending column, using the default name

```sql
exec m.create_unique_constraint @spec = N'{
  "table": "sales.Products",
  "definition": [ "Code", {"name": "Price", "sort": "desc"} ]
}';
```

### Create a clustered unique constraint with options

```sql
exec m.create_unique_constraint @spec = N'{
  "name": "UQ_products_code",
  "table": "sales.Products",
  "definition": [ "Code" ],
  "clustered": true,
  "options": { "fillfactor": 80, "data_compression": "PAGE" }
}';
```

### Preview without executing

```sql
exec m.create_unique_constraint @spec = N'{
  "name": "UQ_products_code",
  "table": "sales.Products",
  "definition": [ "Code" ],
  "dryRun": true
}';
```

---

## Idempotency

Convergent. Re-running the same spec returns `NO CHANGE` and changes nothing;
a changed spec is applied atomically (drop + re-add in one transaction), so a
failed re-add restores the original constraint.

---

## Related

- [`create_index`](create_index.md) — create or sync an index
- [`create_foreign_key`](create_foreign_key.md) — create or sync a foreign key
- [`drop_index`](drop_index.md) — drop an index (use `forceDrop` for a unique constraint)
