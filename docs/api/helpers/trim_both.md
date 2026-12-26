# `trim_both`

Removes every leading and trailing character in `@chars` from `@s`.

Equivalent to `trim(@chars from @s)` on SQL Server 2022, and to
`m.trim_left(m.trim_right(@s, @chars, @case_insensitive), @chars, @case_insensitive)`
on older versions.

---

## Signature

```sql
create or alter function m.trim_both
(
    @s                  nvarchar(max),
    @chars              nvarchar(100),
    @case_insensitive   bit
)
returns nvarchar(max)
```

| Parameter           | Type            | Description                                              |
|---------------------|-----------------|----------------------------------------------------------|
| `@s`                | `nvarchar(max)` | Input string to trim.                                    |
| `@chars`            | `nvarchar(100)` | Set of characters to remove from both ends.              |
| `@case_insensitive` | `bit`           | Case-insensitivity flag passed to `trim_left`/`trim_right`. |

**Returns:** `nvarchar(max)`.

---

## Behavior

- Removes every leading and trailing character found in `@chars` from `@s`.
- Implemented as `m.trim_left(m.trim_right(@s, @chars, @case_insensitive), @chars, @case_insensitive)`:
  first trims trailing characters, then trims leading characters.
- `@case_insensitive` is forwarded unchanged to both `trim_right` and
  `trim_left`, so matching semantics are those of those functions.

---

## Convergence

Pure deterministic read. Safe to call any number of times.

---

## Errors

No explicit `throw`. Any errors from `trim_left` or `trim_right` propagate.

---

## Examples

```sql
select m.trim_both(N'xxabcxx', N'x', 0);            -- N'abc'
select m.trim_both(N'  hello  ', N' ', 0);          -- N'hello'
select m.trim_both(N'ABChelloABC', N'ABC', 1);      -- N'hello'
```

---

## Related

- [`trim_left`](trim_left.md) - trims leading characters
- [`trim_right`](trim_right.md) - trims trailing characters
- [`shift_right`](shift_right.md) - logical right shift for `bigint`
