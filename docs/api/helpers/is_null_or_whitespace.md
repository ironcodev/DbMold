# `is_null_or_whitespace`

Returns `1` when a value is `null` or consists only of whitespace, and `0`
otherwise.

---

## Signature

```sql
create or alter function m.is_null_or_whitespace
(
    @value nvarchar(max)
)
returns bit
```

| Parameter | Type            | Description                                  |
|-----------|-----------------|----------------------------------------------|
| `@value`  | `nvarchar(max)` | Value to test for `null` or whitespace-only. |

**Returns:** `bit` — `1` if `@value` is `null` or has zero length after
whitespace removal, otherwise `0`.

---

## Specification

| Input                     | Result |
|---------------------------|--------|
| `null`                    | `1`    |
| `N''`                     | `1`    |
| `N'   '`                  | `1`    |
| whitespace-only           | `1`    |
| non-empty, non-whitespace | `0`    |
| non-whitespace with spaces| `0`    |

---

## Behavior

- Checks `@value is null` first and returns `1`.
- Otherwise calls `m.trim_whitespace(@value)` and tests
  `datalength(...) = 0`; returns `1` when the trimmed value has zero length,
  else `0`.
- Masks the difference between `null` and empty/whitespace strings for callers
  that treat both as "no value".

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m.is_null_or_whitespace(null);        -- 1
select m.is_null_or_whitespace(N'');          -- 1
select m.is_null_or_whitespace(N'   ');       -- 1
select m.is_null_or_whitespace(N'  a  ');     -- 0
```

---

## Related

- [`is_whitespace`](is_whitespace.md) - whitespace-only test where `null` returns `0`
- `m.trim_whitespace` - trims whitespace before the length check
