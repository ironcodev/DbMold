# `create_column`

Creates or converges a single column on a table from a JSON specification.
Idempotent: re-running with the same spec is safe and produces no side effects.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure create_column
    @spec nvarchar(max)
```

| Parameter | Type             | Description                              |
|-----------|------------------|------------------------------------------|
| `@spec`   | `nvarchar(max)`  | JSON specification. See "Specification". |

**Returns:** one row — `status`, `detail`.

| Column   | Type            | Description                                              |
|----------|-----------------|----------------------------------------------------------|
| `status` | `nvarchar(20)`  | `CREATED` · `ALTERED` · `NO CHANGE` · `DRY RUN`          |
| `detail` | `nvarchar(max)` | Human summary, or the SQL that would run for a dry run.  |

On error, no row is returned; the procedure `throw`s instead.

---

## Specification

```json
{
  "table": "sales.Products",
  "name": "DiscountPrice",
  "type": "int",
  "nullable": true,
  "sparse": true,
  "identity": { "seed": 1, "increment": 1 },
  "default": "0",
  "default_name": "DF_Products_DiscountPrice",
  "computed": { "expression": "Qty * Price", "persisted": true },
  "dryRun": false,
  "timeout": 10000
}
```

| Property       | Type    | Required | Default | Description                                             |
|----------------|---------|----------|---------|---------------------------------------------------------|
| `table`        | string  | yes      | —       | Dotted table name (`sales.Products`).                   |
| `name`         | string  | yes      | —       | Column name.                                            |
| `type`         | string  | yes*     | —       | T-SQL type declaration, parsed by `parse_type`.         |
| `nullable`     | boolean | no       | `false` |                                                         |
| `sparse`       | boolean | no       | `false` |                                                         |
| `identity`     | object  | no       | —       | `{ "seed": 1, "increment": 1 }`.                        |
| `default`      | string  | no       | —       | SQL expression for the default.                         |
| `default_name` | string  | no       | —       | Constraint name for the default.                        |
| `computed`     | object  | no       | —       | `{ "expression": "...", "persisted": bool }`.           |
| `dryRun`       | boolean | no       | `false` | Generate SQL without executing it.                      |
| `timeout`      | integer | no       | `10000` | App-lock timeout in ms.                                 |

\* `type` is required unless `computed` is supplied. When `computed` is
supplied, `type` and the identity/sparse/default fields are ignored; the
computed `expression` and `persisted` flag are the contract.

`type` follows T-SQL declaration syntax and is parsed by `parse_type`:
`int`, `varchar(100)`, `decimal(18,2)`, `nvarchar(max)`, `datetime2(7)`, and a
trailing `?` marks the column nullable (`varchar(100)?`).

---

## Behavior

- **Column present** — converges supported type changes, nullability, sparse
  settings, and a supplied default:
  - Type changes are classified by `_column_type_change`; unsupported family
    changes/conversions are refused. Narrowing and `null` → `not null` changes
    check existing data. Unicode-to-non-Unicode changes require an explicit
    collate clause in `type`.
  - A default is added/replaced only when `default` is supplied; an omitted
    default is never touched (use `drop_default` to remove one).
  - Identity must match an existing column; it cannot be added to or removed
    from an existing column.
  - A computed expression and `persisted` flag must match an existing computed
    column; the formula cannot be changed.
- **Dependencies** are checked; blocking changes are refused.
- It uses an application lock on `create_column:db.schema.table` and is
  transaction-aware: it owns a transaction when standalone, or uses a savepoint
  inside a caller-owned transaction.

---

## Examples

### Add a nullable column

```sql
exec m.create_column @spec = N'{
  "table": "sales.Products",
  "name": "DiscountPrice",
  "type": "int",
  "nullable": true,
  "default": "0"
}';
```

### Add a not-null column with a named default

```sql
exec m.create_column @spec = N'{
  "table": "sales.Products",
  "name": "Code",
  "type": "varchar(20)",
  "default": "''x''",
  "default_name": "DF_Products_Code"
}';
```

### Add an identity column

```sql
exec m.create_column @spec = N'{
  "table": "sales.Products",
  "name": "Id",
  "type": "int",
  "identity": { "seed": 1, "increment": 1 }
}';
```

### Add a persisted computed column

```sql
exec m.create_column @spec = N'{
  "table": "sales.Products",
  "name": "Total",
  "computed": { "expression": "Qty * Price", "persisted": true }
}';
```

---

## Errors

On error, no row is returned; the procedure `throw`s with one of these states:

| State | Meaning |
|-------|---------|
| `50000` | Invalid `@spec` (missing `table`/`name`/`type` or computed expression, nullable conflict, identity nullable, sparse not nullable) |
| `50001` | Target table does not exist, or cross-database operation attempted |
| `50002` | Invalid type declaration, or nullable conflict (explicit `nullable: false` but `type` has `?`) |
| `50003` | Could not acquire app lock within timeout |
| `50010` | Column has a blocking dependency |
| `50011` | Existing column is IDENTITY; cannot convert |
| `50012` | Existing column is not IDENTITY; cannot convert |
| `50013` | Existing column is computed; cannot convert |
| `50014` | Existing column is not computed; cannot convert |
| `50015` | Computed expression differs from existing column |
| `50016` | Type change is forbidden (different family or unsupported) |
| `50017` | Existing rows would not fit the target type or not null |
| `50018` | Unicode-to-non-Unicode change requires an explicit collate |
| `50019` | Specified collation matches the current one (no-op change) |
| `50020` | Caller transaction is not committable |

## Convergence

Convergent. When the column already exists and matches the spec, it returns
`NO CHANGE`; otherwise it converges only the requested, supported changes.
Re-running the same spec is safe.

---

## Related

- [`create_table`](create_table.md) — create or sync a whole table (delegates
  column convergence to `create_column`)
- [`column_exists`](column_exists.md) — check a column
- [`default_exists`](default_exists.md) — check a default constraint
