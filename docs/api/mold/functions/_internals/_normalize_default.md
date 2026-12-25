# `_normalize_default`

Internal helper that normalizes a default-constraint definition for comparison.

---

## Signature

```sql
create or alter function m._normalize_default
(
    @default nvarchar(max)
)
returns nvarchar(max)
```

| Parameter  | Type            | Description                                 |
|------------|-----------------|---------------------------------------------|
| `@default` | `nvarchar(max)` | Default-constraint definition to normalize. |

**Returns:** the normalized `nvarchar(max)` definition, or `null` when
`@default` is `null`.

---

## Behavior

- Returns `null` immediately when `@default is null`.
- Peels a first balanced outer wrapper with `_strip_one_outer_paren` (which also
  trims whitespace).
- Attempts a second peel with `_strip_one_outer_paren`.
- If the second peel removed another wrapper (`@s2 <> @s1`) **and**
  `_is_simple_value(@s2) = 1` (no top-level binary operator), returns the
  double-peeled value `@s2`; otherwise returns the single-peel result `@s1`.
- In practice the implementation performs at most two peels; the outer
  comment's "up to 10 levels" is not implemented as a loop.

---

## Convergence

Pure function; no table access or side effects. Safe to call any number of
times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m._normalize_default(N'((10))');       -- 10
select m._normalize_default(N'(getdate())');  -- getdate()
select m._normalize_default(N'N''x''');       -- N'x'
select m._normalize_default(null);            -- null
```

---

## Related

- [`_strip_one_outer_paren`](_strip_one_outer_paren.md)
- [`_is_simple_value`](_is_simple_value.md)
- [`column_api`](../column/column_api.md)
