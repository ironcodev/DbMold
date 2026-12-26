# `quote`

Scalar helper that wraps a value in single quotes for dynamic T-SQL string
building.

---

## Signature

```sql
create or alter function m.quote
(
    @value nvarchar(max)
)
returns nvarchar(max)
```

| Parameter | Type            | Description                                              |
|-----------|-----------------|----------------------------------------------------------|
| `@value`  | `nvarchar(max)` | Value to quote; may be `null`, empty, or already quoted. |

**Returns:** `nvarchar(max)` — the quoted representation of `@value`.

---

## Specification

| Input                        | Result                          |
|------------------------------|---------------------------------|
| `null`                       | `N'null'`                       |
| starts and ends with `'`     | `@value` unchanged              |
| anything else                | `N'''' + @value + N''''`        |

---

## Behavior

- `null` becomes the literal string `N'null'` (not SQL `null`).
- A value whose first and last characters are both `'` is treated as already
  quoted and returned unchanged.
- Otherwise `@value` is wrapped in single quotes.
- Single quote characters inside `@value` are **not** escaped or doubled; the
  function only adds the outer quotes. Callers are responsible for escaping
  embedded quotes when building SQL literals.
- An empty string (`N''`) does not start or end with `'`, so it becomes `N''''`.

---

## Convergence

Pure read/write-free scalar computation. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m.quote(null);             -- N'null'
select m.quote(N'abc');           -- N'abc'
select m.quote(N'');              -- N''
select m.quote(N'''abc''');       -- N''abc'' (unchanged)
select m.quote(N'a''b');          -- N'a''b' (inner quote not escaped)
```

---

## Related

- [`split_pair`](split_pair.md) - split a value at the first occurrence of a separator
