# `table_dependencies`

Returns catalog-discoverable objects that depend on a table, including constraints, indexes, triggers, security policies, views, and other referencing modules.

---

## Signature

```sql
create or alter function table_dependencies
(
    @table              $(SchemaName).object_name,
    @dependency_type    varchar(10) = null
)
returns table
```

| Parameter          | Type                        | Description                                                                                  |
|--------------------|-----------------------------|----------------------------------------------------------------------------------------------|
| `@table`           | `$(SchemaName).object_name` | Table reference. See "Input formats".                                                        |
| `@dependency_type` | `varchar(10) = null`        | Optional filter: `null` or `''` returns all, `structural` returns structural, `logical` returns logical. Invalid values return no rows. |

**Returns:** a table with one row per dependency.

| Column                     | Type             | Description                                                                                   |
|----------------------------|------------------|-----------------------------------------------------------------------------------------------|
| `dependency`               | `nvarchar(1000)` | Dependency name, schema-qualified.                                                             |
| `object_id`                | `int`            | Dependent's `object_id` (`null` for constraints and indexes).                                 |
| `type`                     | `nvarchar(64)`   | Dependency object type code.                                                                  |
| `type_name`                | `nvarchar(64)`   | Dependency type name.                                                                         |
| `type_desc`                | `sysname`        | `sys.objects.type_desc`, when available.                                                      |
| `dependency_type`          | `nvarchar(10)`   | `structural` or `logical`.                                                                    |
| `direction`                | `nvarchar(16)`   | `incoming`, `outgoing`, `both`, `attached`, or `references`.                                  |
| `is_schema_bound`          | `bit`            | Whether the dependency is a schema-bound SQL reference.                                       |
| `is_dml_trigger_on_target` | `bit`            | `1` for triggers attached to the target table.                                                |
| `references_old_name`      | `bit`            | `null` when the dependent has no SQL body; otherwise `1` if the body contains the table name as a case-insensitive substring, `0` otherwise. Conservative: may over-report. |

### Dependency types

| `type_name`       | `dependency` / `object_id`                                                                                         |
|-------------------|---------------------------------------------------------------------------------------------------------------------|
| `foreign key`     | Schema-qualified `child_table.constraint_name` / `null`. Reported once, identified by the child table and constraint name, for incoming, outgoing, and self-referencing foreign keys. |
| `default`         | Schema-qualified `table.constraint_name` / `null`.                                                                  |
| `check`           | Schema-qualified `table.constraint_name` / `null`.                                                                  |
| `primary key`     | Schema-qualified `table.constraint_name` / `null`. Reported separately from ordinary indexes.                       |
| `unique`          | Schema-qualified `table.constraint_name` / `null`. Reported separately from ordinary indexes.                       |
| `index`           | Schema-qualified `table.index_name` / `null`. Ordinary indexes only; indexes backing PK/unique constraints, heaps, and hypothetical indexes are excluded. |
| `trigger`         | Schema-qualified `table.trigger_name` / trigger `object_id`. DML triggers attached to the target table (`is_dml_trigger_on_target = 1`). |
| `security policy` | Schema-qualified policy name / `null`. Security policies with predicates targeting the table.                       |
| `view`            | Schema-qualified view name / view `object_id`.                                                                      |
| `module`          | Schema-qualified module name / module `object_id`. Procedures and functions (SQL and CLR); trigger dependencies not attached to the target are reported as `trigger`. |

### Dependency kinds and directions

| `dependency_type` | Meaning                                                                                          |
|-------------------|--------------------------------------------------------------------------------------------------|
| `structural`      | Objects represented by actual schema relationships or objects attached to the target table, including constraints, indexes, triggers, and schema-bound SQL references. |
| `logical`         | Non-schema-bound SQL references to the target table.                                             |

| `direction`  | Meaning                                                            |
|--------------|--------------------------------------------------------------------|
| `incoming`   | Foreign key references the target table (parent side).             |
| `outgoing`   | Foreign key belongs to the target table (child side).              |
| `both`       | Self-referencing foreign key.                                      |
| `attached`   | Constraint, index, trigger, or security policy attached to the table. |
| `references` | SQL module references the target table.                            |

Alias: `table_deps` — thin wrapper over `table_dependencies` with the same parameters, columns, and behavior.

---

## Input formats

`@table` accepts the same forms as `parse_table_name`:

| Input                            | Resolves to                    |
|----------------------------------|--------------------------------|
| `'Table'`                        | `dbo.Table`                    |
| `'Schema.Table'`                 | `Schema.Table`                 |
| `'Db.Schema.Table'`              | `Db.Schema.Table`              |
| `'[sales].[My.Table]'`           | `sales.[My.Table]`             |

---

## Behavior

- Only dependencies in the current database are reported. A table name targeting another database produces no rows.
- Returns no rows when the table does not exist.
- Foreign keys are reported once, identified by their child table and constraint name, with `direction` distinguishing incoming, outgoing, and self-referencing relationships.
- Primary keys and unique constraints are reported separately from ordinary indexes. Heaps and hypothetical indexes are excluded.
- DML triggers attached to the target table are reported as `structural` with `is_dml_trigger_on_target = 1`. Triggers on other tables referencing the target are reported as `logical` dependencies via `sys.sql_expression_dependencies`.
- SQL modules include views, procedures, functions, and triggers (SQL and CLR, where catalog dependency information is available). Non-attached trigger references are reported as `trigger` (`type` `TR` or `TA`); other modules are reported as `module`, and views as `view`.
- `dependency_type` is `structural` for schema-bound references and `logical` for non-schema-bound references.
- Security policies are reported once per policy, distinct by policy name.
- Constraints, indexes, and triggers are structural associations, but do not necessarily prevent `drop table`.
- `references_old_name` checks `sys.sql_modules.definition` for the table name as a case-insensitive substring. It is `null` when the dependent has no SQL body and conservative otherwise (may over-report).
- Dynamic SQL references and application-level dependencies cannot be discovered reliably.
- Synonyms and cross-database references are not resolved.
- Only dependencies with a non-null `dependency` are returned.
- An invalid `@dependency_type` value returns no rows.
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
select * from m.table_dependencies(N'dbo.Users');
select * from m.table_deps(N'sales.Products', 'structural');
select * from m.table_dependencies(N'sales.Products', 'logical');
```

---

## Related

- [`column_dependencies`](../column/column_dependencies.md) — dependencies on a column
- [`type_dependencies`](../type/type_dependencies.md) — dependencies on a type
