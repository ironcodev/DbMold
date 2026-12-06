# `check_constraint_exists`

Returns whether a **check constraint** matching the given filters exists on a
table in the current database.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter function check_constraint_exists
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
| `@definition` | `nvarchar(max)`  | Raw CHECK expression, e.g. `N'Age >= 0'`.          |
| `@name`       | `sysname`        | Check-constraint name.                             |

**Returns:** `bit` — `1` if a matching check constraint exists, `0` otherwise.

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
| given         | —       | `1` if any check constraint has an equal definition.   |
| —             | given   | `1` if a check constraint with that name exists.       |
| given         | given   | `1` if a single check constraint matches **both**.     |
| —             | —       | `1` if the table has at least one check constraint.    |

`@definition` is a raw CHECK expression string, not JSON. It is compared with
`_normalize_check_expression(cc.definition) = _normalize_check_expression(@definition)`,
so whitespace, identifier brackets/quotes, parentheses and letter case do not
affect the match. An empty or whitespace-only `@definition` is treated as
"no definition filter".

| Situation                          | Result |
|------------------------------------|--------|
| `@table` is null/empty             | `0`    |
| Table does not exist               | `0`    |
| `@definition` matches nothing      | `0`    |
| No check constraint matches        | `0`    |

> Only rows in `sys.check_constraints` are considered. A `DEFAULT` or
> `FOREIGN KEY` constraint with the same name never satisfies this predicate.

The function never raises. The comparison is **structural, not semantic**:
expressions that differ only in formatting compare equal, and grouping
parentheses are collapsed (e.g. `a and (b or c)` vs `(a and b) or c`), so a
caller must accept that edge case. Because a scalar UDF cannot use dynamic SQL
to inspect another database, a specification for another database yields `0`;
temp tables (`#t`) therefore always yield `0`.

---

## Examples

### By name

```sql
if m.check_constraint_exists('sales.Products', null, 'CK_Products_Price') = 1
    print 'Check constraint exists.';
```

### By definition

```sql
if m.check_constraint_exists('sales.Products', N'Price > 0', null) = 1
    print 'A check on Price > 0 exists.';
```

### By name and definition

```sql
if m.check_constraint_exists('sales.Products', N'Price > 0', 'CK_Products_Price') = 1
    print 'The named check constraint matches the definition.';
```

### Any check constraint

```sql
if m.check_constraint_exists('sales.Products', null, null) = 1
    print 'The table has at least one check constraint.';
```

---

## Idempotency

Pure read — safe to call any number of times.

---

## Related

- [`unique_constraint_exists`](unique_constraint_exists.md) — check a unique constraint
- [`table_exists`](table_exists.md) — check a table
