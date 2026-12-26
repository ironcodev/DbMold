# `shift_left`

Shifts a 64-bit integer left by a given number of bit positions.

---

## Signature

```sql
create or alter function m.shift_left
(
    @a bigint,
    @n tinyint
)
returns bigint
```

| Parameter | Type      | Description                                          |
|-----------|-----------|------------------------------------------------------|
| `@a`      | `bigint`  | Value to shift.                                      |
| `@n`      | `tinyint` | Number of bit positions to shift left. A `null` value is treated as `0`. |

**Returns:** `bigint` - the shifted value.

---

## Behavior

- If `isnull(@n, 0) <= 0` (including `@n is null`), returns `@a`.
- If `isnull(@n, 0) = 63`, returns `-9223372036854775808` (the minimum `bigint`,
  i.e. bit 63 set).
- If `isnull(@n, 0) > 63`, returns `0`.
- Otherwise returns `@a * power(cast(2 as bigint), @n)`.
- Overflow from the multiplication is not handled explicitly by the function;
  SQL Server arithmetic overflow behavior applies.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None raised explicitly by the function. Arithmetic overflow on the
multiplication branch follows SQL Server's normal overflow error behavior.

---

## Examples

```sql
select m.shift_left(1, 3);      -- 8
select m.shift_left(5, null);   -- 5
select m.shift_left(1, 63);     -- -9223372036854775808
select m.shift_left(1, 64);     -- 0
```

---

## Related

- [`string_equals`](string_equals.md) - collation-aware string equality helper
