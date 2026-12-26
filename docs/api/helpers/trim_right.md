# `trim_right`

Removes every trailing character found in `@chars` from an `nvarchar(max)` string.
Portable replacement for the SQL Server 2022 `TRAILING` form of `trim`.

The schema prefix is shown as `m` in examples.

---

## Signature

```sql
create or alter function m.trim_right
(
    @s                nvarchar(max),
    @chars            nvarchar(100),
    @case_insensitive bit
)
returns nvarchar(max)
```

| Parameter         | Type            | Description                                                   |
|-------------------|-----------------|---------------------------------------------------------------|
| `@s`              | `nvarchar(max)` | Source string to trim.                                        |
| `@chars`          | `nvarchar(100)` | Set of characters to remove from the end of `@s`.             |
| `@case_insensitive` | `bit`         | `1` to match `@chars` case-insensitively; `0` or `null` for a binary (case-sensitive) match. |

**Returns:** `nvarchar(max)` — the remainder of `@s` after the trailing run of
characters in `@chars` is removed, or `@s` itself per the rules below.

---

## Specification

- Only the right edge is trimmed, one character at a time, while the current
  character exists in `@chars`.
- Comparison mode:
  - `@case_insensitive = 1`: `charindex(substring(@s, @i, 1), @chars)` uses the
    arguments' collation (no explicit collation).
  - `@case_insensitive = 0` or `null`: both sides are explicitly collated with
    `Latin1_General_100_BIN2` for a binary, case-sensitive match.
- When `@s` is `null`, `null` is returned.
- When `@chars` is `null` or an empty string (`datalength(@chars) = 0`), `@s` is
  returned unchanged.
- When every character of `@s` is in `@chars`, an empty string (`N''`) is
  returned.

---

## Behavior

- Scans the string from the right using 1-based character positions; the
  starting position is `datalength(@s) / 2` and it decrements while the current
  trailing character is found in `@chars`.
- Stops at the first trailing character not found in `@chars`.
- The scan is bounded by the string length, so an all-matching string yields
  `N''` (`left(@s, 0)`) rather than an error.
- `@s` is not modified in place; the function is side-effect free.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw` or `raiserror`.

---

## Examples

```sql
select m.trim_right(N'124.23000', N'0', 0);   -- N'124.23'
select m.trim_right(N'hello   ',  N' ', 0);   -- N'hello'
select m.trim_right(N'abcxx',     N'x', 1);   -- N'abc'
select m.trim_right(N'abcXX',     N'x', 0);   -- N'abcXX'
select m.trim_right(null,         N'0', 0);   -- null
```

---

## Related

- [`trim_left`](trim_left.md) - removes leading characters in `@chars`
- [`str_compare`](str_compare.md) - collation-aware string comparison helper
