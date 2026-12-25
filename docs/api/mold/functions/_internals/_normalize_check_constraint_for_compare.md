# `_normalize_check_constraint_for_compare`

Internal scalar helper that canonicalizes a CHECK constraint expression for
comparison. It strips one redundant outer wrapper and then applies the
canonicalization passes.

The underscore prefix marks this as an internal helper; it is not part of the
public API surface.

---

## Signature

```sql
create or alter function m._normalize_check_constraint_for_compare
(
    @expr nvarchar(max)
)
returns nvarchar(max)
```

| Parameter | Type            | Description                               |
|-----------|-----------------|-------------------------------------------|
| `@expr`   | `nvarchar(max)` | CHECK constraint expression to normalize. |

**Returns:** `nvarchar(max)` — the canonicalized expression.

---

## Behavior

1. Strips exactly one balanced outer wrapper via `_strip_redundant_parens`; it
   does **not** loop:
   - `((A) OR (B))` -> `(A) OR (B)` (stop)
   - `(Price > 10)` -> `Price > 10`
   - `[price] > 10` -> unchanged (no wrapper)
2. Canonicalizes for comparison, in order:
   - `_collapse_ws_outside_literals`
   - `_lower_outside_literals`
   - `_canon_ident_brackets`
   - `_collapse_ws_outside_literals` (again, after bracket canonicalization)
3. Returns the resulting string.

---

## Convergence

Pure read. Safe to call any number of times; deterministic for the same input.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m._normalize_check_constraint_for_compare(N'(Price > 10)');
select m._normalize_check_constraint_for_compare(N'((A) OR (B))');
select m._normalize_check_constraint_for_compare(N'[price] > 10');
```

---

## Related

- [`_normalize_check_constraint`](_normalize_check_constraint.md) - companion check constraint normalizer
