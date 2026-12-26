# `is_empty`

Returns `1` when a string is `null` or contains only whitespace; otherwise
returns `0`. Whitespace characters are removed with `trim_whitespace` before the
length check.

---

## Signature

```sql
create or alter function m.is_empty
(
    @value nvarchar(max)
)
returns bit
```

| Parameter | Type           | Description                         |
|-----------|----------------|-------------------------------------|
| `@value`  | `nvarchar(max)` | Value to test.                     |

**Returns:** `bit` — `1` when `@value` is `null` or empty after whitespace
trimming; `0` otherwise.

---

## Specification

- `@value` is `null` -> returns `1`.
- `datalength(trim_whitespace(@value)) = 0` -> returns `1`.
- Any remaining content after trimming whitespace -> returns `0`.

---

## Behavior

- Implemented as `case when @value is null or datalength(m.trim_whitespace(@value)) = 0 then 1 else 0 end`.
- Because it trims whitespace first, `''`, `' '`, `char(9)`, and other
  whitespace-only inputs all return `1`.
- Does not distinguish between `null` and empty/whitespace-only input; use
  `is_null_or_empty` when only `null` and zero-length strings should match.
- The test is based on `datalength`, so it reflects byte length after trimming
  rather than character count.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m.is_empty(null);          -- 1
select m.is_empty(N'');           -- 1
select m.is_empty(N'   ');        -- 1
select m.is_empty(N' value ');    -- 0
```

---

## Related

- [`is_null_or_empty`](is_null_or_empty.md) - test for `null` or zero-length string without trimming
- [`trim_whitespace`](trim_whitespace.md) - whitespace removal used by this function
