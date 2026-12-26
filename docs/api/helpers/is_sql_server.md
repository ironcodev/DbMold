# `is_sql_server`

Tests whether the current SQL Server version equals a supplied version number.

---

## Signature

```sql
create or alter function $(SchemaName).is_sql_server
(
    @version int
)
returns bit
```

| Parameter  | Type  | Description                                              |
|------------|-------|----------------------------------------------------------|
| `@version` | `int` | Version number to compare with the current server version. |

**Returns:** `bit` — `1` when the current server version equals `@version`,
otherwise `0`.

### Functions

| Function        | Returns | Description                                            |
|-----------------|---------|--------------------------------------------------------|
| `is_sql_server` | `bit`   | 1 if the current server version equals `@version`.     |

---

## Specification

The comparison uses:

```sql
(select [version] from $(SchemaName).server_version()) = @version
```

---

## Behavior

- Reads the current server version through
  `$(SchemaName).server_version()` and compares it with `@version`.
- Returns `1` only on an exact version match; it is not a minimum-version or
  range check.
- Returns `0` when `@version` does not match, including when `@version` is
  `null`.
- Does not validate `@version` and does not `throw`.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m.is_sql_server(2019); -- 1 on SQL Server 2019, otherwise 0
select m.is_sql_server(2025); -- 1 on SQL Server 2025, otherwise 0
select m.is_sql_server(null); -- 0
```

---

## Related

- [`is_json_array`](is_json_array.md) - test whether a value is a valid JSON array
