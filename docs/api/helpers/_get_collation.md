# `_get_collation`

Internal table-valued helper that resolves a collation name (or short name) to
the canonical collation entry in `_collation_map`, with a default fallback.

---

## Signature

```sql
create or alter function $(SchemaName)._get_collation
(
    @collation          sysname,
    @default_collation  sysname
)
returns @result table
(
    [name]  sysname null,
    [valid] bit
)
```

| Parameter            | Type      | Description                                             |
|----------------------|-----------|---------------------------------------------------------|
| `@collation`         | `sysname` | Collation name or short name to resolve.                |
| `@default_collation` | `sysname` | Collation name used when `@collation` is empty/whitespace. |

**Returns:** a table with columns:

| Column  | Type      | Description                                                  |
|---------|-----------|--------------------------------------------------------------|
| `name`  | `sysname` | Resolved canonical collation name; `null` if not found.      |
| `valid` | `bit`     | `1` when `name` is not `null`, otherwise `0`.                |

Exactly one row is always returned.

---

## Specification

- Input normalization:
  - `@collation` is trimmed and `null` becomes `''`.
  - `'cs'` is treated as `'cs-as'`.
  - `'ci'` is treated as `'ci-ai'`.
- If the normalized input is non-empty, it is matched against
  `_collation_map().name` or `_collation_map().short_name`.
- If the normalized input is empty, `name` is
  `isnull(@default_collation, N'Latin1_General_100_CI_AS_SC')`.
- `valid = 0` when `name` is `null`, otherwise `valid = 1`.

---

## Behavior

- Matching uses the exact string equality `[name] = @c or [short_name] = @c`.
- An empty or whitespace-only `@collation` (or `null`) selects the default;
  `@default_collation` itself is not trimmed.
- `'cs'` and `'ci'` aliases are expanded before lookup, so they resolve through
  `_collation_map` like any other short name.
- An unrecognized non-empty input produces one row with `name = null` and
  `valid = 0`.
- The default path always yields a non-null `name` because of the final
  `isnull(..., N'Latin1_General_100_CI_AS_SC')` fallback, and therefore
  `valid = 1`.

---

## Convergence

Pure read from `_collation_map`. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select * from m._get_collation(N'cs', N'Latin1_General_100_CI_AS_SC');
select * from m._get_collation(N'Latin1_General_100_CI_AS', null);
select * from m._get_collation(N'  ', N'Latin1_General_100_CI_AS_SC');
select * from m._get_collation(N'not-a-collation', null);
```

---

## Related

- [`_collator`](_collator.md) - expression wrapper for `'bin-ci'`
- [`_collation_map`](_collation_map.md) - collation name/short-name mapping
