# `_normalize_default_for_compare`

Internal helper that normalizes a column default expression into a canonical
text form suitable for comparison.

The function peels redundant outer parentheses around simple values, then
canonicalizes whitespace, case, and simple identifier brackets outside string
literals so that equivalent expressions produce the same text.

---

## Signature

```sql
create or alter function $(SchemaName)._normalize_default_for_compare
(
    @expr nvarchar(max)
)
returns nvarchar(max)
```

| Parameter | Type            | Description                         |
|-----------|-----------------|-------------------------------------|
| `@expr`   | `nvarchar(max)` | Default expression to normalize.    |

**Returns:** `nvarchar(max)` - the normalized expression text.

---

## Behavior

- **Outer parentheses:** strips one balanced outer wrapper via
  `_strip_one_outer_paren`.
- **Simple-value peeling:** repeatedly peels further outer parentheses while
  the inner expression is a simple value (as determined by `_is_simple_value`).
  For example, `((42))` and `(((42)))` collapse to `42`.
- **Compound expressions:** peeling stops once the inner expression is not a
  simple value. For example, `((1)+(2))` becomes `(1)+(2)` and is never reduced
  to `1)+(2`.
- **Canonicalization:** applies, in order:
  1. `_collapse_ws_outside_literals` - collapses whitespace outside literals.
  2. `_lower_outside_literals` - lower-cases text outside literals.
  3. `_canon_ident_brackets` - canonicalizes simple identifier brackets.
  4. `_collapse_ws_outside_literals` - collapses whitespace again after bracket
     canonicalization.
- Parentheses, case, and whitespace inside string literals are preserved.
- A `null` input propagates through the helpers and returns `null`.

---

## Convergence

Pure read. Safe to call any number of times; returns the same result for the
same input.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m._normalize_default_for_compare(N'((42))');          -- 42
select m._normalize_default_for_compare(N'(((42)))');        -- 42
select m._normalize_default_for_compare(N'((1)+(2))');       -- (1)+(2)
select m._normalize_default_for_compare(N'  [Price] > 10 ');
```

---

## Related

- [`column_default`](../column/column_api.md) - normalized column default value
- [`_normalize_index_filter_for_compare`](_normalize_index_filter_for_compare.md) - filter normalization
- [`_strip_one_outer_paren`](_strip_one_outer_paren.md) - balanced wrapper stripping
- [`_is_simple_value`](_is_simple_value.md) - simple-value predicate
