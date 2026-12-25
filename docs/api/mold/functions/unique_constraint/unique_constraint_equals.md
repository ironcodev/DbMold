# `unique_constraint_equals`

Returns 1 if the two given unique constraint definitions are equal, 0 otherwise.
A definition is an ordered, comma-separated list of key columns, each optionally
followed by `ASC`/`DESC`. Both definitions are normalized before comparison.

---

## Signature

```sql
create or alter function unique_constraint_equals
(
    @uc_definition_a nvarchar(max),
    @uc_definition_b nvarchar(max)
)
returns bit
```

Alias: `m.uc_equals` — delegates to `unique_constraint_equals` with the same
signature and return type.

| Parameter         | Type            | Description   |
|-------------------|-----------------|---------------|
| `@uc_definition_a` | `nvarchar(max)` | Definition 1. |
| `@uc_definition_b` | `nvarchar(max)` | Definition 2. |

**Returns:** `bit` — `1` when the two normalized definitions are equal, `0`
otherwise.

---

## Specification

The function takes two positional arguments, not a JSON spec. Each argument is
a comma-separated list of key columns in key order, each optionally followed by
a sort direction.

| Input                              | Result |
|------------------------------------|--------|
| Two equal definitions              | `1`    |
| Two different definitions          | `0`    |
| Both `NULL`                        | `1`    |
| One `NULL`, one non-`NULL`         | `0`    |

---

## Behavior

- Both definitions are normalized via
  `_normalize_unique_constraint_for_compare` before comparison. Brackets,
  whitespace, and case of `ASC`/`DESC` do not affect equality; column order and
  sort direction do.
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
select m.unique_constraint_equals(N'a, b', N'[a] ASC, [b]');
-- returns 1

select m.unique_constraint_equals(N'a, b', N'b, a');
-- returns 0

select m.unique_constraint_equals(N'a DESC', N'a desc');
-- returns 1
```

---

## Related

- [`_normalize_unique_constraint_for_compare`](_normalize_unique_constraint_for_compare.md) — normalization used before comparison
- [`unique_constraint_info`](unique_constraint_info.md) — read unique constraint metadata
- [`unique_constraint_exists`](unique_constraint_exists.md) — check whether a unique constraint exists
