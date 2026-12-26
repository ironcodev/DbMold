# `varbinary_to_base64`

Scalar helper function that encodes a `varbinary(max)` value into a base64
string.

---

## Signature

```sql
create or alter function [$(SchemaName)].[varbinary_to_base64]
(
    @Value varbinary(max)
)
returns varchar(max)
```

| Parameter | Type            | Description                              |
|-----------|-----------------|------------------------------------------|
| `@Value`  | `varbinary(max)`| Binary input value to encode.            |

**Returns:** `varchar(max)` (per the declared return type) - the base64-encoded
string; `null` when `@Value` is `null`.

---

## Specification

Encoding is performed with SQL Server's XML/XQuery engine:

```sql
cast(N'' as xml).value('xs:base64Binary(sql:variable("@value"))', 'nvarchar(max)')
```

- `0x` (empty binary) returns `N''`.
- `@Value is null` returns `null` without invoking the XML conversion.
- The XQuery expression produces `nvarchar(max)`, which is implicitly converted
  to the declared `varchar(max)` return type on return.

---

## Behavior

- Pure scalar computation; does not read or modify database objects.
- Uses standard base64 alphabet with `=` padding.
- Empty binary input produces an empty string, not `null`.

---

## Convergence

Pure read. Deterministic and safe to call any number of times.

---

## Errors

- `@Value is null` returns `null` (no error).
- No validation errors; any `varbinary(max)` input can be encoded.

---

## Examples

```sql
select m.varbinary_to_base64(0x68656C6C6F);  -- N'aGVsbG8='
select m.varbinary_to_base64(0x);            -- N''
select m.varbinary_to_base64(null);          -- null
```

---

## Related

- [`base64_to_varbinary`](base64_to_varbinary.md) - decode base64 to `varbinary`
