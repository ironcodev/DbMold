# `index_exists`

Returns whether a b-tree index with the given name exists on a table in
the current database.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
CREATE OR ALTER FUNCTION index_exists
(
    @table      nvarchar(1035),
    @index_name sysname
)
RETURNS bit
```

| Parameter     | Type             | Description                                |
|---------------|------------------|--------------------------------------------|
| `@table`      | `nvarchar(1035)` | Table reference. See "Input formats".      |
| `@index_name` | `sysname`        | Name of the index to look for.             |

**Returns:** `bit` — `1` if the index exists, `0` otherwise.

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

## Behavior details

| Situation                                  | Result |
|--------------------------------------------|--------|
| `@table` or `@index_name` is NULL/empty    | `0`    |
| Table does not exist                       | `0`    |
| Index does not exist                       | `0`    |
| Index exists (including PK/unique constraint backing index) | `1` |

> Constraint-backed indexes (primary key / unique constraint) are also
> reported because they appear in `sys.indexes`. Use [`index_info`](../src/functions/index_info.sql)
> when you need to distinguish them.

---

## Examples

```sql
IF index_exists('sales.Products', 'IX_Products_Code') = 1
    PRINT 'Index exists.';
```

---

## Idempotency

Pure read — safe to call any number of times.

---

## Related

- [`create_index`](create_index.md) — create or sync an index
- [`table_exists`](table_exists.md) — check a table
