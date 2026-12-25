# `index_summary`

Returns one compact summary row per index, matched by index name, by table,
or by table and key-column list, or an empty result set if nothing matches.

`ix_summary` is an alias with identical behavior.

---

## Signature

```sql
create or alter function index_summary
(
    @table nvarchar(4000),
    @name  nvarchar(4000)
)
returns table
```

| Parameter | Type             | Description                                        |
|-----------|------------------|----------------------------------------------------|
| `@table`  | `nvarchar(4000)` | Table reference.                                   |
| `@name`   | `nvarchar(4000)` | Index name, table name, or table + columns. See "Input formats". |

**Returns:** a table with one row per matching index.

| Column            | Type            | Description                                                                 |
|-------------------|-----------------|-----------------------------------------------------------------------------|
| `object_id`       | `int`           | Parent table object id.                                                     |
| `index_name`      | `sysname`       | Index name.                                                                 |
| `table`           | `nvarchar(max)` | Quoted, schema-qualified table name (via `quote_name`).                     |
| `columns`         | `nvarchar(max)` | Quoted key-column list ordered by `key_ordinal`; descending keys carry ` DESC`. |
| `include_columns` | `nvarchar(max)` | Quoted INCLUDE-column list ordered by `index_column_id`; `null` when none.  |
| `index_id`        | `int`           | Index id.                                                                   |
| `type_desc`       | `nvarchar(60)`  | Index type description.                                                     |
| `disabled`        | `bit`           | `is_disabled` flag.                                                         |
| `fill_factor`     | `tinyint`       | Fill factor.                                                                |
| `options`         | `nvarchar`      | JSON object of catalog-visible index options.                               |
| `filegroup`       | `sysname`       | Data space name.                                                            |
| `compression`     | `tinyint`       | `data_compression`; `null` when the index's partitions disagree.            |

---

## Specification

`@name` accepts the following forms:

### Index name

| Input                         | Resolves to                                  |
|-------------------------------|----------------------------------------------|
| `'IX_Products_Code'`          | `{db_name()}.dbo.IX_Products_Code`           |
| `'Schema.IX_Products_Code'`   | `{db_name()}.Schema.IX_Products_Code`        |
| `'Db.Schema.IX_Products_Code'`| `Db.Schema.IX_Products_Code`                 |
| `'[sales].[IX.My.Index]'`     | `{db_name()}.sales.[IX.My.Index]`            |

### Table (all indexes)

| Input                | Resolves to            |
|----------------------|------------------------|
| `'Table'`            | `dbo.Table`            |
| `'Schema.Table'`     | `Schema.Table`         |
| `'Db.Schema.Table'`  | `Db.Schema.Table`      |
| `'[sales].[My.Table]'` | `sales.[My.Table]`   |

### Table + columns

| Input                             | Meaning                                         |
|-----------------------------------|-------------------------------------------------|
| `'Table(Col1, Col2)'`             | Indexes whose key columns match.                |
| `'Table(Col1 ASC, [Col2] DESC)'`  | Indexes whose key columns match, with direction.|

### `options` JSON keys

`unique`, `primary_key`, `unique_constraint`, `padded`, `ignore_dup_key`,
`allow_row_locks`, `allow_page_locks`, `optimize_for_sequential_key`,
`no_recompute`, `has_filter`, `filter_definition` (string or `null`).

---

## Behavior

- Built on `index_info`; each returned row maps directly to an `index_info`
  row.
- Heaps (`index_id = 0`) and hypothetical indexes are excluded.
- Constraint-backed indexes are included.
- `columns` is a `quotename`'d, comma+space separated list ordered by
  `key_ordinal`; descending key columns carry a trailing ` DESC` marker.
- `include_columns` is a `quotename`'d, comma+space separated list ordered by
  `index_column_id`; `null` when the index has no INCLUDE columns.
- `options` is a JSON object of the catalog-visible index options.
- `compression` is `null` when the index's partitions disagree, and is the
  `tinyint` from `sys.partitions` otherwise (`0` = NONE, `1` = ROW,
  `2` = PAGE).
- Catalog metadata is read from the current database only.
- Returns no rows when no index matches.
- Never raises.

---

## Convergence

Pure read — safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select * from m.index_summary(null, N'IX_Products_Code');

select * from m.ix_summary(N'sales.Products', null);

select index_name, columns, include_columns, compression
from m.index_summary(N'sales.Products', N'sales.Products(Code, [CreatedAt] DESC)');

select index_name, options
from m.index_summary(null, N'UQ_Products_Code');
```

---

## Related

- [`index_info`](index_info.md) — detailed index metadata
- [`index_exists`](index_exists.md) — check whether an index exists
- [`unique_constraint_summary`](../unique_constraint/unique_constraint_summary.md) — unique-constraint summary
- [`quote_name`](../quote_name.md) — identifier quoting helper
