# `unique_constraint_summary`

Returns one summary row per unique constraint matching a table, column,
column list, or constraint name, or an empty result set if nothing matches.

`uc_summary` is an alias with identical behavior.

---

## Signature

```sql
create or alter function unique_constraint_summary
(
    @name $(SchemaName).object_name
)
returns table
```

| Parameter | Type                        | Description                                            |
|-----------|-----------------------------|--------------------------------------------------------|
| `@name`   | `$(SchemaName).object_name` | Table, column(s), or unique-constraint name. See "Input formats". |

**Returns:** a table with one row per matching unique constraint.

| Column                 | Type                        | Description                                                        |
|------------------------|-----------------------------|--------------------------------------------------------------------|
| `constraint_object_id` | `int`                       | Unique-constraint object id.                                       |
| `constraint_name`      | `sysname`                   | Unique-constraint name.                                            |
| `parent_object`        | `$(SchemaName).object_name` | Quoted, schema-qualified parent table name.                        |
| `definition`           | `nvarchar(max)`             | Key-column list ordered by `key_ordinal`, each followed by `asc`/`desc`. |
| `options`              | `nvarchar`                  | JSON object of constraint flags.                                   |

---

## Specification

`@name` is interpreted by `unique_constraint_info` as one of:

| Form                                      | Meaning                                            |
|-------------------------------------------|----------------------------------------------------|
| `'dbo.Users'`                             | All unique constraints on the table.               |
| `'Users.Email'`                           | Unique constraints whose first key column is `Email`. |
| `'dbo.Users(Email desc, TenantId)'`       | Unique constraints whose key columns and sort orders match. |
| `'UQ_Users_Email'`                        | The unique constraint with that name.              |

`parent_columns` from `unique_constraint_info` is the key-ordinal ordered,
comma-separated column list; `definition` is that list with each column
followed by `ASC`/`DESC`.

### `options` JSON keys

`enforced`, `ms_shipped`, `published`, `schema_published`, `system_named`.

---

## Behavior

- Built on `unique_constraint_info`; each returned row maps directly to a
  `unique_constraint_info` row projected to the summary columns.
- Only unique constraints (`sys.key_constraints.type = 'uq'`) are returned,
  joined through `sys.index_columns`.
- Current database only.
- Temp tables are not supported.
- Returns no rows when no unique constraint matches.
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
select * from m.unique_constraint_summary(N'dbo.Users');

select constraint_name, [definition]
from m.uc_summary(N'UQ_Users_Email');

select constraint_name, options
from m.unique_constraint_summary(N'dbo.Users(Email desc, TenantId)');

select * from m.unique_constraint_summary(N'Users.Email');
```

---

## Related

- [`unique_constraint_info`](unique_constraint_info.md) — detailed unique-constraint metadata
- [`unique_constraint_exists`](unique_constraint_exists.md) — check whether a unique constraint exists
- [`index_summary`](../index/index_summary.md) — index summary
- [`parse_column_names`](../parse_column_names.md) — column-list parser
