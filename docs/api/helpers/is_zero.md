# `is_zero`

Returns `1` when a string represents a numeric value equal to zero, otherwise
`0`.

---

## Signature

```sql
create or alter function <schema>.is_zero
(
    @x varchar(50)
)
returns bit
```

| Parameter | Type         | Description                          |
|-----------|--------------|--------------------------------------|
| `@x`      | `varchar(50)`| String value to test for zero.       |

**Returns:** `bit` — `1` if `@x` is a decimal number and all of its significant
characters are `0`; otherwise `0`.

---

## Behavior

- `is_zero` combines `is_decimal(@x)` with a character check using bitwise `&`.
- The character check trims `@x`, removes `+`, `-`, `.`, and `0` characters, and
  trims again. If the remaining string is empty, the check yields `1`; otherwise
  it yields `0`.
- As a result, signed and zero-padded decimal forms such as `'0'`, `'-0'`,
  `'+0.0'`, `'00.00'`, and `' 0 '` are treated as zero.
- Non-zero numbers such as `'1'`, `'-0.1'`, and `'10.00'` return `0`.
- Non-numeric strings return `0` because `is_decimal(@x)` returns `0`, even if
  every remaining character would otherwise be stripped.
- Only the characters `+`, `-`, and `.` are stripped; other non-numeric
  characters are left in place.
- `@x` is not null-normalized in the body; the result follows the null behavior
  of `is_decimal` combined with the character check via bitwise `&`.
- The function is current-database only.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m.is_zero('0');        -- 1
select m.is_zero('+0.00');    -- 1
select m.is_zero('-0.0');     -- 1
select m.is_zero(' 0 ');      -- 1
select m.is_zero('0.1');      -- 0
select m.is_zero('10');       -- 0
select m.is_zero('abc');      -- 0
```

---

## Related

- [`is_decimal`](is_decimal.md) - checks whether a string is a decimal number
