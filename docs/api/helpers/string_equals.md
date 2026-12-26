# `string_equals`

Compares two strings using a collation, with optional trimming, and returns `1`
when they compare equal or `0` otherwise.

---

## Signature

```sql
create or alter function m.string_equals
(
    @a          nvarchar(max),
    @b          nvarchar(max),
    @trim       bit,
    @collation  sysname
)
returns bit
```

| Parameter | Type            | Description                                             |
|-----------|-----------------|---------------------------------------------------------|
| `@a`      | `nvarchar(max)` | First string to compare.                                |
| `@b`      | `nvarchar(max)` | Second string to compare.                               |
| `@trim`   | `bit`           | `1` trims both values before comparing; `0` does not.   |
| `@collation` | `sysname`    | Collation to compare under; default behavior is that of `string_compare` (Latin1_General_100_CI_AS_SC when null/empty). |

**Returns:** `bit` - `1` when `string_compare(@a, @b, @trim, @collation) = 0`,
otherwise `0`.

---

## Behavior

- Delegates to `m.string_compare` and maps a result of `0` to `1`.
- Any other result, including `null` from `string_compare`, maps to `0` because
  the `case` condition is not true.
- `null` inputs are treated as the empty string by `string_compare`; for example
  `string_equals(null, '', ...)` returns `1`. To distinguish `null` from `''`,
  check `@a is null and @b is null` before calling.
- When `@trim = 1` both values are trimmed before comparison.
- Collation controls case and accent sensitivity: case-insensitive collations
  treat `'a'` and `'A'` as equal; a case-sensitive collation such as `'cs-as'`
  does not.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m.string_equals(N' a ', N'a', 1, null);       -- 1 (trim, case-insensitive)
select m.string_equals(N'a', N'A', 0, '');            -- 1 (no trim, case-insensitive)
select m.string_equals(N'a', N'A', 0, 'cs-as');       -- 0 (no trim, case-sensitive)
select m.string_equals(null, N'', 0, null);           -- 1 (null treated as '')
```

---

## Related

- [`string_compare`](string_compare.md) - underlying three-way string comparison
- [`shift_left`](shift_left.md) - bit-shifting helper
