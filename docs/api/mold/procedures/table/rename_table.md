# `rename_table`

Renames a table per a JSON spec. Dependent non-schema-bound views and
inline functions are refreshed automatically via `sp_refreshview` /
`sp_refreshsqlmodule`. Schema-bound dependencies block the rename.

---

## Signature

```sql
create or alter procedure rename_table
    @spec nvarchar(1000)
```

| Parameter | Type             | Description                              |
|-----------|------------------|------------------------------------------|
| `@spec`   | `nvarchar(1000)` | JSON specification. See "Specification". |

**Returns:** one row — `status`, `detail`.

| Column   | Type            | Description                                              |
|----------|-----------------|----------------------------------------------------------|
| `status` | `nvarchar(20)`  | `RENAMED` · `NO CHANGE` · `DRY RUN` · `REPORT`           |
| `detail` | `nvarchar(max)` | Human summary, generated SQL, or dependency report.      |

On error, no row is returned; the procedure `throw`s instead.

---

## Specification

```json
{
  "from":    "sales.Products",
  "to":      "sales.Products1",
  "dryRun":  false,
  "timeout": 10000
}
```

| Property  | Type             | Required | Default | Description |
|-----------|------------------|----------|---------|-------------|
| `from`    | string           | yes      | —       | Source table (`Table`, `Schema.Table`, `Db.Schema.Table`). |
| `to`      | string           | yes      | —       | New name; must share `from`'s database and schema. |
| `dryRun`  | boolean · string | no       | `false` | `true` returns the SQL that would run; `"report"` returns dependency diagnostics without side effects. |
| `timeout` | integer          | no       | `10000` | App-lock timeout in ms. |

A null/empty/whitespace `@spec` exits silently with no row.

---

## Behavior

- Owns a transaction and an application lock on the source table.
- Target table existing → `50000`.
- `from`/`to` database or schema mismatch → `50000`.
- Schema-bound view/function referencing the table → `50010`
  (checked before any DDL).
- Only non-schema-bound `view`/`module` dependents are refreshed
  (`sp_refreshview` / `sp_refreshsqlmodule`).
- A missing source table prints a warning and returns `NO CHANGE`.

---

## Convergence

Convergent. Re-running a successful rename returns `NO CHANGE` (the source
table no longer exists); a missing table is a silent no-op with a warning.

---

## Errors

| Error   | When                                                              |
|---------|-------------------------------------------------------------------|
| `50000` | Invalid spec / invalid table reference / target exists / db-schema mismatch / temp table name. |
| `50003` | App-lock timeout.                                                 |
| `50010` | Schema-bound dependency block.                                    |
| `50020` | Caller transaction is not committable.                            |
| `50030` | `sp_rename` failed.                                               |

---

## Examples

```sql
exec m.rename_table @spec = N'{ "from": "sales.Products", "to": "sales.Products1" }';

exec m.rename_table @spec = N'{ "from": "sales.Products", "to": "sales.Products1", "dryRun": true }';
```

---

## Related

- [`rename_column`](rename_column.md)
- [`table_dependencies`](table_dependencies.md)
- [`table_exists`](table_exists.md)