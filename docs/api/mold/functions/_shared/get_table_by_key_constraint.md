# `get_table_by_key_constraint`

Shared helper that resolves the table that owns a key constraint (primary key or
unique constraint) and returns its quoted, schema-qualified name. Read-only: it
never changes the schema.

---

## Signature

```sql
create or alter function $(SchemaName).get_table_by_key_constraint
(
    @constraint_name sysname,
    @constraint_type varchar(2)
)
returns $(SchemaName).object_name
```

| Parameter          | Type         | Description                                                                 |
|--------------------|--------------|-----------------------------------------------------------------------------|
| `@constraint_name` | `sysname`    | Key constraint name to resolve. Passed to `parse_object_name`.              |
| `@constraint_type` | `varchar(2)` | Key constraint type (`'PK'` or `'UQ'`, matching `sys.key_constraints.type`). Passed to `parse_object_name`. |

**Returns:** a scalar `$(SchemaName).object_name` — the owning table as
`quotename(schema) + '.' + quotename(table)`, e.g. `[dbo].[Orders]` or
`[sales].[My.Table]`. Returns `null` when no matching key constraint exists.

---

## Behavior

- Resolves the constraint through `parse_object_name(@constraint_name, @constraint_type)`
  and matches it to `sys.key_constraints` on `kc.object_id = pon.object_id`.
- Joins `sys.key_constraints` to `sys.tables` (on `parent_object_id`) and
  `sys.schemas` (on `schema_id`) to obtain the owning table's schema and name.
- Both schema and table names are wrapped with `quotename(...)`, so the result is
  always bracket-quoted and safe to use in dynamic SQL or nested name parsers.
- Only rows present in `sys.key_constraints` participate; constraints on other
  object types, or an unknown constraint name/type, produce no row.
- Read from the **current database** catalog only.
- The result is produced by a scalar subquery: at most one row can match (by
  `object_id`), and zero matches yield `null`.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None raised by this function. A missing or non-matching constraint returns
`null`; name/type parsing behavior and any errors from it are those of
`parse_object_name`.

---

## Examples

### Resolve the table of a primary key

```sql
select m.get_table_by_key_constraint(N'PK_Orders', 'PK');
-- [dbo].[Orders]
```

### Resolve the table of a unique constraint

```sql
select m.get_table_by_key_constraint(N'UQ_Users_Email', 'UQ');
```

### Guard against a missing constraint

```sql
declare @table object_name = m.get_table_by_key_constraint(N'PK_Missing', 'PK');
select coalesce(@table, N'<not found>');
```

---

## Related

- [`primary_key_info`](../primary_key/primary_key_info.md) — primary key metadata for a table
- `parse_object_name` — resolves an object name to catalog ids
- `sys.key_constraints` — catalog view of primary key and unique constraints
