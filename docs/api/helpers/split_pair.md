# `split_pair`

Inline table-valued helper that splits a value into two trimmed parts at the
first occurrence of a separator.

---

## Signature

```sql
create or alter function m.split_pair
(
    @value     nvarchar(4000),
    @separator nvarchar(1)
)
returns table
```

| Parameter  | Type            | Description                                      |
|------------|-----------------|--------------------------------------------------|
| `@value`     | `nvarchar(4000)` | Input string to split.                         |
| `@separator` | `nvarchar(1)`    | Single-character separator to search for.      |

**Returns:** a table with one row and two columns:

| Column  | Type            | Description                                                     |
|---------|-----------------|-----------------------------------------------------------------|
| `left`  | `nvarchar(max)` | Text before the first separator, trimmed; or `@value` unchanged if no separator is found. |
| `right` | `nvarchar(max)` | Text after the first separator, trimmed; or `null` if no separator is found. |

---

## Behavior

- Locates the first occurrence of `@separator` in `@value` using `charindex`.
- When the separator is found (index `> 0`):
  - `left` is the substring before the separator with leading and trailing
    whitespace removed (`rtrim(ltrim(...))`).
  - `right` is the substring after the separator with leading and trailing
    whitespace removed.
- When the separator is **not** found (including when `@separator` or `@value`
  is `null`):
  - `left` is `@value` unchanged (not trimmed; `null` if `@value` is `null`).
  - `right` is `null`.
- Always returns exactly one row, even when `@value` is `null`.
- Only the first separator is significant: any additional separators remain
  inside `right`.
- Splitting `N'a:'` yields `right = N''` (empty string), since the separator is
  present at the end.
- Splitting `N':b'` yields `left = N''` (empty string).

---

## Convergence

Pure read/write-free inline table-valued computation. Safe to call any number
of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select * from m.split_pair(N'key = value', N'=');   -- left: N'key', right: N'value'
select * from m.split_pair(N'  a : b : c ', N':');  -- left: N'a', right: N'b : c'
select * from m.split_pair(N'no-separator', N'=');  -- left: N'no-separator', right: null
select * from m.split_pair(null, N'=');             -- left: null, right: null
```

---

## Related

- [`quote`](quote.md) - wrap a value in single quotes
