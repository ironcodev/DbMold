# `has_foreign_key`

Returns `1` when the given column or table participates in a matching foreign
key, otherwise `0`.

---

## Signature

```sql
create or alter function has_foreign_key
(
    @table_or_column_name $(SchemaName).object_name,
    @dir                   varchar(8)
)
returns bit
```

| Parameter              | Type                        | Description                                      |
|------------------------|-----------------------------|--------------------------------------------------|
| `@table_or_column_name`| `$(SchemaName).object_name` | Column or table reference. See "Input formats".   |
| `@dir`                 | `varchar(8)`                | Direction filter. See "Direction values".         |

**Returns:** `bit` — `1` when `column_foreign_keys(@table_or_column_name, @dir)`
returns at least one row; `0` otherwise.

### Wrappers

| Function      | Direction passed to `has_foreign_key`        |
|---------------|----------------------------------------------|
| `has_fk`      | `null` (both incoming and outgoing)          |
| `has_fk_out`  | `'out'` (outgoing / child side)              |
| `has_fk_in`   | `'in'` (incoming / parent side)              |

Each wrapper takes a single `@table_or_column_name` argument and returns `bit`.

### Direction values

| `@dir` value            | Matching rows                              |
|-------------------------|--------------------------------------------|
| `null` or `''`          | Both `outgoing` and `incoming` rows.       |
| `'out'` / `'outgoing'`  | Only rows where the target is on the child (referencing) side. |
| `'in'` / `'incoming'`   | Only rows where the target is on the parent (referenced) side. |

Any other value matches neither branch, so `has_foreign_key` returns `0`.

---

## Specification

`@table_or_column_name` accepts the same forms as `parse_column_names` /
`parse_table_name`:

| Input                              | Resolves to                          |
|------------------------------------|--------------------------------------|
| `'Table.Column'`                   | `dbo.Table.Column`                   |
| `'Schema.Table.Column'`            | `Schema.Table.Column`                |
| `'Db.Schema.Table.Column'`         | `Db.Schema.Table.Column`             |
| `'[sales].[My.Table].[My.Column]'` | `sales.[My.Table].[My.Column]`       |

A two-part table name is supported: the function checks whether any column of
that table involves in a matching foreign key.

---

## Behavior

- Thin scalar wrapper over `column_foreign_keys`: returns `1` if any matching
  FK row exists, else `0`.
- `has_fk` returns `1` when the column or table has either an outgoing or an
  incoming FK.
- `has_fk_out` returns `1` only when the column is on the child (referencing)
  side of an FK.
- `has_fk_in` returns `1` only when the column is on the parent (referenced)
  side of an FK.
- A missing column or table returns `0`.
- Current database only; cross-database references are not supported.
- Temp tables are not supported.
- Never raises.

---

## Convergence

Pure read — safe to call any number of times.

---

## Errors

None. The functions do not `throw`.

---

## Examples

```sql
select m.has_foreign_key(N'dbo.Orders.UserId', null);
select m.has_foreign_key(N'dbo.Orders.UserId', 'out');
select m.has_foreign_key(N'dbo.Orders.UserId', 'in');

select m.has_fk(N'dbo.Orders.UserId');
select m.has_fk_out(N'dbo.Orders.UserId');
select m.has_fk_in(N'dbo.Users.Id');

-- Table support
select m.has_fk(N'UserRoles');
```

---

## Related

- [`column_foreign_keys`](column_foreign_keys.md) — detailed foreign key rows
- [`column_info`](column_info.md) — detailed column metadata
- [`column_exists`](column_exists.md) — check whether a column exists
