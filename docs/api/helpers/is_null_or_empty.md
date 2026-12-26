# `is_null_or_empty`

Returns `1` when a string is `null` or has zero length; otherwise returns `0`.
Whitespace is not trimmed.

---

## Signature

```sql
create or alter function m.is_null_or_empty
(
    @x nvarchar(max)
)
returns bit
```

| Parameter | Type            | Description      |
|-----------|-----------------|------------------|
| `@x`      | `nvarchar(max)` | Value to test.   |

**Returns:** `bit` — `1` when `@x` is `null` or has `datalength(@x) = 0`;
`0` otherwise.

---

## Specification

- `@x` is `null` -> returns `1`.
- `datalength(@x) = 0` -> returns `1`.
- Any non-empty value, including whitespace-only strings -> returns `0`.

---

## Behavior

- Implemented as `case when @x is null or datalength(@x) = 0 then 1 else 0 end`.
- Unlike `is_empty`, this function does not trim whitespace; `N'   '` returns
  `0`.
- Because it uses `datalength`, an empty string and `N''` both return `1`.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m.is_null_or_empty(null);      -- 1
select m.is_null_or_empty(N'');       -- 1
select m.is_null_or_empty(N'   ');    -- 0
select m.is_null_or_empty(N'value');  -- 0
```

---

## Related

- [`is_empty`](is_empty.md) - test for `null` or empty after trimming whitespace
