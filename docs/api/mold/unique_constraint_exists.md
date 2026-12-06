# `unique_constraint_exists`

Returns whether a **unique constraint** matching the given filters exists on a
table in the current database.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter function unique_constraint_exists
(
    @table      nvarchar(1035),
    @definition nvarchar(max) = null,
    @name       sysname = null
)
returns bit
```

| Parameter     | Type             | Description                                        |
|---------------|------------------|----------------------------------------------------|
| `@table`      | `nvarchar(1035)` | Table reference. See "Input formats".              |
| `@definition` | `nvarchar(max)`  | JSON array of key columns, e.g. `N'["Code"]'`.     |
| `@name`       | `sysname`        | Unique-constraint name.                            |

**Returns:** `bit` — `1` if a matching unique constraint exists, `0` otherwise.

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

| `@definition` | `@name` | Result                                                 |
|---------------|---------|--------------------------------------------------------|
| given         | —       | `1` if any unique constraint has those key columns.    |
| —             | given   | `1` if a unique constraint with that name exists.      |
| given         | given   | `1` if a unique constraint matches **both**.           |
| —             | —       | `1` if the table has at least one unique constraint.   |

`@definition` entries are each `"name"` or `{"name":"…","sort":"asc"/"desc"}` and must match the
constraint key in order and direction.

| Situation                          | Result |
|------------------------------------|--------|
| `@table` is null/empty             | `0`    |
| Table does not exist               | `0`    |
| `@definition` is invalid JSON      | `0`    |
| No unique constraint matches       | `0`    |

> Only `sys.key_constraints.type = 'UQ'` constraints are considered. A plain
> unique **index** (`is_unique_constraint = 0`) never satisfies this predicate —
> use [`index_exists`](index_exists.md) for indexes.

The function never raises: an invalid sort order in `@definition` simply fails
the match.

---

## Examples

### By name

```sql
if m.unique_constraint_exists('sales.Products', null, 'UQ_Products_Code') = 1
    print 'Unique constraint exists.';
```

### By definition

```sql
if m.unique_constraint_exists('sales.Products', N'["Code"]', null) = 1
    print 'A unique constraint on Code exists.';
```

### By definition with a descending key

```sql
if m.unique_constraint_exists('sales.Products', N'[{"name":"Code","sort":"desc"}]', null) = 1
    print 'A descending unique constraint on Code exists.';
```

---

## Idempotency

Pure read — safe to call any number of times.

---

## Related

- [`index_exists`](index_exists.md) — check any index (including unique indexes)
- [`index_info`](../src/functions/index_info.sql) — inspect an index
- [`table_exists`](table_exists.md) — check a table
