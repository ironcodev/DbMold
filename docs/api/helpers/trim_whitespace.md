# `trim_whitespace`

Unicode-aware whitespace trimming functions for `nvarchar(max)` values. The file
defines three scalar functions: `ltrim_whitespace`, `rtrim_whitespace`, and
`trim_whitespace`.

All three accept a single `nvarchar(max)` value and return `nvarchar(max)`. A
`null` input returns `null`.

---

## Signature

All functions share this shape:

```sql
create or alter function <function_name>
(
    @value nvarchar(max)
)
returns nvarchar(max)
```

| Parameter | Type            | Description                              |
|-----------|-----------------|------------------------------------------|
| `@value`  | `nvarchar(max)` | The string to trim. `null` returns `null`. |

**Returns:** `nvarchar(max)` — the input with leading and/or trailing
whitespace removed according to the function used.

### Functions

| Function           | Returns           | Description                                                    |
|--------------------|-------------------|----------------------------------------------------------------|
| `ltrim_whitespace` | `nvarchar(max)`   | Removes leading whitespace code points from `@value`.          |
| `rtrim_whitespace` | `nvarchar(max)`   | Removes trailing whitespace code points from `@value`.         |
| `trim_whitespace`  | `nvarchar(max)`   | Removes leading and trailing whitespace code points.           |

---

## Specification

Whitespace is determined per character/code unit using `unicode(left(@value, 1))`.
A code point is treated as whitespace when it is any of:

| Code point(s)        | Description                                  |
|----------------------|----------------------------------------------|
| 9 – 13               | Tab, LF, VT, FF, CR                          |
| 32                   | U+0020 SPACE                                 |
| 133                  | U+0085 NEXT LINE                             |
| 160                  | U+00A0 NO-BREAK SPACE                        |
| 8192 – 8202          | U+2000 – U+200A spacing characters           |
| 8232                 | U+2028 LINE SEPARATOR                        |
| 8233                 | U+2029 PARAGRAPH SEPARATOR                   |
| 8239                 | U+202F NARROW NO-BREAK SPACE                 |
| 5760                 | U+1680 OGHAM SPACE MARK                      |
| 8287                 | U+205F MEDIUM MATHEMATICAL SPACE             |
| 12288                | U+3000 IDEOGRAPHIC SPACE                     |

---

## Behavior

- `ltrim_whitespace` loops while `datalength(@value) > 0`, inspects the first
  character with `unicode(left(@value, 1))`, and trims it with
  `substring(@value, 2, datalength(@value) / 2)` when it is a whitespace code
  point. It stops at the first non-whitespace character and returns the
  remainder.
- `ltrim_whitespace` returns `null` immediately when `@value is null`.
- `rtrim_whitespace` is implemented as
  `reverse(ltrim_whitespace(reverse(@value)))`.
- `trim_whitespace` is implemented as
  `ltrim_whitespace(rtrim_whitespace(@value))`.
- Because the trailing functions delegate through `reverse`, a `null` input
  returns `null` for all three functions.
- Empty strings and strings consisting only of whitespace trim to an empty
  string (`N''`).

---

## Convergence

Pure read. Deterministic scalar functions with no side effects; safe to call any
number of times.

---

## Errors

None. The functions do not `throw`.

---

## Examples

```sql
select m.ltrim_whitespace(N'   hello');
select m.rtrim_whitespace(N'hello   ');
select m.trim_whitespace(N'  hello  ');
select m.trim_whitespace(NCHAR(160) + N'hello' + NCHAR(12288));
select m.trim_whitespace(null);
```

---

## Related

- [`_collation_map`](_collation_map.md) - internal collation alias mapping helper
