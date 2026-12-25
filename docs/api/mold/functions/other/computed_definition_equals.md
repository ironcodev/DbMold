# `computed_definition_equals`

Compares two computed column definitions for semantic equality after
normalization.

---

## Signature

```sql
create or alter function $(SchemaName).computed_definition_equals
(
    @a nvarchar(max),
    @b nvarchar(max)
)
returns bit
```

| Parameter | Type            | Description                                  |
|-----------|-----------------|----------------------------------------------|
| `@a`      | `nvarchar(max)` | First computed column definition.            |
| `@b`      | `nvarchar(max)` | Second computed column definition.           |

**Returns:** `bit` — `1` when the two definitions are considered equal, `0`
otherwise.

---

## Behavior

- When both `@a` and `@b` are `null`, the function returns `1`.
- When exactly one of `@a` and `@b` is `null`, the function returns `0`.
- Otherwise, both inputs are passed through
  `_normalize_computed_definition_for_compare` and the normalized results are
  compared with the `Latin1_General_BIN2` collation. The function returns `1`
  when they match, otherwise `0`.
- Normalization is applied to both inputs before comparison, so equivalent
  computed definitions that differ only in formatting or normalization
  differences compare equal.
- Comparison is case-sensitive and accent-sensitive due to the
  `Latin1_General_BIN2` collation.
- The function is a pure scalar comparison against the two supplied values; it
  reads no schema metadata itself.

---

## Convergence

Pure read. Deterministic for the same inputs and safe to call any number of
times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m.computed_definition_equals(N'([a]+[b])', N'([a] + [b])');
select m.computed_definition_equals(null, null);          -- 1
select m.computed_definition_equals(N'([a]+[b])', null);  -- 0
```

---

## Related

- [`column_formula`](../column/column_api.md) - normalized computed definition
  of a column
- [`column_api`](../column/column_api.md) - scalar column property functions
