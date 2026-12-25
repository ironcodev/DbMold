# `_normalize_check_constraint`

Internal scalar helper that normalizes a CHECK constraint expression for
structural comparison. `sys.check_constraints.definition` returns SQL Server's
normalized form (bracketed identifiers, redundant parentheses around operands),
which never equals the caller's raw expression text.

The underscore prefix marks this as an internal helper; it is not part of the
public API surface.

---

## Signature

```sql
create or alter function m._normalize_check_constraint
(
    @expression nvarchar(max)
)
returns nvarchar(max)
```

| Parameter     | Type            | Description                                  |
|---------------|-----------------|----------------------------------------------|
| `@expression` | `nvarchar(max)` | CHECK constraint expression text to normalize. |

**Returns:** `nvarchar(max)` — the normalized expression, or `null` when
`@expression` is `null`.

---

## Behavior

- `null` input returns `null`; the empty string `N''` returns `N''`.
- Peels one balanced outer wrapper using `_strip_one_outer_paren` (literal-aware).
- A second peel is attempted with `_strip_one_outer_paren`; it is kept **only**
  when the result differs from the first peel and `_is_simple_value` returns `1`.
  This collapses `((1))` to `1` while leaving `((A) OR (B))` as `(A) OR (B)`.
- Otherwise the result of the first peel is returned.
- Structural comparison caveats from the header comment:
  - Expressions differing only in whitespace, identifier quoting, parentheses
    or letter case are intended to compare equal.
  - Grouping parentheses may be collapsed (e.g. `a and (b or c)` vs
    `(a and b) or c`), so callers must accept that edge case.
  - Whitespace inside string literals is removed as well (`N'a b'` -> `N'ab'`).

---

## Convergence

Pure read. Safe to call any number of times; deterministic for the same input.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m._normalize_check_constraint(N'(Price > 10)');
select m._normalize_check_constraint(N'((1))');
select m._normalize_check_constraint(N'((A) OR (B))');
select m._normalize_check_constraint(null);   -- null
```

---

## Related

- [`_normalize_check_constraint_for_compare`](_normalize_check_constraint_for_compare.md) - companion comparison normalizer
