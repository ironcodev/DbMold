# `_normalize_index_filter_for_compare`

Internal helper that normalizes an index filter expression into a canonical
text form suitable for comparison.

The function removes one redundant balanced outer wrapper (without looping),
then canonicalizes whitespace, case, and simple identifier brackets outside
string literals.

---

## Signature

```sql
create or alter function $(SchemaName)._normalize_index_filter_for_compare
(
    @expr nvarchar(max)
)
returns nvarchar(max)
```

| Parameter | Type            | Description                         |
|-----------|-----------------|-------------------------------------|
| `@expr`   | `nvarchar(max)` | Index filter expression to normalize. |

**Returns:** `nvarchar(max)` - the normalized filter expression text.

---

## Behavior

- **Single outer wrapper:** strips exactly one balanced outer wrapper via
  `_strip_redundant_parens`; it does **not** loop.
  - `((A) OR (B))` becomes `(A) OR (B)` (one wrapper removed, then stops).
  - `(Price > 10)` becomes `Price > 10`.
  - `[price] > 10` is unchanged (no outer wrapper).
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
select m._normalize_index_filter_for_compare(N'((A) OR (B))'); -- (A) OR (B)
select m._normalize_index_filter_for_compare(N'(Price > 10)'); -- Price > 10
select m._normalize_index_filter_for_compare(N'[price] > 10'); -- price > 10
select m._normalize_index_filter_for_compare(N'  [Price] > 10  AND  [Qty] <> 0');
```

---

## Related

- [`_normalize_default_for_compare`](_normalize_default_for_compare.md) - default expression normalization
- [`_strip_redundant_parens`](_strip_redundant_parens.md) - single-wrapper stripping
- [`column_api`](../column/column_api.md) - column property helpers
