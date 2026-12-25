# `_resolve_schema`

Internal helper that resolves the effective schema name from optional `@db`,
`@schema` and `@table` arguments, and always returns a non-null `sysname`
value.

---

## Signature

```sql
create or alter function m._resolve_schema
(
    @db     sysname,
    @schema sysname,
    @table  sysname
)
returns sysname
```

| Parameter | Type      | Description                                               |
|-----------|-----------|-----------------------------------------------------------|
| `@db`     | `sysname` | Requested database name; may be `null` or empty.          |
| `@schema` | `sysname` | Requested schema name; may be `null`.                     |
| `@table`  | `sysname` | Table name; inspected for a leading `#` (temp table).     |

**Returns:** `sysname`; never `null` for the inputs above.

---

## Specification

The result depends on the database name produced by `_resolve_db(@db, @table)`:

| Resolved database          | Result                                                  |
|----------------------------|---------------------------------------------------------|
| `'tempdb'`                 | `'dbo'`                                                 |
| `db_name()`                | `isnull(@schema, isnull(schema_name(), N'dbo'))`        |
| anything else              | `isnull(@schema, N'dbo')`                               |

---

## Behavior

- If `_resolve_db(@db, @table)` returns `'tempdb'` (i.e. `@table` starts with
  `#`, or the resolved database name equals `'tempdb'`), `@schema` is ignored
  and `'dbo'` is returned.
- Otherwise, if the resolved database equals `db_name()`:
  - returns `@schema` when it is not `null`;
  - otherwise returns `schema_name()`, falling back to `'dbo'` when
    `schema_name()` is `null`.
- Otherwise returns `@schema` when it is not `null`, falling back to `'dbo'`.
- Fallbacks use `isnull(@schema, ...)`; an empty string `@schema` is not
  replaced.
- Does not verify that the resolved database or schema actually exists.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m._resolve_schema(null, null, N'dbo.Users');   -- current schema or dbo
select m._resolve_schema(N'mydb', N'sales', N'Users'); -- sales
select m._resolve_schema(null, null, N'#Temp');        -- dbo
```

---

## Related

- [`_resolve_db`](_resolve_db.md) - resolves the database name used here
