# `hex_to_varbinary`

Decodes a hexadecimal string to `varbinary`. The input is the hex digits without
the `0x` prefix (the format produced by `varbinary_to_hex`).

---

## Signature

```sql
create or alter function m.hex_to_varbinary
(
    @s nvarchar(max)
)
returns varbinary(max)
```

| Parameter | Type            | Description                                  |
|-----------|-----------------|----------------------------------------------|
| `@s`      | `nvarchar(max)` | Hexadecimal string without the `0x` prefix.  |

**Returns:** `varbinary(max)`; `null` when `@s` is `null`.

---

## Specification

| Input            | Result                |
|------------------|-----------------------|
| `N'AB'`          | `0xAB`                |
| `N'ABCD'`        | `0xABCD`              |
| `N'abcd'`        | `0xABCD`              |
| `N''`            | `0x`                  |
| `null`           | `null`                |
| `N'ABC'`         | error (odd digit count) |

---

## Behavior

- Decoding is case-insensitive: `'AB'` and `'ab'` decode to the same byte.
- The input must not include a `0x` prefix; it is pure hex digits.
- Decoding is performed with XML `xs:hexBinary` via
  `cast(N'' as xml).value('xs:hexBinary(sql:variable("@s"))', 'varbinary(max)')`.
- An empty string decodes to the empty `varbinary` (`0x`).

---

## Convergence

Pure function. Safe to call any number of times.

---

## Errors

- `@s` is `null`: returns `null` (no error).
- An odd number of hex digits is rejected by `xs:hexBinary`; the call raises an
  error stating that `xs:hexBinary` requires an even number of digits.
- Non-hex characters are rejected by `xs:hexBinary`.

---

## Examples

```sql
select m.hex_to_varbinary(N'AB');     -- 0xAB
select m.hex_to_varbinary(N'ABCD');   -- 0xABCD
select m.hex_to_varbinary(N'abcd');   -- 0xABCD
select m.hex_to_varbinary(N'');       -- 0x
select m.hex_to_varbinary(null);      -- null
```

---

## Related

- [`varbinary_to_hex`](varbinary_to_hex.md) - encode varbinary to an uppercase hex string
