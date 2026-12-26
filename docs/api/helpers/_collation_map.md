# `_collation_map`

Internal inline table-valued helper that expands the configured
`compare-collations` setting into a mapping of collation names to short names.

Configuration is read from `get_config('compare-collations')`, which is expected
to be a comma-separated list of `name:short_name` pairs. Each pair is parsed and
returned as a row.

---

## Signature

```sql
create or alter function _collation_map()
returns table
```

| Parameter | Type | Description                                       |
|-----------|------|---------------------------------------------------|
| none      | -    | Takes no arguments; reads configuration with `get_config`. |

**Returns:** table with the following columns.

| Column       | Source                    | Description                                      |
|--------------|---------------------------|--------------------------------------------------|
| `name`       | `split_pair.left`         | Left side of each configured `:` pair.           |
| `short_name` | `split_pair.right`        | Right side of each configured `:` pair.          |

---

## Specification

- Reads `get_config('compare-collations')` and splits it on `N','` with
  `string_split`.
- Each comma-separated item is split on `N':'` with `split_pair`, exposing
  `left` and `right`.
- `name` is `p.left`; `short_name` is `p.right`.
- Rows are filtered with
  `len(trim(isnull(p.left + p.right, N''))) > 0`, so pairs where both sides are
  empty or null are omitted.

---

## Behavior

- Returns zero rows when `get_config('compare-collations')` is `null` or yields
  no items.
- A pair with only one populated side (for example `name:` or `:short_name`) is
  kept because the concatenation is non-empty.
- The function is inline table-valued (`returns table` with a single `return`
  over a `select`).
- Relies on `get_config` and `split_pair` in the same schema.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select *
from m._collation_map();

select name, short_name
from m._collation_map()
order by name;
```

---

## Related

- [`trim_whitespace`](trim_whitespace.md) - Unicode-aware whitespace trimming helper
