# `foreign_key_exists`

Returns `1` when a foreign key relationship exists between the given child
(`@fk_column`) and parent (`@pk_column`) column references; otherwise returns
`0`.

---

## Signature

```sql
create or alter function foreign_key_exists
(
    @fk_column nvarchar(2000),
    @pk_column nvarchar(2000)
)
returns bit
```

| Parameter    | Type            | Description                                              |
|--------------|-----------------|----------------------------------------------------------|
| `@fk_column` | `nvarchar(2000)` | Child (referencing) column reference, or composite list. |
| `@pk_column` | `nvarchar(2000)` | Parent (referenced) column reference, or composite list.|

**Returns:** `bit` — `1` if a matching foreign key exists, `0` otherwise.

### Alias

| Alias       | Target               |
|-------------|----------------------|
| `fk_exists` | `foreign_key_exists` |

`fk_exists` takes the same `(@fk_column, @pk_column)` arguments and returns the
same `bit` result.

---

## Specification

Both parameters accept the same forms as `parse_column_names`. For a single
column:

| Input                     | Resolves to                    |
|---------------------------|--------------------------------|
| `'OrderDetails.OrderId'`  | `dbo.OrderDetails.OrderId`     |
| `'sales.Orders.OrderId'`  | `sales.Orders.OrderId`         |
| `'db.Orders.OrderId'`     | `db.Orders.OrderId`            |

For a composite foreign key, enclose the columns in parentheses after the
table name:

```sql
'UserRole_History(UserId,RoleId)'
'UserRoles(UserId,RoleId)'
```

The number of columns in `@fk_column` and `@pk_column` must match; otherwise the
function returns `0`.

---

## Behavior

- Current database only; both parsed references must resolve to `db_name()`.
- Returns `0` when either parameter is null/empty (`is_empty`), when parsing
  yields no rows, when the child/parent column counts differ, when either table
  does not resolve, or when no matching FK exists.
- Child table is identified from `@fk_column` and matched to
  `sys.foreign_key_columns.parent_object_id`; parent table is identified from
  `@pk_column` and matched to `sys.foreign_key_columns.referenced_object_id`.
- Column pairs are matched by ordinal (`parse_column_names.ord` =
  `sys.foreign_key_columns.constraint_column_id`) and column name.
- A match requires one `sys.foreign_keys` object whose matched column count
  equals the requested count.
- Composite columns must be given in the same order on both sides.
- Temp tables are not supported.
- Never raises.

---

## Convergence

Pure read — safe to call any number of times.

---

## Errors

None. Invalid references or mismatched column counts return `0` rather than
throwing.

---

## Examples

```sql
-- Single-column foreign key
select m.foreign_key_exists('OrderDetails.OrderId', 'Orders.Id');

-- Composite foreign key
select m.foreign_key_exists(
    'UserRole_History(UserId,RoleId)',
    'UserRoles(UserId,RoleId)'
);

-- Alias
select m.fk_exists('OrderDetails.OrderId', 'Orders.Id');

-- Use in a conditional
if m.foreign_key_exists('OrderDetails.OrderId', 'Orders.Id') = 1
    print 'fk exists';
```

---

## Related

- [`foreign_key_info`](foreign_key_info.md) — detailed foreign key metadata
- [`column_foreign_keys`](../column/column_foreign_keys.md) — incoming and outgoing FK rows for a column or table
- [`parse_column_names`](../parse/parse_column_names.md) — column reference parser
- [`is_empty`](../utility/is_empty.md) — empty-value check
