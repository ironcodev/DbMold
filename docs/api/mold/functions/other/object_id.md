# `object_id`

Returns the `object_id` of an object identified by its database, schema, name,
and type. It is a thin wrapper over the built-in `object_id` function that
quotes and resolves the name through `quote_name` first.

---

## Signature

```sql
create or alter function object_id
(
    @db     sysname,
    @schema sysname,
    @name   sysname,
    @type   nvarchar(60)
)
returns int
```

| Parameter | Type           | Description                                                        |
|-----------|----------------|--------------------------------------------------------------------|
| `@db`     | `sysname`      | Database name. `null` or omitted resolves to the current database. |
| `@schema` | `sysname`      | Schema name. `null` resolves to `dbo` (or the default schema).     |
| `@name`   | `sysname`      | Object name. Required.                                             |
| `@type`   | `nvarchar(60)` | Object type code passed to SQL Server `object_id`. Defaults to `'U'` (table) when `null`. |

**Returns:** `int` — the object id of the resolved object, or `null` when the
object does not exist or the name cannot be resolved.

### Functions

| Function    | Alias | Parameters                                             | Returns | Description                              |
|-------------|-------|--------------------------------------------------------|---------|------------------------------------------|
| `object_id` | -     | `@db sysname, @schema sysname, @name sysname, @type nvarchar(60)` | `int` | Quoted object id lookup. |

---

## Specification

`@db`, `@schema`, and `@name` are resolved and quoted by `quote_name` before
calling the built-in `object_id`:

| Input combination                                  | Resolves to                              |
|----------------------------------------------------|------------------------------------------|
| `(null, null, 'Table', null)`                      | `[currentdb].[dbo].[Table]`              |
| `('mydb', null, 'Table', null)`                    | `[mydb].[dbo].[Table]`                   |
| `(null, 'sales', 'Table', null)`                   | `[currentdb].[sales].[Table]`            |
| `(null, null, '#Table', null)`                     | `[tempdb].[dbo].[Table]`                 |
| `('mydb', 'sales', '#Table', 'U')`                 | `[tempdb].[dbo].[Table]`                 |

Temp-table rules:

- When `@name` starts with `#`, the database is forced to `tempdb` and the
  schema is forced to `dbo`; any supplied `@db` or `@schema` is ignored.

---

## Behavior

- Resolves the name using `quote_name(@db, @schema, @name, null)` and calls
  `object_id(<quoted name>, @type)`.
- `@type` is passed through unchanged to SQL Server `object_id`; a `null`
  `@type` uses the SQL Server default of `'U'` (table).
- Supports temp tables (`#Table`) by resolving them in `tempdb.dbo`.
- Supports cross-database lookups when `@db` is supplied.
- Returns `null` when the object does not exist.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`; a missing object or unresolvable name
yields `null`.

---

## Examples

```sql
select m.object_id(null, null, N'Users', null);
select m.object_id(N'mydb', null, N'Users', null);
select m.object_id(null, N'sales', N'Orders', null);
select m.object_id(null, null, N'Orders', N'U');
select m.object_id(null, null, N'#Temp', null);
select m.object_id(N'mydb', N'sales', N'#Temp', N'U');
```

---

## Related

- [`create_table`](../../procedures/table/create_table.md) — create or converge a table
- [`drop_table`](../../procedures/table/drop_table.md) — drop a table
- [`table_exists`](../table/table_exists.md) — check whether a table exists
- [`type_exists`](../type/type_exists.md) — check whether a user-defined type exists
