# `is_whitespace`

Returns `1` when a value consists only of whitespace (space, tab, CR, LF), and
`0` otherwise.

---

## Signature

```sql
create or alter function m.is_whitespace
(
    @value nvarchar(max)
)
returns bit
```

| Parameter | Type            | Description                              |
|-----------|-----------------|------------------------------------------|
| `@value`  | `nvarchar(max)` | Value to test for whitespace-only content. |

**Returns:** `bit` — `1` if `@value` is non-null and has zero length after
whitespace removal, otherwise `0`.

---

## Specification

| Input                     | Result |
|---------------------------|--------|
| `null`                    | `0`    |
| `N''`                     | `1`    |
| `N'   '`                  | `1`    |
| `nchar(9)`                | `1`    |
| `N'  a  '`                | `0`    |
| `N'a' + nchar(10) + N'b'` | `0`    |

---

## Behavior

- A `null` value returns `0` (`null` is not whitespace).
- An empty string returns `1` (vacuously all-whitespace).
- Calls `m.trim_whitespace(@value)` and returns `1` when
  `datalength(...) = 0`, else `0`.
- Whitespace is space, tab, carriage return and line feed, as handled by
  `m.trim_whitespace`.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m.is_whitespace(N'   ');                -- 1
select m.is_whitespace(N'  a  ');              -- 0
select m.is_whitespace(N'');                   -- 1
select m.is_whitespace(null);                  -- 0
select m.is_whitespace(nchar(9));              -- 1
select m.is_whitespace(N'a' + nchar(10) + N'b'); -- 0
```

---

## Related

- [`is_null_or_whitespace`](is_null_or_whitespace.md) - returns `1` for `null` or whitespace-only
- `m.trim_whitespace` - trims whitespace before the length check
