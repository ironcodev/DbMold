# `is_decimal`

Returns whether a string is a valid decimal number.

`is_decimal` is a scalar helper function. It rejects empty input, accepts an
optional leading sign, and validates the integer and fractional parts
separately. It delegates to `is_empty` and `is_integer`.

---

## Signature

```sql
create or alter function $(SchemaName).is_decimal
(
    @x varchar(50)
)
returns bit
```

| Parameter | Type         | Description              |
|-----------|--------------|--------------------------|
| `@x`      | `varchar(50)` | String to validate.      |

**Returns:** `bit`

- `1` - `@x` is a valid decimal number.
- `0` - `@x` is empty or is not a valid decimal number.

---

## Behavior

- Empty input returns `0` (checked first via `is_empty(@x)`).
- If `@x` contains no `.`, the result is `is_integer(@x)`.
- If `@x` contains a `.`:
  - The first `.` is the split point (`charindex('.', @x)`).
  - The left part is the text before the first `.`, left-trimmed; it is empty
    when the `.` is the first character.
  - The right part is the text after the first `.`, left-trimmed.
  - Both parts empty (`'.'`) returns `0`.
  - Empty left part (`'.5'`) returns `is_integer(@right)`.
  - Empty right part (`'5.'`) returns `is_integer(@left)`.
  - Otherwise returns `is_integer(@left) & is_integer(@right)`.
- Only the leading whitespace of each part is trimmed; embedded or trailing
  whitespace makes the corresponding `is_integer` check fail.
- A value with more than one `.` fails because the right part still contains a
  `.` and `is_integer` rejects it.
- Only one optional leading sign is allowed, and only at the start of a part
  validated by `is_integer` (for example `'-12.5'` is valid, while `'1.-2'` is
  not).
- If `@x` is `null`, the checked branches do not match and the function returns
  `0`.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m.is_decimal('12');        -- 1
select m.is_decimal('12.34');     -- 1
select m.is_decimal('-12.34');    -- 1
select m.is_decimal('+0.5');      -- 1
select m.is_decimal('.5');        -- 1
select m.is_decimal('5.');        -- 1
select m.is_decimal(' .5');       -- 1
select m.is_decimal('.');         -- 0
select m.is_decimal('');          -- 0
select m.is_decimal('1.2.3');     -- 0
select m.is_decimal('1,5');       -- 0
select m.is_decimal('abc');       -- 0
```

---

## Related

- [`is_integer`](is_integer.md) - integer string validation used for each part
