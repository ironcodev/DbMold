# `rename_table`

Renames a table per a JSON spec. Dependent non-schema-bound views and
inline functions are refreshed automatically via `sp_refreshview` /
`sp_refreshsqlmodule`. Schema-bound dependencies block the rename.

## Signature

```sql
exec $(SchemaName).rename_table @spec = N'{ ... }';
```

## Spec

| Property  | Required | Type    | Default | Description |
|-----------|----------|---------|---------|-------------|
| `from`    | yes      | string  | —       | Source table (`Table`, `Schema.Table`, `Db.Schema.Table`). |
| `to`      | yes      | string  | —       | New name; must share `from`'s database and schema. |
| `dryRun`  | no       | bool    | `false` | When `true`, returns the SQL that would run. |
| `timeout` | no       | int     | `10000` | App-lock timeout in ms. |

## Result

One row: `(status, detail)`.

| Status       | Meaning |
|--------------|---------|
| `RENAMED`    | Table renamed; dependent objects refreshed. |
| `NO CHANGE`  | Source table does not exist (a warning is printed). |
| `DRY RUN`    | `detail` holds the `sp_rename` statement and refresh SQL. |

A null/empty/whitespace `@spec` exits silently with no row.

## Behavior

- Owns a transaction and an application lock on the source table.
- Target table existing → `50000`.
- `from`/`to` database or schema mismatch → `50000`.
- Schema-bound view/function referencing the table → `50010`
  (checked before any DDL).
- Only non-schema-bound `view`/`module` dependents are refreshed
  (`sp_refreshview` / `sp_refreshsqlmodule`).

## Error states

| Number | Meaning |
|--------|---------|
| 50000  | Invalid spec / invalid table reference / target exists / db-schema mismatch |
| 50003  | App-lock timeout |
| 50010  | Schema-bound dependency block |
| 50020  | Caller transaction is not committable |

## Examples

```sql
exec $(SchemaName).rename_table N'{ "from": "sales.Products", "to": "sales.Products1" }';

exec $(SchemaName).rename_table N'{ "from": "sales.Products", "to": "sales.Products1", "dryRun": true }';
```

## Related

- `rename_column`
- `table_dependencies`
- `table_exists`