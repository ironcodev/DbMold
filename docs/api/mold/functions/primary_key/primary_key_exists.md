# `primary_key_exists`

Determines whether the specified table has a primary key whose complete column
list matches the supplied columns in the same order.

`pk_exists` is an alias with identical behavior.

---

## Signature

```sql
create or alter function primary_key_exists
(
    @name nvarchar(1000)
)
returns bit
```

| Parameter | Type            | Description                                            |
|-----------|-----------------|--------------------------------------------------------|
| `@name`   | `nvarchar(1000)`| Table-and-column specification. See "Input formats".   |

**Returns:** `bit`.

| Value | Meaning                                                                                   |
|-------|-------------------------------------------------------------------------------------------|
| `1`   | The table's primary key contains exactly the supplied columns, in the supplied order.      |
| `0`   | Table missing, no primary key, mismatch, invalid input, or another database is referenced. |

### Alias

| Alias       | Target               |
|-------------|----------------------|
| `pk_exists` | `primary_key_exists` |

`pk_exists` takes the same `(@name)` argument and returns the same `bit` value.

---

## Specification

`@name` is a table-and-column specification accepted by `parse_column_names`:

| Input                            | Meaning                                              |
|----------------------------------|------------------------------------------------------|
| `'dbo.Users.Id'`                 | Single-column key on `dbo.Users(Id)`.                |
| `'dbo.UserRoles(UserId,RoleId)'` | Composite key on `dbo.UserRoles(UserId,RoleId)`, order significant. |

Standard two-part (`Schema.Table.Column`) and three-part
(`Db.Schema.Table.Column`) column references are also accepted by the parser;
the specification must resolve to a database, schema, table, and at least one
column.

---

## Behavior

- Returns `0` immediately when `@name` is empty (`is_empty`) or invalid.
- Parses `@name` with `parse_column_names`; a specification is valid only when
  it identifies a database, schema, table, and at least one column.
- Current database only: returns `0` when the parsed database is not
  `db_name()` (a scalar UDF cannot use dynamic SQL to inspect another database).
- Returns `0` when the table does not exist (`@object_id is null`) or has no
  primary key.
- Matches a `sys.key_constraints` row with `type = N'PK'` on the target object.
- Requires the primary key's key column count (`sys.index_columns` with
  `key_ordinal > 0`) to equal the supplied column count. A partial or superset
  column list does not match.
- Requires every supplied column to match the key column at the same
  `key_ordinal` position. Composite-key column order is significant.
- Never raises.

---

## Convergence

Pure read — safe to call any number of times.

---

## Errors

None. Invalid or empty input returns `0` rather than throwing.

---

## Examples

```sql
-- Single-column primary key check
select m.primary_key_exists(N'dbo.Users.Id');

-- Composite primary key check (order matters)
select m.primary_key_exists(N'dbo.UserRoles(UserId,RoleId)');

-- Alias
select m.pk_exists(N'dbo.Users.Id');

-- Use as a predicate alongside table metadata
select
    case when m.primary_key_exists(N'dbo.Users.Id') = 1
         then N'primary key matches'
         else N'no match'
    end as result;
```

---

## Related

- [`primary_key_info`](primary_key_info.md) — primary key metadata
- [`unique_constraint_exists`](../unique_constraint/unique_constraint_exists.md) — check for a unique constraint
- [`check_constraint_exists`](../check_constraint/check_constraint_exists.md) — check for a check constraint
- [`parse_column_names`](../column/parse_column_names.md) — column name parser
