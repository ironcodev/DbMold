# `check_constraint_equals`

Returns 1 if the two given check constraint definitions are equal, 0 otherwise.
Both definitions are normalized before comparison.

---

## Signature

```sql
create or alter function check_constraint_equals
(
    @cc_definition_a nvarchar(max),
    @cc_definition_b nvarchar(max)
)
returns bit
```

| Parameter          | Type            | Description        |
|--------------------|-----------------|--------------------|
| `@cc_definition_a` | `nvarchar(max)` | Definition 1.      |
| `@cc_definition_b` | `nvarchar(max)` | Definition 2.      |

**Returns:** `bit` — `1` when the two normalized definitions are equal, `0`
otherwise.

---

## Specification

The function takes two positional arguments, not a JSON spec.

| Input              | Result                                              |
|--------------------|-----------------------------------------------------|
| Two equal definitions | `1`                                              |
| Two different definitions | `0`                                          |
| Both `NULL`        | `1`                                                 |
| One `NULL`, one non-`NULL` | `0`                                         |

---

## Behavior

- Both definitions are normalized via
  `_normalize_check_constraint_for_compare` before comparison.
- Comparison is case-sensitive (`Latin1_General_BIN2` collation).
- Two `NULL` definitions are considered equal (returns `1`); one `NULL` and one
  non-`NULL` returns `0`.
- No dependencies are checked and no DDL is executed.

---

## Convergence

Not applicable — this is a pure comparison function with no side effects.
Re-running it always returns the same result for the same inputs.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m.check_constraint_equals(N'Price > 0', N'[Price] > (0)');
-- returns 1

select m.check_constraint_equals(N'Price > 0', N'Price >= 0');
-- returns 0
```

---

## Related

- [`_normalize_check_constraint_for_compare`](_normalize_check_constraint_for_compare.md) — normalization used before comparison
- [`create_check_constraint`](create_check_constraint.md) — create or converge a check constraint
- [`drop_check_constraint`](drop_check_constraint.md) — drop a check constraint