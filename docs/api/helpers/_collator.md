# `_collator`

Internal scalar helper that optionally wraps an argument expression in `upper(...)`
based on a short collation name.

---

## Signature

```sql
create or alter function $(SchemaName)._collator
(
    @arg                   sysname,
    @collation_short_name  sysname
)
returns nvarchar(256)
```

| Parameter               | Type      | Description                                        |
|-------------------------|-----------|----------------------------------------------------|
| `@arg`                  | `sysname` | Expression or identifier to return.                |
| `@collation_short_name` | `sysname` | Short collation name controlling the transformation. |

**Returns:** `nvarchar(256)`. `upper(@arg)` when `@collation_short_name = 'bin-ci'`;
otherwise `@arg` unchanged.

---

## Specification

| `@collation_short_name` | Result             |
|-------------------------|--------------------|
| `'bin-ci'`              | `'upper(' + @arg + ')'` |
| anything else           | `@arg`             |

---

## Behavior

- Only the exact value `'bin-ci'` triggers wrapping; all other values, including
  `null`, return `@arg` unchanged.
- The returned string is `upper(` + `@arg` + `)`, not the evaluated value of
  `@arg`.
- Return value is `nvarchar(256)`; the concatenated expression is subject to that
  length.
- If `@arg` is `null` and `@collation_short_name = 'bin-ci'`, the result is
  `null`; for other short names it is `@arg` (`null`). If
  `@collation_short_name` is `null`, comparison is unknown and the `else` branch
  returns `@arg`.
- Equality of `@collation_short_name` uses the database's normal string
  comparison semantics.

---

## Convergence

Pure read/scalar computation. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m._collator(N'Name', N'bin-ci');  -- returns 'upper(Name)'
select m._collator(N'Name', N'ci-ai');   -- returns 'Name'
select m._collator(N'Name', null);       -- returns 'Name'
```

---

## Related

- [`_get_collation`](_get_collation.md) - resolve a collation name from a short name
- [`_collation_map`](_collation_map.md) - collation short-name lookup
