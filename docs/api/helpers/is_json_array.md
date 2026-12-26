# `is_json_array`

Tests whether an `nvarchar(max)` value is a valid JSON array.

The function body is generated at install time based on
`$(SchemaName)._minimum_supported_server()`. On SQL Server 2025 and newer it
uses `isjson(@json, ARRAY)`; on older versions it checks that the input is
valid JSON and starts with `[` after leading whitespace.

---

## Signature

```sql
create or alter function $(SchemaName).is_json_array
(
    @json nvarchar(max)
)
returns bit
```

| Parameter | Type           | Description               |
|-----------|----------------|---------------------------|
| `@json`   | `nvarchar(max)` | JSON text to test.        |

**Returns:** `bit` — `1` if `@json` is a valid JSON array, otherwise `0`.

### Functions

| Function        | Returns | Description                                      |
|-----------------|---------|--------------------------------------------------|
| `is_json_array` | `bit`   | 1 if the input is a valid JSON array, else 0.    |

---

## Specification

| Target server version | Test                                                              |
|-----------------------|-------------------------------------------------------------------|
| 2025 or newer         | `isjson(@json, ARRAY) = 1`                                        |
| Older than 2025       | `isjson(@json) = 1` and the first non-whitespace character is `[` |

---

## Behavior

- Returns `1` only when the input is valid JSON representing an array.
- Uses `isjson(@json, ARRAY)` when the minimum supported server version is
  2025 or newer.
- On older versions, uses `isjson(@json)` and checks
  `left(ltrim(@json), 1) = N'['`. Leading whitespace is ignored by this check.
- Returns `0` for valid non-array JSON such as objects, strings, numbers,
  booleans, or `null`.
- Returns `0` for malformed JSON and for a `null` input.
- Invalid JSON does not raise an error; the predicate returns `0`.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m.is_json_array(N'[1, 2, 3]');   -- 1
select m.is_json_array(N'  [1, 2, 3]'); -- 1
select m.is_json_array(N'{"a": 1}');    -- 0
select m.is_json_array(N'not json');    -- 0
select m.is_json_array(null);            -- 0
```

---

## Related

- [`is_sql_server`](is_sql_server.md) - test the current SQL Server version
