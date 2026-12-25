# `type_dependencies`

Returns catalog-discoverable entities that depend on a given user-defined type.

---

## Signature

```sql
create or alter function type_dependencies
(
    @type nvarchar(150)
)
returns table
```

| Parameter | Type           | Description                                                     |
|-----------|----------------|-----------------------------------------------------------------|
| `@type`   | `nvarchar(150)` | Type reference resolved by `parse_type`. See "Input formats".   |

**Returns:** a table with one row per referencing entity.

| Column        | Type    | Description                                    |
|---------------|---------|------------------------------------------------|
| `schema_name` | `sysname` | Schema name of the referencing entity.       |
| `entity_name` | `sysname` | Name of the referencing entity.               |
| `type`        | `sysname` | `sys.objects.type_desc` of the referencing entity. |

### Dependency types

The function reads `sys.sql_expression_dependencies` and joins `sys.objects`, so the returned `type` is the referencing object's `type_desc` (`sys.objects.type_desc`). Only rows where `referenced_class_desc = 'TYPE'` are reported.

Alias: `type_deps` — thin wrapper over `type_dependencies` with the same parameter, columns, and behavior.

---

## Input formats

`@type` is resolved by `parse_type`:

| Input                  | Resolves to                    |
|------------------------|--------------------------------|
| `'Type'`               | `dbo.Type` (or the caller's default schema) |
| `'Schema.Type'`        | `Schema.Type`                  |
| `'Db.Schema.Type'`     | `Db.Schema.Type`               |
| `'[sales].[My.Type]'`  | `sales.[My.Type]`              |

---

## Behavior

- Reads `sys.sql_expression_dependencies` joined to `sys.objects` and `parse_type(@type)`.
- Matches rows by `referenced_entity_name = type_name` and `referenced_schema_name = type_schema` from `parse_type`, restricted to `referenced_class_desc = 'TYPE'`.
- Reports the referencing entity's schema name, entity name, and `sys.objects.type_desc` using `object_schema_name` and `object_name`.
- Only dependencies cataloged in `sys.sql_expression_dependencies` are returned; such catalog data is authoritative for schema-bound objects and best-effort for non-schema-bound objects.
- Returns no rows when the type does not exist or has no cataloged dependencies.
- Never raises.

---

## Convergence

Pure read — safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select * from m.type_dependencies(N'dbo.phone_number');
select * from m.type_deps(N'sales.money_amount');
```

---

## Related

- [`type_exists`](type_exists.md) — check whether a user-defined type exists
- [`table_dependencies`](../table/table_dependencies.md) — dependencies on a table
