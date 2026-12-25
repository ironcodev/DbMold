# `index_info`

Returns detailed information for the indexes of a table in the current
database, one row per index. The same result is also available through the
`ix_info` alias.

---

## Signature

```sql
create or alter function index_info
(
    @table nvarchar(4000),
    @name  nvarchar(4000)
)
returns @result table
```

Alias:

```sql
create or alter function ix_info
(
    @table nvarchar(4000),
    @name  nvarchar(4000)
)
returns table
```

`ix_info` returns `select * from m.index_info(@table, @name)`.

| Parameter | Type             | Description                                            |
|-----------|------------------|--------------------------------------------------------|
| `@table`  | `nvarchar(4000)` | Table reference and optional column list. See "Input formats". |
| `@name`   | `nvarchar(4000)` | Optional index name. Empty/null means no name filter.  |

**Returns:** a table with one row per matching index.

| Column                        | Type            | Description                                                                 |
|-------------------------------|-----------------|-----------------------------------------------------------------------------|
| `object_id`                   | `int`           | Parent table object id.                                                     |
| `db`                          | `sysname`       | Current database name.                                                      |
| `schema_name`                 | `sysname`       | Parent schema name.                                                         |
| `table_name`                  | `sysname`       | Parent table name.                                                          |
| `index_id`                    | `int`           | Index id (`sys.indexes.index_id`).                                          |
| `index_name`                  | `sysname`       | Index name; null for unnamed indexes (such as a heap, which is excluded).   |
| `type`                        | `tinyint`       | Index type code from `sys.indexes`.                                         |
| `type_desc`                   | `nvarchar(60)`  | Index type description from `sys.indexes`.                                  |
| `is_unique`                   | `bit`           | Whether the index is unique.                                                |
| `is_primary_key`              | `bit`           | Whether the index backs a primary key constraint.                           |
| `is_unique_constraint`        | `bit`           | Whether the index backs a unique constraint.                                |
| `is_disabled`                 | `bit`           | Whether the index is disabled.                                              |
| `has_filter`                  | `bit`           | Whether the index has a filter predicate.                                   |
| `filter_definition`           | `nvarchar(max)` | Filter predicate definition, or null when unfiltered.                       |
| `fill_factor`                 | `tinyint`       | Fill factor from `sys.indexes`.                                             |
| `is_padded`                   | `bit`           | Pad-index flag.                                                             |
| `ignore_dup_key`              | `bit`           | Ignore duplicate key flag.                                                  |
| `allow_row_locks`             | `bit`           | Row-lock allowance flag.                                                    |
| `allow_page_locks`            | `bit`           | Page-lock allowance flag.                                                   |
| `optimize_for_sequential_key` | `bit`           | Sequential-key optimization flag; `0` before SQL Server 2019.               |
| `no_recompute`                | `bit`           | Statistics no-recompute flag from `sys.stats`.                              |
| `data_space_name`             | `sysname`       | Data space (filegroup) name from `sys.data_spaces`.                         |
| `data_compression`            | `tinyint`       | Partition compression value; null when partitions disagree.                |
| `key_columns`                 | `nvarchar(max)` | Ordered, quotename'd key column list; descending columns end with ` DESC`.  |
| `include_columns`             | `nvarchar(max)` | Ordered, quotename'd included column list, or null when there are none.     |

---

## Specification

### `@table` input formats

`@table` is parsed with `m.parse_column_names`, falling back to
`m.parse_table_name` for a table without a column list.

| Input                                     | Resolves to                 | Result                                              |
|-------------------------------------------|-----------------------------|-----------------------------------------------------|
| `null` or `''`                            | —                           | All user-table indexes in the current database.     |
| `'Products'`                              | `dbo.Products`              | All indexes on the table.                           |
| `'sales.Products'`                        | `sales.Products`            | All indexes on the table.                           |
| `'db.sales.Products'`                     | `db.sales.Products`         | All indexes on the table (current database only).   |
| `'[sales].[My.Table]'`                    | `sales.[My.Table]`          | All indexes on the table.                           |
| `'Products(Col1, Col2)'`                  | `dbo.Products`              | Indexes whose key columns match, in order.          |
| `'sales.Products(Col1 ASC, [Col2] DESC)'` | `sales.Products`            | Indexes whose key columns match, in order.          |
| `'Db.Schema.Products(Col1, Col2)'`        | `Db.Schema.Products`        | Indexes whose key columns match, in order.          |

### Column-list matching

- When `@table` includes a column list, only indexes whose `key_columns` match
  the list in order are returned.
- Each item is canonicalized with `quotename`; bracketed input such as
  `[Col2]` is accepted.
- `DESC` requires the index key column to be descending. Ascending keys carry
  no suffix, so an explicit `ASC` and an omitted sort both match ascending
  columns.
- The comparison lower-cases both the requested column list and the index key
  list, so column-name matching is case-insensitive.
- Included columns are not part of column-list matching.
- Plain table/column-list text is expected; this function does not accept a
  JSON column specification.

### `@name` matching

- `@name` is parsed with `m.parse_object_name`. A bare index name matches by
  index name across the candidate tables.
- If the parsed name carries an object, schema, or database qualifier, those
  parts constrain the match as well; a database qualifier must equal the
  current database (`db_name()`).
- When `@table` and `@name` are both supplied, both filters must match.
- An empty or null `@name` removes the name filter.

---

## Behavior

- Reads catalog metadata from the current database only.
- Returns user-table indexes only (`sys.objects.type = 'U'`).
- Excludes heaps (`index_id = 0`) and hypothetical indexes.
- Constraint-backed indexes (primary key and unique constraint) are included;
  use `is_primary_key` and `is_unique_constraint` to distinguish them.
- `key_columns` is built from `sys.index_columns` rows with
  `is_included_column = 0` and `key_ordinal > 0`, ordered by `key_ordinal`.
  Each name is wrapped with `quotename`, and descending key columns get a
  trailing ` DESC`; ascending columns have no suffix.
- `include_columns` is built from `sys.index_columns` rows with
  `is_included_column = 1`, ordered by `index_column_id`, and each name is
  wrapped with `quotename`. It is null when the index has no included columns.
- `data_compression` comes from `sys.partitions`; it is null when the index's
  partitions report different compression values. Otherwise it is the
  `tinyint` value (for example, `0` = NONE, `1` = ROW, `2` = PAGE).
- `no_recompute` comes from `sys.stats` for the matching index/stat id.
- `optimize_for_sequential_key` reads `sys.indexes.optimize_for_sequential_key`
  on SQL Server 2019+; on older versions it is emitted as `0`. The function
  body is built through dynamic SQL in an `exec` wrapper so the 2019+ column is
  only referenced on servers that have it.
- Unresolved table, column-list, or index-name filters produce an empty result
  set rather than an error.
- `ix_info` is a thin table-valued wrapper returning the same columns and rows.

---

## Convergence

Pure read — safe to call any number of times.

---

## Errors

None. Unresolved inputs return no rows; the function does not `throw`.

---

## Examples

```sql
-- all indexes on a table
select * from m.index_info(N'sales.Products', null);

-- one index by name on a table
select * from m.index_info(N'sales.Products', N'IX_Products_Code');

-- indexes whose key columns match in order
select * from m.index_info(N'sales.Products(Code ASC, [OrderDate] DESC)', null);

-- find matching indexes across the current database
select * from m.index_info(null, N'IX_Products_Code');

-- all indexes in the current database
select * from m.index_info(null, null);

-- alias with the same result
select * from m.ix_info(N'sales.Products', null);
```

---

## Related

- [`index_exists`](index_exists.md) — check whether a matching index exists
- [`index_filter_equals`](index_filter_equals.md) — compare normalized index filter specifications
- [`create_index`](create_index.md) — create or sync an index
- [`drop_index`](drop_index.md) — drop an index
