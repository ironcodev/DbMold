# `trim_left`

Removes every leading character found in `@chars` from an `nvarchar(max)` string.
Portable replacement for the SQL Server 2022 `LEADING` form of `trim`.

The schema prefix is shown as `m` in examples.

---

## Signature

```sql
create or alter function m.trim_left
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
| `@chars`          | `nvarchar(100)` | Set of characters to remove from the start of `@s`.           |
| `@case_insensitive` | `bit`         | `1` to match `@chars` case-insensitively; `0` or `null` for a binary (case-sensitive) match. |

**Returns:** `nvarchar(max)` — the remainder of `@s` after the leading run of
characters in `@chars` is removed, or `@s` itself per the rules below.

---

## Specification

- Only the left edge is trimmed, one character at a time, while the current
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

- Scans the string from the left using 1-based character positions; the length
  is computed as `datalength(@s) / 2`.
- Stops at the first leading character not found in `@chars`.
- The scan is bounded by the string length, so an all-matching string yields
  `N''` rather than an error.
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
select m.trim_left(N'000124',    N'0', 1);   -- N'124'
select m.trim_left(N'   hello',  N' ', 1);   -- N'hello'
select m.trim_left(N'xxabc',     N'x', 1);   -- N'abc'
select m.trim_left(N'XXabc',     N'x', 0);   -- N'XXabc'
select m.trim_left(null,         N'0', 1);   -- null
```

---

## Related

- [`trim_right`](trim_right.md) - removes trailing characters in `@chars`
- [`str_compare`](str_compare.md) - collation-aware string comparison helper
