# `varbinary_to_hex`

Encodes `varbinary` to an uppercase hexadecimal string. The output is the hex
digits without the `0x` prefix (the format accepted by `hex_to_varbinary`).

---

## Signature

```sql
create or alter function m.varbinary_to_hex
(
    @v varbinary(max)
)
returns nvarchar(max)
```

| Parameter | Type            | Description                        |
|-----------|-----------------|------------------------------------|
| `@v`      | `varbinary(max)`| Binary value to encode.            |

**Returns:** `nvarchar(max)` containing uppercase hex digits without the `0x`
prefix; `null` when `@v` is `null`.

---

## Specification

| Input            | Result      |
|------------------|-------------|
| `0xAB`           | `N'AB'`     |
| `0xABCD`         | `N'ABCD'`   |
| `0x`             | `N''`       |
| `null`           | `null`      |

---

## Behavior

- Encoding is performed with XML `xs:hexBinary` via
  `cast(N'' as xml).value('xs:hexBinary(sql:variable("@v"))', 'nvarchar(max)')`.
- `xs:hexBinary` emits uppercase hex digits. Wrap with
  `lower(m.varbinary_to_hex(@v))` if you need lowercase.
- An empty `varbinary` (`0x`) encodes to an empty string (`N''`).

---

## Convergence

Pure function. Safe to call any number of times.

---

## Errors

- `@v` is `null`: returns `null` (no error).
- No other error states are defined.

---

## Examples

```sql
select m.varbinary_to_hex(0xAB);            -- N'AB'
select m.varbinary_to_hex(0xABCD);          -- N'ABCD'
select m.varbinary_to_hex(0x);              -- N''
select m.varbinary_to_hex(null);            -- null
select lower(m.varbinary_to_hex(0xABCD));   -- N'abcd'
```

---

## Related

- [`hex_to_varbinary`](hex_to_varbinary.md) - decode a hex string to varbinary
