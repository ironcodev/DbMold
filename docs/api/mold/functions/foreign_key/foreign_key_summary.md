# `foreign_key_summary`

Returns one summary row per foreign key constraint per direction for the given
object reference, or an empty result set when no matching foreign keys exist.

`fk_summary` is an alias with identical behavior.

---

## Signature

```sql
create or alter function foreign_key_summary
(
    @name $(SchemaName).object_name,
    @dir  varchar(8)
)
returns table
```

| Parameter | Type                        | Description                                          |
|-----------|-----------------------------|------------------------------------------------------|
| `@name`   | `$(SchemaName).object_name` | Table or column reference. See "Input formats".      |
| `@dir`    | `varchar(8)`                | Direction filter. See "Direction values".            |

**Returns:** a table with one row per matching foreign key constraint and
direction.

| Column                | Type           | Description                                                                 |
|-----------------------|----------------|-----------------------------------------------------------------------------|
| `direction`           | `varchar(8)`   | `'outgoing'` for the child side, `'incoming'` for the referenced side.       |
| `constraint_object_id`| `int`          | `sys.foreign_keys.object_id` of the constraint.                              |
| `constraint_name`     | `sysname`      | Foreign key constraint name.                                                 |
| `child`               | `nvarchar(258)`| Child (referencing) table as `schema.table`.                                 |
| `child_column`        | `nvarchar(max)`| Child column list joined with `', '`; wrapped in parentheses when composite. |
| `parent`              | `nvarchar(258)`| Parent (referenced) table as `schema.table`.                                 |
| `parent_column`       | `nvarchar(max)`| Parent column list joined with `', '`; wrapped in parentheses when composite.|
| `disabled`            | `bit`          | 1 when the constraint is disabled.                                           |
| `options`             | `nvarchar(max)`| JSON object of constraint flags (see below).                                 |
| `delete_rule`         | `varchar(120)` | `ON DELETE` referential action description.                                  |
| `update_rule`         | `varchar(120)` | `ON UPDATE` referential action description.                                  |

`options` is built as a JSON object with the following boolean keys, in this
order: `ms_shipped`, `not_for_replication`, `not_trusted`, `published`,
`schema_published`, `system_named`.

### Alias

| Alias        | Target                |
|--------------|-----------------------|
| `fk_summary` | `foreign_key_summary` |

`fk_summary` takes the same `(@name, @dir)` arguments and returns the same rows.

### Direction values

| `@dir` value            | Rows returned                                        |
|-------------------------|------------------------------------------------------|
| `null` or `''`          | Both `outgoing` and `incoming` rows.                 |
| `'out'` / `'outgoing'`  | Only rows where the target is on the child side.     |
| `'in'` / `'incoming'`   | Only rows where the target is on the parent side.    |

Any other value matches neither branch of `foreign_key_info` and returns an
empty result set.

---

## Specification

`@name` follows the DbMold object-name parsing used by `foreign_key_info`
(`parse_table_name` / `parse_column_names` forms):

| Input                              | Resolves to                          |
|------------------------------------|--------------------------------------|
| `'Table'`                          | `dbo.Table`                          |
| `'Schema.Table'`                   | `Schema.Table`                       |
| `'Db.Schema.Table'`                | `Db.Schema.Table`                    |
| `'Table.Column'`                   | `dbo.Table.Column`                   |
| `'Schema.Table.Column'`            | `Schema.Table.Column`                |
| `'Db.Schema.Table.Column'`         | `Db.Schema.Table.Column`             |
| `'[sales].[My.Table].[My.Column]'` | `sales.[My.Table].[My.Column]`       |

When a column reference is given, only foreign keys involving that column are
considered. When a table reference is given, all foreign keys for the table are
considered.

---

## Behavior

- Built on `foreign_key_info(@name, @dir)`; all rows originate from that
  function.
- Rows are grouped by direction, constraint identity, child and parent table,
  disabled flag, the six `options` flags, and the delete/update rules.
- `child_column` and `parent_column` are aggregated with `string_agg(..., ', ')`;
  a column list containing a comma is wrapped in parentheses to mark it as a
  composite key.
- `child` and `parent` are `schema.table` strings without identifier brackets.
- Current database only; the parsed reference must resolve to the current
  database.
- Returns no rows when the target does not exist or has no matching foreign
  keys.
- Never raises.

---

## Convergence

Pure read — safe to call any number of times.

---

## Errors

None. Invalid `@dir` values return an empty result set rather than throwing.

---

## Examples

```sql
-- All foreign keys for a table, incoming and outgoing
select * from m.foreign_key_summary(N'dbo.Orders', null);

-- Outgoing foreign keys only
select direction, constraint_name, child, child_column, parent, parent_column
from m.foreign_key_summary(N'sales.OrderItems', 'out');

-- Incoming foreign keys only, using the alias
select * from m.fk_summary(N'dbo.Orders.UserId', 'incoming');

-- Inspect the constraint options JSON
select constraint_name, options
from m.foreign_key_summary(N'dbo.Orders', 'outgoing');
```

---

## Related

- [`foreign_key_info`](foreign_key_info.md) — per-column foreign key metadata
- [`column_foreign_keys`](../column/column_foreign_keys.md) — foreign keys for a column or table
- [`primary_key_exists`](../primary_key/primary_key_exists.md) — check for an exact primary key
- [`parse_column_names`](../column/parse_column_names.md) — column name parser
