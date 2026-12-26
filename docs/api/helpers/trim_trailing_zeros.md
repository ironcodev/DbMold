# `trim_trailing_zeros`

Removes trailing `'0'` characters from an `nvarchar(max)` string, then removes a
single trailing `'.'` if one remains.

---

## Signature

```sql
create or alter function m.trim_trailing_zeros
(
    @s nvarchar(max)
)
returns nvarchar(max)
```

| Parameter | Type            | Description                       |
|-----------|-----------------|-----------------------------------|
| `@s`      | `nvarchar(max)` | Input string to trim.             |

**Returns:** `nvarchar(max)` - `@s` with all trailing `'0'` characters removed
and a resulting trailing `'.'` removed as well.

---

## Specification

1. While `len(@s) > 0` and the last character is `'0'`, remove the last
   character.
2. After the loop, if the last character is `'.'`, remove it.
3. Return the resulting string.

---

## Behavior

- Removes every trailing `'0'` character, not just fractional zeros; the
  function does not inspect whether a decimal point is present before stripping
  zeros.
- Removes at most one trailing `'.'`, after the zero-trimming loop has finished.
- `null` input returns `null` (the loop and the final test evaluate to unknown,
  so no modification occurs).
- An input consisting only of `'0'` characters returns an empty string.
- A string with no trailing zeros or decimal point is returned unchanged.

---

## Convergence

Pure read. Safe to call any number of times; the same input always yields the
same output.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m.trim_trailing_zeros(N'12.3400');
-- returns N'12.34'

select m.trim_trailing_zeros(N'12.00');
-- returns N'12'

select m.trim_trailing_zeros(N'100');
-- returns N'1'

select m.trim_trailing_zeros(N'0');
-- returns N''

select m.trim_trailing_zeros(N'12.5');
-- returns N'12.5'

select m.trim_trailing_zeros(null);
-- returns null
```

---

## Related

- [`trim_invisible_characters`](trim_invisible_characters.md) - trim invisible
  formatting characters from both ends of a string
