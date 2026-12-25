# `primary_key_summary`

Returns one compact summary row per primary key, or an empty result set if the
specified primary key does not exist.

`pk_summary` is an alias with identical behavior.

---

## Signature

```sql
create or alter function primary_key_summary
(
    @pk_name $(SchemaName).object_name
)
returns table
```

| Parameter  | Type                        | Description                                      |
|------------|-----------------------------|--------------------------------------------------|
| `@pk_name` | `$(SchemaName).object_name` | Primary key reference. See "Input formats".      |

**Returns:** a table with one row per matching primary key.

| Column            | Type            | Description                                                                                   |
|-------------------|-----------------|-----------------------------------------------------------------------------------------------|
| `object_id`       | `int`           | Object id of the primary-key constraint.                                                      |
| `constraint_name` | `sysname`       | Primary-key constraint name.                                                                  |
| `table`           | `nvarchar(max)` | Quotename'd, fully qualified table reference via `quote_name`.                                |
| `columns`         | `nvarchar(max)` | Quotename'd, comma+space separated key column list ordered by `key_ordinal`; descending columns carry a trailing ` DESC` marker. |
| `index_id`        | `int`           | Id of the backing index.                                                                      |
| `type_desc`       | `nvarchar(60)`  | Index type description.                                                                       |
| `disabled`        | `bit`           | 1 when the backing index is disabled.                                                         |
| `fill_factor`     | `tinyint`       | Index fill factor.                                                                            |
| `options`         | `nvarchar(max)` | JSON-style text of index options. See "Behavior".                                            |
| `filegroup`       | `sysname`       | Data space (`filegroup`) name.                                                                |
| `compression`     | `tinyint`       | Data compression: `0` = NONE, `1` = ROW, `2` = PAGE; `null` when the index's partitions disagree. |

---

## Input formats

`@pk_name` accepts the same forms as `primary_key_info`:

| Input                      | Resolves to                              |
|----------------------------|------------------------------------------|
| `'PK_Products'`            | `{db_name()}.dbo.PK_Products`            |
| `'Schema.PK_Products'`     | `{db_name()}.Schema.PK_Products`         |
| `'Db.Schema.PK_Products'`  | `{db_name()}.Db.Schema.PK_Products`      |
| `'[keys].[PK.Products]'`   | `{db_name()}.keys.[PK.Products]`         |

---

## Behavior

- Built directly on `primary_key_info`; each returned row maps to a
  `primary_key_info` row.
- Only `sys.key_constraints` rows of type `'PK'` participate.
- `columns` is a quotename'd, comma+space separated list ordered by
  `key_ordinal`; descending key columns carry a trailing `' DESC'` marker.
- `options` is a JSON-style object with boolean values (lower-case `true` /
  `false`) for: `padded`, `ignore_dup_key`, `allow_row_locks`,
  `allow_page_locks`, `optimize_for_sequential_key`, and `no_recompute`.
- `no_recompute` comes from `sys.stats` (`statistics_norecompute`) on the
  primary key's backing index.
- `compression` is `null` when the index's partitions disagree, and otherwise
  is the value from `sys.partitions` (`0` = NONE, `1` = ROW, `2` = PAGE).
- Catalog metadata is read from the current database only; cross-database
  references are not supported.
- Returns no rows when the primary key does not exist.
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
select * from m.primary_key_summary(N'dbo.PK_Products');

select constraint_name, [table], columns, [options]
from m.pk_summary(N'sales.PK_Orders');
```

---

## Related

- [`primary_key_info`](primary_key_info.md) — detailed primary-key metadata
- [`primary_key_exists`](primary_key_exists.md) — check whether a primary key exists
- [`create_primary_key`](create_primary_key.md) — create or converge a primary key
- [`drop_primary_key`](drop_primary_key.md) — drop a primary key
