# `base64_to_varbinary`

Scalar helper function that decodes a base64-encoded string into `varbinary(max)`.

---

## Signature

```sql
create or alter function [$(SchemaName)].[base64_to_varbinary]
(
    @s varchar(max)
)
returns varbinary(max)
```

| Parameter | Type          | Description                                  |
|-----------|---------------|----------------------------------------------|
| `@s`      | `varchar(max)`| Base64-encoded input string.                 |

**Returns:** `varbinary(max)` - the decoded binary value; `null` when `@s` is
`null`.

---

## Specification

Decoding is performed with SQL Server's XML/XQuery engine:

```sql
cast(N'' as xml).value('xs:base64Binary(sql:variable("@s"))', 'varbinary(max)')
```

- `@s = ''` returns an empty binary value (`0x`).
- `@s is null` returns `null` without invoking the XML conversion.
- Input is accepted as `varchar(max)`, so non-ASCII characters are subject to
  the database's default collation/code page conversion before decoding.

---

## Behavior

- Pure scalar computation; does not read or modify database objects.
- `@s` is decoded using the XQuery `xs:base64Binary` constructor, which accepts
  standard base64 text (whitespace is ignored by the XQuery decoder).
- Empty input produces an empty binary value, not `null`.

---

## Convergence

Pure read. Deterministic and safe to call any number of times.

---

## Errors

- `@s is null` returns `null` (no error).
- Malformed base64 input raises a runtime XQuery/XML conversion error from the
  `.value(...)` call (SQL Server reports it as an XML parsing/conversion error);
  the function does not catch it.

---

## Examples

```sql
select m.base64_to_varbinary(N'aGVsbG8=');  -- 0x68656C6C6F
select m.base64_to_varbinary(N'');          -- 0x
select m.base64_to_varbinary(null);         -- null
```

---

## Related

- [`varbinary_to_base64`](varbinary_to_base64.md) - encode `varbinary` to base64
