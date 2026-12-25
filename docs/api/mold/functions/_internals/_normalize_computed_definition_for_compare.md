# `_normalize_computed_definition_for_compare`

Internal helper that canonicalizes a computed-column definition expression so
two textually different but equivalent definitions compare equal.

---

## Signature

```sql
create or alter function m._normalize_computed_definition_for_compare
(
    @expr nvarchar(max)
)
returns nvarchar(max)
```

| Parameter | Type            | Description                                  |
|-----------|-----------------|----------------------------------------------|
| `@expr`   | `nvarchar(max)` | Computed-column definition expression.       |

**Returns:** the canonicalized `nvarchar(max)` expression.

---

## Behavior

- Strips exactly one balanced outer wrapper via
  `_strip_redundant_parens`. It does not loop, so nested outer wrappers can
  remain:
  - `((A) OR (B))` becomes `(A) OR (B)`;
  - `(Price > 10)` becomes `Price > 10`;
  - `[price] > 10` is left unchanged (no enclosing wrapper).
- Then canonicalizes the result in this exact order:
  1. `_collapse_ws_outside_literals`
  2. `_lower_outside_literals`
  3. `_canon_ident_brackets`
  4. `_collapse_ws_outside_literals`
- Whitespace and case changes are applied outside string literals only, so
  literal contents are preserved.
- Identifier brackets are canonicalized by `_canon_ident_brackets`.
- The final whitespace collapse runs after bracket canonicalization.

---

## Convergence

Pure function; no table access or side effects. Safe to call any number of
times. Output is deterministic for a given input.

---

## Errors

None declared in the function; it propagates any error raised by the helpers it
calls.

---

## Examples

```sql
select m._normalize_computed_definition_for_compare(N'(Price > 10)');
-- Price > 10

select m._normalize_computed_definition_for_compare(N'((A) OR (B))');
-- (A) OR (B)
```

---

## Related

- [`_strip_redundant_parens`](_strip_redundant_parens.md)
- [`_collapse_ws_outside_literals`](_collapse_ws_outside_literals.md)
- [`_lower_outside_literals`](_lower_outside_literals.md)
- [`_canon_ident_brackets`](_canon_ident_brackets.md)
- [`column_api`](../column/column_api.md)
