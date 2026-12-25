# `default_exists`

Returns `1` if the given table has a default constraint matching the given
column/table/constraint name (and optionally the expected definition),
otherwise returns `0`. Also available under the alias `def_exists`.

---

## Signature

```sql
create or alter function default_exists
(
    @name           $(SchemaName).object_name,
    @expected_value nvarchar(max) = null
)
returns bit
```

| Parameter        | Type                        | Description                                      |
|------------------|-----------------------------|--------------------------------------------------|
| `@name`          | `$(SchemaName).object_name` | Column, table, or constraint name.               |
| `@expected_value` | `nvarchar(max)`             | Expected definition (optional, default `null`). |

**Returns:** `bit` — `1` if a matching default constraint exists, `0` otherwise.

Alias:

```sql
create or alter function def_exists
(
    @name           $(SchemaName).object_name,
    @expected_value nvarchar(max) = null
)
returns bit
```

`def_exists` delegates directly to `default_exists`.

---

## Specification

`@name` accepts the same forms as `parse_constraint_name`:

| Input                  | Resolves to                |
|------------------------|----------------------------|
| `'Products'`           | `dbo.Products`             |
| `'sales.Products'`     | `sales.Products`           |
| `'db.sales.Products'`  | `db.sales.Products`        |
| `'[sales].[My.Table]'` | `sales.[My.Table]`         |

- A **column name** (with its table), e.g. `dbo.Users.Age`, matches default
  constraints on that column.
- A **table name**, e.g. `dbo.Users`, matches any default constraint on the
  table.
- A **constraint name**, e.g. `DF_Users_Age`, matches that default constraint.

`@expected_value` is optional:

- `null` checks only that a matching default constraint exists.
- A value that is empty or whitespace-only (as determined by `is_empty`) is
  treated as "no value filter".
- Any other value is normalized and compared via `default_equals`.

---

## Behavior

- Current database only; temp tables are not supported.
- `@name` is parsed via `parse_constraint_name(@name, 'D')`.
- Returns `0` when neither the constraint object id nor its parent object id
  resolves.
- Matching is done against rows in `sys.default_constraints` joined to
  `sys.columns` on `parent_object_id`/`parent_column_id`.
- A constraint matches when it is the resolved constraint (`d.object_id =
  @object_id`) or belongs to the resolved parent (`d.parent_object_id =
  @parent_object_id`), and the column matches (`c.name = @column` or `@column`
  is null).
- When `@expected_value` is provided, the constraint's definition must satisfy
  `default_equals(d.definition, @expected_value) = 1`.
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
select m.default_exists(N'dbo.Users.Age');
select m.default_exists(N'dbo.Users.Age', N'((0))');
select m.default_exists(N'dbo.Users');
select m.default_exists(N'DF_Users_Age');
select m.def_exists(N'dbo.Users.Age', N'((0))');
```

---

## Related

- [`default_equals`](default_equals.md) — compare default constraint definitions
- [`create_default`](../../procedures/default/create_default.md) — create or converge a default constraint
- [`drop_default`](../../procedures/default/drop_default.md) — drop a default constraint
