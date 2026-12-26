# `pad_right`

Right-pads `@x` with `@ch` until it reaches `@size` characters.

"Characters" are UTF-16 code units, matching `len()` and `datalength()/2`.
A character outside the BMP (e.g. an emoji) counts as 2.

---

## Signature

```sql
create or alter function $(SchemaName).pad_right
(
    @x    nvarchar(max),
    @ch   nchar(1),
    @size int
)
returns nvarchar(max)
```

| Parameter | Type            | Description                                              |
|-----------|-----------------|----------------------------------------------------------|
| `@x`      | `nvarchar(max)` | Input string.                                            |
| `@ch`     | `nchar(1)`      | Single character used as the pad.                        |
| `@size`   | `int`           | Target minimum width in UTF-16 code units.               |

**Returns:** `nvarchar(max)` - the padded string, or `@x` unchanged.

---

## Specification

| Input condition                     | Result                                      |
|-------------------------------------|---------------------------------------------|
| `@x` is `null`                      | `null`                                      |
| `@size` is `null`                   | `@x` unchanged                              |
| `@size <= 0`                        | `@x` unchanged                              |
| length of `@x` >= `@size`           | `@x` unchanged                              |
| otherwise                           | `@x + replicate(@ch, @size - length)`       |

Length is measured as `datalength(@x) / 2` (UTF-16 code units).

---

## Behavior

- Right-pads with `replicate(@ch, @size - (datalength(@x) / 2))` appended to `@x`.
- Length is measured with `datalength(@x) / 2`, so surrogate pairs count as 2.
- Trailing spaces in `@x` are included in the length (unlike `len()`), because
  `datalength()` is used.
- If `@x` is already at least `@size` code units wide, `@x` is returned
  unchanged.
- Pure scalar function; no side effects.

---

## Convergence

Pure read/compute. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m.pad_right(N'7',   N'0', 3);  -- N'700'
select m.pad_right(N'123', N'0', 3);  -- N'123'
select m.pad_right(N'1',   N'0', 0);  -- N'1'
select m.pad_right(null,   N'0', 3);  -- null
```

---

## Related

- [`pad_left`](pad_left.md) - left-pad a string
- [`column_api`](../mold/functions/column/column_api.md) - scalar column property functions
