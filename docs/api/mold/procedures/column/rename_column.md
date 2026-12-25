# `rename_column`

Renames a column from a JSON specification. Dependent computed columns are
saved, dropped and re-created with the new name; related constraint and index
names that contain the old column name are renamed too.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure rename_column
    @spec nvarchar(1000)
```

| Parameter | Type             | Description                              |
|-----------|------------------|------------------------------------------|
| `@spec`   | `nvarchar(1000)` | JSON specification. See "Specification". |

**Returns:** one row — `status`, `detail`.

| Column   | Type            | Description                                       |
|----------|-----------------|---------------------------------------------------|
| `status` | `nvarchar(20)`  | `RENAMED` · `NO CHANGE` · `DRY RUN`               |
| `detail` | `nvarchar(max)` | Human summary, or the SQL for a dry run.          |

On error, no row is returned; the procedure `throw`s instead.

---

## Specification

```json
{
  "from":    "sales.Products.Price",
  "to":      "RealPrice",
  "dryRun":  false,
  "timeout": 10000
}
```

| Property  | Type    | Required | Default | Description                                      |
|-----------|---------|----------|---------|--------------------------------------------------|
| `from`    | string  | yes      | —       | Full column reference.                           |
| `to`      | string  | yes      | —       | New column name (`sysname`, max 128 characters). |
| `dryRun`  | boolean | no       | `false` | Generate SQL without executing it.               |
| `timeout` | integer | no       | `10000` | App-lock timeout in ms.                          |

`from` accepts `Table.Column`, `Schema.Table.Column`,
`Db.Schema.Table.Column`, or `[sales].[My.Table].[My.Column]`.

---

## Behavior

- A missing table or column prints a warning and is a silent `NO CHANGE`; it
  does **not** raise. This is what makes re-running a rename script safe.
- A target column that already exists raises error `50000`.
- Computed columns that depend on the renamed column are saved (definition and
  `is_persisted`), dropped, and re-created after the rename with the new column
  name substituted in their definition. Persisted computed columns stay
  persisted.
- Check constraints that reference the renamed column are dropped and
  re-created (preserving their trusted/disabled state) because SQL Server
  otherwise refuses the rename with error `15336`.
- Related `default`, `check`, `foreign key`, `primary key`, `unique` and
  `index` names are renamed only when all of the following hold:
  - the object is related to the column,
  - the object is **not** system-named,
  - the old column name appears in the object name as a complete
    underscore-delimited token.
- Only the column token is replaced, so the project naming contract is
  preserved, e.g. `DF_Orders_Price` → `DF_Orders_RealPrice`,
  `IX_Orders_Price` → `IX_Orders_RealPrice`.
- A computed column that is indexed, or a check constraint that references a
  dependent computed column, blocks the operation with error `50010`; drop the
  index/constraint first.
- Owns a transaction and an application lock on the table.
- A `to` value longer than 128 characters raises error `50000`.
- A `to` value equal to the current column name (under the database collation)
  is a `NO CHANGE` no-op.
  
---

## Examples

### Rename a column

```sql
exec m.rename_column @spec = N'{
  "from": "sales.Products.Price",
  "to":   "RealPrice"
}';
```

### Preview the generated SQL

```sql
exec m.rename_column @spec = N'{
  "from":   "sales.Products.Price",
  "to":     "RealPrice",
  "dryRun": true
}';
```

### Rename a column used by computed columns

Given `Total as (Price * Qty) persisted`, the procedure drops `Total`, renames
`Price`, and re-creates `Total as (RealPrice * Qty) persisted`:

```sql
exec m.rename_column @spec = N'{
  "from": "sales.Products.Price",
  "to":   "RealPrice"
}';
```

---

## Errors

On error, no row is returned; the procedure `throw`s with one of these states:

| State | Meaning |
|-------|---------|
| `50000` | Invalid `@spec` (missing/invalid `from`, missing/invalid `to`, `to` exceeds 128 characters, cross-database reference, target column already exists) |
| `50003` | Could not acquire app lock within timeout |
| `50010` | Dependency block (indexed computed column, check constraint on computed column, dependent computed column, name collision, or renamed object name exceeds 128 characters) |
| `50020` | Caller transaction is not committable |

## Convergence

The rename itself is a one-way operation: after it succeeds, `from` no longer
exists, so re-running the same call is a `NO CHANGE` warning and a no-op. A
`dryRun` call never changes the schema.

---

## Related

- [`create_column`](create_column.md) — create or sync a column
- [`drop_column`](drop_column.md) — drop a column
- [`column_exists`](column_exists.md) — check a column
