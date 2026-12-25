# `_lower_outside_literals`

Internal helper that lowercases ASCII uppercase letters outside of string
literals and quoted identifiers, leaving literal and identifier content
untouched.

> Internal helper (`_`-prefixed). Not part of the public API surface.

---

## Signature

```sql
create or alter function m._lower_outside_literals
(
    @expr nvarchar(max)
)
returns nvarchar(max)
```

| Parameter | Type            | Description                       |
|-----------|-----------------|-----------------------------------|
| `@expr`   | `nvarchar(max)` | Expression text to normalize.     |

**Returns:** `nvarchar(max)` — the input with ASCII uppercase letters outside
literals/quoted identifiers lowercased; `null` when `@expr` is `null`.

---

## Specification

| Aspect       | Value                                                              |
|--------------|--------------------------------------------------------------------|
| Input        | Any `nvarchar(max)` expression text.                               |
| Output       | Same text, converted character by character.                       |
| Side effects | None (pure scalar function).                                       |

---

## Behavior

- Returns `null` immediately when `@expr` is `null`.
- Scans the input one character at a time:
  - When it sees `'`, `"`, or `[`, it enters quoted mode and copies the
    opening delimiter plus everything up to the matching closing delimiter
    (`'`, `"`, or `]` respectively) **verbatim**, without lowercasing.
  - Inside `'...'` and `"..."`, a doubled delimiter (`''` or `""`) is treated
    as an escaped quote and copied as-is.
  - `[...]` ends at the first `]`; doubled `]` is not treated as an escape.
  - Outside quoted regions, a character whose `unicode()` value is between
    `65` and `90` (ASCII `A`–`Z`) is replaced with `lower(@c)`.
  - All other characters (digits, punctuation, whitespace, non-ASCII letters)
    are copied unchanged.
- An unterminated literal or quoted identifier is copied to the end of the
  input without error.
- The input length is measured with `len(@expr)`, so trailing spaces are not
  preserved in the result.
- The comparison/scan is a simple character pass; it does not parse T-SQL
  syntax.

---

## Convergence

Pure, deterministic read with no side effects. Safe to call any number of
times; applying it twice yields the same result as applying it once.

---

## Errors

None. The function does not `throw`; malformed/unterminated quotes are copied
through as-is.

---

## Examples

```sql
select m._lower_outside_literals(N'SELECT A FROM T');
-- 'select a from t'

select m._lower_outside_literals(N'SELECT ''ABC'' FROM [MyTable]');
-- 'select ''ABC'' from [MyTable]'

select m._lower_outside_literals(N'SELECT "X"');
-- 'select "X"'

select m._lower_outside_literals(N'It''s OK');
-- 'it''s ok'

select m._lower_outside_literals(null);
-- null
```

---

## Related

- [`_strip_one_outer_paren`](_strip_one_outer_paren.md) - strip one balanced
  outer paren pair
- [`column_api`](../column/column_api.md) - scalar column property functions
