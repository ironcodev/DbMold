# `_resolve_db`

Internal helper that resolves the effective database name for an operation from
an optional `@db` argument and a `@table` name, and always returns a non-null
`sysname` value.

---

## Signature

```sql
create or alter function m._resolve_db
(
    @db    sysname,
    @table sysname
)
returns sysname
```

| Parameter | Type      | Description                                              |
|-----------|-----------|----------------------------------------------------------|
| `@db`     | `sysname` | Requested database name; may be `null` or empty.         |
| `@table`  | `sysname` | Table name; inspected for a leading `#` (temp table).    |

**Returns:** `sysname`; never `null` for the inputs above.

---

## Specification

| Input                                   | Result                |
|-----------------------------------------|-----------------------|
| `_resolve_db(null, null)`               | `db_name()`           |
| `_resolve_db('', null)`                 | `db_name()`           |
| `_resolve_db('', '')`                   | `db_name()`           |
| `_resolve_db('mydb', 'Table')`          | `'mydb'`              |
| `_resolve_db(null, 'Table')`            | `db_name()`           |
| `_resolve_db(null, '#Table')`           | `'tempdb'`            |
| `_resolve_db('mydb', '#Table')`         | `'tempdb'`            |

---

## Behavior

- If `@table` starts with `#` (`left(@table, 1) = '#'`), `@db` is ignored and
  `'tempdb'` is returned.
- Otherwise, if `@db` is `null` or empty (`is_null_or_empty(@db) = 1`), the
  current database name `db_name()` is returned.
- Otherwise `@db` is returned unchanged.
- Does not verify that `@db` actually exists.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m._resolve_db(null, N'dbo.Users');     -- current database
select m._resolve_db(N'mydb', N'dbo.Users');  -- mydb
select m._resolve_db(N'mydb', N'#Temp');      -- tempdb
```

---

## Related

- [`_resolve_schema`](_resolve_schema.md) - resolves the schema using this database resolution
