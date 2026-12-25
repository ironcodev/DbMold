# `index_filter_equals`

Compares two index filter specifications after normalization and returns
whether they are equal.

---

## Signature

```sql
create or alter function index_filter_equals
(
    @a nvarchar(max),
    @b nvarchar(max)
)
returns bit
```

| Parameter | Type            | Description                           |
|-----------|-----------------|---------------------------------------|
| `@a`      | `nvarchar(max)` | First index filter specification.     |
| `@b`      | `nvarchar(max)` | Second index filter specification.    |

**Returns:** `bit` — `1` when both inputs are equal after normalization, `0`
otherwise.

---

## Specification

- `@a` and `@b` are plain `nvarchar(max)` filter specifications. The function
  itself does not parse JSON or validate syntax; canonicalization is delegated
  to `m._normalize_index_filter_for_compare`.
- Both inputs are normalized independently before comparison. Two inputs that
  normalize to the same text compare equal, even if their original spellings
  differ.
- The normalized values are compared using the `Latin1_General_BIN2`
  collation, so the final comparison is binary (case-sensitive and
  accent-sensitive).
- Null inputs are handled before normalization.

| `@a`   | `@b`   | Result                                              |
|--------|--------|-----------------------------------------------------|
| `null` | `null` | `1`                                                 |
| `null` | value  | `0`                                                 |
| value  | `null` | `0`                                                 |
| value  | value  | `1` if normalized values are equal, otherwise `0`   |

---

## Behavior

- If either input is null, returns `1` only when both inputs are null; the
  normalizer is not called in that case.
- Otherwise, normalizes `@a` and `@b` via
  `m._normalize_index_filter_for_compare` and compares the results with
  `collate Latin1_General_BIN2`.
- If either normalized value is null, the equality test is unknown and the
  `case` expression returns `0`.
- The function has no side effects and reads no catalog metadata.

---

## Convergence

Pure read — safe to call any number of times.

---

## Errors

None raised explicitly. Invalid filter text is not rejected by this function;
any rejection or canonicalization behavior comes from
`m._normalize_index_filter_for_compare`.

---

## Examples

```sql
-- both null: returns 1
select m.index_filter_equals(null, null) as both_null;

-- one null: returns 0
select m.index_filter_equals(null, N'{}') as one_null;

-- same specification: returns 1
declare @spec nvarchar(max) = N'{}';
select m.index_filter_equals(@spec, @spec) as same_spec;
```

---

## Related

- [`index_exists`](index_exists.md) — check whether a matching index exists
- [`index_info`](index_info.md) — inspect index metadata
- [`create_index`](create_index.md) — create or sync an index
- [`drop_index`](drop_index.md) — drop an index
