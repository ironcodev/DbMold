# `create_table`

Creates a new table, or additively converges an existing table, from a JSON
specification. Idempotent: re-running the same spec is safe.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure create_table
    @spec nvarchar(max)
```

| Parameter | Type             | Description                              |
|-----------|------------------|------------------------------------------|
| `@spec`   | `nvarchar(max)`  | JSON specification. See "Specification". |

**Returns:** one row — `status`, `detail`.

| Column   | Type            | Description                                              |
|----------|-----------------|----------------------------------------------------------|
| `status` | `nvarchar(20)`  | `CREATED` · `ALTERED` · `NO CHANGE` · `DRY RUN`          |
| `detail` | `nvarchar(max)` | Human summary, or the generated SQL for a dry run.       |

On error, no row is returned; the procedure `throw`s instead.

---

## Specification

```json
{
  "name": "sales.Products",
  "columns": [
    { "name": "ProductId", "type": "int" },
    { "name": "Name", "type": "nvarchar(200)", "nullable": false }
  ],
  "primaryKey": "ProductId",
  "filegroups": {
    "data": "primary",
    "textImage": "primary"
  },
  "dryRun": false,
  "timeout": 10000
}
```

### Root properties

| Property      | Type                       | Required | Default | Description                                   |
|---------------|----------------------------|----------|---------|-----------------------------------------------|
| `name`        | string                     | yes      | —       | Two-part `schema.table` name.                 |
| `columns`     | array                      | yes      | —       | Nonempty array of column objects.             |
| `primaryKey`  | string · array · object    | no       | —       | See "Primary key".                            |
| `filegroups`  | object                     | no       | —       | `{ "data": ..., "textImage": ... }`.          |
| `dryRun`      | boolean                    | no       | `false` | Generate SQL without executing it.            |
| `timeout`     | integer                    | no       | `-1`    | App-lock timeout in ms (`-1` = wait).         |

Unknown and duplicate properties are rejected.

### Column properties

| Property        | Type    | Required | Default | Description                                                       |
|-----------------|---------|----------|---------|-------------------------------------------------------------------|
| `name`          | string  | yes      | —       | Column name.                                                      |
| `type`          | string  | yes*     | —       | T-SQL type declaration, parsed by `parse_type`.                   |
| `nullable`      | boolean | no       | `false` |                                                                   |
| `sparse`        | boolean | no       | `false` |                                                                   |
| `identity`      | object  | no       | —       | `{ "seed": 1, "increment": 1 }`.                                  |
| `default`       | string  | no       | —       | SQL expression for the default.                                   |
| `default_name`  | string  | no       | —       | Constraint name for the default.                                  |
| `computed`      | object  | no       | —       | `{ "expression": "...", "persisted": bool }`.                     |

\* `type` is required unless `computed` is supplied. When `computed` is a valid
object, `type`, `nullable`, `identity`, `sparse`, `default`, and `default_name`
are ignored — the computed `expression` and `persisted` flag are the contract.

`type` follows T-SQL declaration syntax and is parsed by `parse_type`:
`int`, `decimal(18,2)`, `nvarchar(max)`, `datetime2(7)`, `uniqueidentifier`,
`[dbo].[MyUdt]`, and a trailing `?` marks the column nullable
(`nvarchar(50)?`).

### Primary key

Three forms are supported.

**String** — single column:

```json
"primaryKey": "Id"
```

**Array** — composite key, order preserved:

```json
"primaryKey": ["UserId", "RoleId"]
```

**Object** — full control:

```json
"primaryKey": {
  "columns": ["ProductId"],
  "clustered": true,
  "filegroup": "primary",
  "name": "PK_Products_Id",
  "options": {
    "pad_index": "off",
    "ignore_dup_key": "off",
    "allow_row_locks": "on",
    "allow_page_locks": "on",
    "optimize_for_sequential_key": "off",
    "statistics_norecompute": "off"
  }
}
```

Object-form defaults when omitted: `clustered` = `true`, `pad_index` = off,
`ignore_dup_key` = off, `allow_row_locks` = on, `allow_page_locks` = on,
`optimize_for_sequential_key` = off, `statistics_norecompute` = off, and an
omitted `name` lets SQL Server generate the constraint name. When validating an
existing table, only explicitly supplied properties are compared; omitted ones
are preserved.

### Filegroups

- `filegroups.data` controls heap or clustered-index placement.
- `filegroups.textImage` controls text/image placement and is emitted only when
  a column needs LOB storage (`varchar(max)`, `nvarchar(max)`, `varbinary(max)`,
  `text`, `ntext`, `image`, `xml`, or a CLR type).
- `primaryKey.filegroup` controls primary-key index placement.
- A **clustered** primary key shares the table's data placement: if both are
  supplied they must agree, and if the PK omits its filegroup it inherits the
  effective data filegroup.
- A **nonclustered** primary key may be placed separately; when omitted it
  defaults to `primary`.
- For a new table, data and text/image placement default to `primary`; for an
  existing table, omitted settings preserve current placement.
- Filegroups are validated against `sys.filegroups`. Partition schemes are not
  supported in v1.

---

## Behavior

- **New table** — builds one `create table` containing every column and the
  primary key, then executes it (or returns it under `dryRun`).
- **Existing table** — validates compatibility (primary-key definition,
  filegroups, and any explicitly-supplied settings), then converges columns by
  delegating to `create_column`.
- **Additive, not destructive** — it never drops columns that are not
  specified, never changes an existing primary key, and never modifies
  unspecified existing columns.
- **Out of scope** — foreign keys and ordinary indexes (use
  `create_foreign_key` / `create_index`); partition schemes.
- It owns a transaction and an application lock on
  `create_table:db.schema.table`, so concurrent operations on the same table
  serialize. Inside a caller-owned transaction it uses a savepoint.

---

## Errors

| Error   | When                                                              |
|---------|-------------------------------------------------------------------|
| `50000` | Invalid `@spec`: bad JSON, missing/invalid properties, unknown or duplicate properties, invalid `name`/`columns`/`primaryKey`/`filegroups`. |
| `50003` | Could not acquire the application lock within `timeout`.          |
| `50020` | The caller-owned transaction is not committable.                  |

## Examples

### Create a table with a primary key

```sql
exec m.create_table @spec = N'{
  "name": "sales.Products",
  "columns": [
    { "name": "Id", "type": "int", "identity": { "seed": 1, "increment": 1 } },
    { "name": "Name", "type": "nvarchar(200)", "nullable": false }
  ],
  "primaryKey": "Id"
}';
```

### Composite nonclustered primary key

```sql
exec m.create_table @spec = N'{
  "name": "dbo.UserRoles",
  "columns": [
    { "name": "UserId", "type": "int" },
    { "name": "RoleId", "type": "int" }
  ],
  "primaryKey": {
    "columns": ["UserId", "RoleId"],
    "clustered": false,
    "name": "PK_UserRoles_nc"
  }
}';
```

### Add a column to an existing table (convergent)

```sql
exec m.create_table @spec = N'{
  "name": "sales.Products",
  "columns": [
    { "name": "Id", "type": "int" },
    { "name": "DiscountPrice", "type": "decimal(18,2)", "nullable": true }
  ]
}';
```

Re-running this is safe: `Id` is converged (no-op) and `DiscountPrice` is
added only if it is missing.

### Dry run

```sql
exec m.create_table @spec = N'{
  "name": "sales.Products",
  "columns": [ { "name": "Id", "type": "int" } ],
  "dryRun": true
}';
-- status = DRY RUN, detail = the create table statement
```

---

## Convergence

Convergent and additive. Re-running the same spec is a no-op: a new table is
created once, and an existing table has missing columns added and matching
columns converged (left unchanged when they already match).

---

## Related

- [`create_column`](create_column.md) — the per-column convergence primitive
- [`table_exists`](table_exists.md) — check a table
- [`column_exists`](column_exists.md) — check a column
