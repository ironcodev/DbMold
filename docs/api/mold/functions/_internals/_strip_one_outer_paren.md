# `_strip_one_outer_paren`

Internal helper that removes exactly one balanced outer pair of parentheses
when — and only when — the leading `(` matches the trailing `)` and nothing
closes earlier.

> Internal helper (`_`-prefixed). Not part of the public API surface.

---

## Signature

```sql
create or alter function m._strip_one_outer_paren
(
    @expr nvarchar(max)
)
returns nvarchar(max)
```

| Parameter | Type            | Description                        |
|-----------|-----------------|------------------------------------|
| `@expr`   | `nvarchar(max)` | Expression text to unwrap.         |

**Returns:** `nvarchar(max)` — the trimmed expression with one outer paren
pair removed when it wraps the whole expression; otherwise the trimmed input
unchanged.

---

## Specification

| Aspect       | Value                                                              |
|--------------|--------------------------------------------------------------------|
| Input        | Any `nvarchar(max)` expression text.                               |
| Output       | Trimmed expression, optionally with one outer paren pair removed.  |
| Side effects | None (pure scalar function).                                       |

---

## Behavior

- Leading and trailing whitespace is trimmed first with `ltrim(rtrim(@expr))`.
  The function always returns the trimmed text.
- If the trimmed text is shorter than 2 characters, or does not start with `(`
  and end with `)`, it is returned unchanged.
- Otherwise it scans the text tracking parenthesis depth, skipping over
  `'...'`, `N'...'`, `"..."`, and `[...]` so parentheses inside
  literals/quoted identifiers are not counted:
  - Inside `'...'` and `"..."`, a doubled delimiter (`''` or `""`) is treated
    as an escaped quote.
  - `[...]` ends at the first `]`; doubled `]` is not treated as an escape.
- If depth returns to `0` before the final character (the leading `(` closes
  early), the trimmed input is returned unchanged.
- If depth is not `0` at the end (unbalanced parentheses), the trimmed input is
  returned unchanged.
- If the leading `(` matches the final `)`, the outer pair is removed with
  `substring(@s, 2, @len - 2)`. Whitespace inside the removed pair is kept.

---

## Convergence

Pure, deterministic read with no side effects. Safe to call any number of
times; however, it is **not idempotent**: each call removes at most one outer
pair, so `((a))` becomes `(a)` and then `a`.

---

## Errors

None. The function does not `throw`; non-wrapping, early-closing, or unbalanced
input is returned unchanged.

---

## Examples

```sql
select m._strip_one_outer_paren(N'(a + b)');
-- 'a + b'

select m._strip_one_outer_paren(N'((a))');
-- '(a)'

select m._strip_one_outer_paren(N'(a) + (b)');
-- '(a) + (b)'

select m._strip_one_outer_paren(N'  (a)  ');
-- 'a'

select m._strip_one_outer_paren(N'(a + (b))');
-- 'a + (b)'

select m._strip_one_outer_paren(N'(''('') ((1))');
-- '(''('') ((1))'

select m._strip_one_outer_paren(null);
-- null
```

---

## Related

- [`_lower_outside_literals`](_lower_outside_literals.md) - lowercase text
  outside literals/quoted identifiers
- [`column_api`](../column/column_api.md) - scalar column property functions
