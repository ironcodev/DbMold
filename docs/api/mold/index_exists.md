# `index_exists`

Returns whether an index matching the given filters exists on a table in the
current database.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter function index_exists
(
    @table      nvarchar(1035),
    @columns    nvarchar(max) = null,
    @index_name sysname = null
)
returns bit
```

| Parameter     | Type             | Description                                     |
|---------------|------------------|-------------------------------------------------|
| `@table`      | `nvarchar(1035)` | Table reference. See "Input formats".           |
| `@columns`    | `nvarchar(max)`  | JSON array of key columns, e.g. `N'["Code"]'`.  |
| `@index_name` | `sysname`        | Index name.                                     |

**Returns:** `bit` — `1` if a matching index exists, `0` otherwise.

---

## Input formats

| Input                    | Resolves to                |
|--------------------------|----------------------------|
| `'Products'`             | `dbo.Products`             |
| `'sales.Products'`       | `sales.Products`           |
| `'db.sales.Products'`    | `db.sales.Products`        |
| `'[sales].[My.Table]'`   | `sales.[My.Table]`         |

Only current-database user tables are recognized.

---

## Filters

| `@columns` | `@index_name` | Result                                          |
|------------|---------------|-------------------------------------------------|
| given      | —             | `1` if any index has those key columns.         |
| —          | given         | `1` if an index with that name exists.          |
| given      | given         | `1` if an index matches **both**.               |
| —          | —             | `1` if the table has at least one index.        |

`@columns` entries are each `"name"` or `{"name":"…","sort":"asc"/"desc"}` and must match the index key in
order and direction.

| Situation                          | Result |
|------------------------------------|--------|
| `@table` is null/empty             | `0`    |
| Table does not exist               | `0`    |
| No index matches the filters       | `0`    |

> Constraint-backed indexes (primary key / unique constraint) are also
> reported because they appear in `sys.indexes`. Use [`index_info`](../src/functions/index_info.sql)
> when you need to distinguish them.

---

## Examples

### By name

```sql
if index_exists('sales.Products', null, 'IX_Products_Code') = 1
    print 'Index exists.';
```

### By columns

```sql
if index_exists('sales.Products', N'["Code"]', null) = 1
    print 'An index on Code exists.';
```

---

## Idempotency

Pure read — safe to call any number of times.

---

## Related

- [`create_index`](create_index.md) — create or sync an index
- [`drop_index`](drop_index.md) — drop an index
- [`index_info`](../src/functions/index_info.sql) — inspect an index
- [`table_exists`](table_exists.md) — check a table
