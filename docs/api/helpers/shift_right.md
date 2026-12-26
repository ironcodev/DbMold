# `shift_right`

Logical right shift for a `bigint` by a `tinyint` bit count.

---

## Signature

```sql
create or alter function m.shift_right
(
    @a bigint,
    @n tinyint
)
returns bigint
```

| Parameter | Type     | Description                         |
|-----------|----------|-------------------------------------|
| `@a`      | `bigint` | Value to shift.                     |
| `@n`      | `tinyint`| Number of bits to shift right.      |

**Returns:** `bigint`.

---

## Specification

`shift_right(@a, @n)` returns:

- `@a` when `isnull(@n, 0) <= 0` (including `@n` = `0` or `@n` = `null`),
- `@a / power(2, @n)` otherwise.

---

## Behavior

- The implementation is arithmetic, not a bitwise operator: it divides `@a` by
  `power(2, @n)`.
- A `null` `@n` is treated like `0`, so the function returns `@a`.
- `@n` is declared `tinyint`; values greater than `0` shift by that many
  positions.
- `@a` = `null` yields `null`.
- The result is converted to the declared `bigint` return type.

---

## Convergence

Pure deterministic read. Safe to call any number of times.

---

## Errors

No explicit `throw`. Arithmetic/conversion errors from `power` or the final
conversion to `bigint` (for example overflow) are raised by SQL Server if they
occur.

---

## Examples

```sql
select m.shift_right(8, 1);      -- 4
select m.shift_right(8, 0);      -- 8
select m.shift_right(8, null);   -- 8
select m.shift_right(9, 1);      -- 4 (integer division)
```

---

## Related

- [`trim_both`](trim_both.md) - trims leading and trailing characters
- [`trim_left`](trim_left.md) - trims leading characters
- [`trim_right`](trim_right.md) - trims trailing characters
