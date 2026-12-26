# `trim_invisible_characters`

Trims invisible formatting characters from the beginning and end of an
`nvarchar(max)` string.

Characters are removed only from the leading and trailing edges; any invisible
characters in the middle of the string are preserved.

---

## Signature

```sql
create or alter function m.trim_invisible_characters
(
    @value nvarchar(max)
)
returns nvarchar(max)
```

| Parameter | Type           | Description                |
|-----------|----------------|----------------------------|
| `@value`  | `nvarchar(max)`| Input string to trim.      |

**Returns:** `nvarchar(max)` - `@value` with invisible characters removed from
both ends, or `null` when `@value` is `null`.

---

## Specification

The function strips code points matching any of the following from the start
and end of the string:

| Code points        | Description (informational)                                    |
|--------------------|----------------------------------------------------------------|
| `173`              | Soft hyphen                                                    |
| `847`              | Combining grapheme joiner                                     |
| `1564`             | Mongolian vowel separator                                      |
| `6158`             | Mongolian vowel separator                                      |
| `65279`            | Zero-width no-break space (BOM)                                |
| `8203` - `8207`    | Zero-width space / joiners / word joiner                       |
| `8234` - `8238`    | Directional embedding / override / isolate formatting controls |
| `8288` - `8303`    | Word joiner and invisible operators / fillers                  |

The same set is applied symmetrically: a leading loop trims from the left until
a character outside the set is found, then a trailing loop trims from the right
until a character outside the set is found.

---

## Behavior

- Returns `null` when `@value` is `null`.
- Returns an empty string when `@value` consists only of trimmable characters.
- Removes only leading and trailing trimmable characters; interior characters
  are untouched.
- Characters outside the listed set, including ordinary spaces and tabs, are
  never trimmed.
- The character count is tracked with `datalength(@value) / 2` (assuming
  `nvarchar`), and each trim removes one character from the appropriate end.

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
-- Trim a leading BOM and trailing zero-width space.
select m.trim_invisible_characters(nchar(65279) + N'hello' + nchar(8203));
-- returns N'hello'

-- Interior invisible characters are preserved.
select m.trim_invisible_characters(nchar(65279) + N'a' + nchar(8203) + N'b');
-- returns N'a' + nchar(8203) + N'b'

-- Ordinary whitespace is not trimmed.
select m.trim_invisible_characters(N'  hello  ');
-- returns N'  hello  '

-- Input of only invisible characters collapses to an empty string.
select m.trim_invisible_characters(nchar(65279) + nchar(8203));
-- returns N''

-- null input returns null.
select m.trim_invisible_characters(null);
-- returns null
```

---

## Related

- [`trim_trailing_zeros`](trim_trailing_zeros.md) - trim trailing zeros and a
  trailing decimal point
