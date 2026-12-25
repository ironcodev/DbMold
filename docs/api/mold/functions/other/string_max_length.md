# `string_max_length`

Resolves a type name to its base system type and returns a maximum length value
according to the type family. This file defines the public `string_max_length`
function and the helper `_string_max_length` that performs the classification.

---

## Signature

### `string_max_length`

```sql
create or alter function m.string_max_length
(
    @type   sysname,
    @length int
)
returns int
```

| Parameter | Type      | Description                                                                                       |
|-----------|-----------|---------------------------------------------------------------------------------------------------|
| `@type`   | `sysname` | Requested type name, resolved with `type_id(@type)`. A `null` or unknown type yields `null`.       |
| `@length` | `int`     | Length value passed through to `_string_max_length`.                                              |

**Returns:** `int` - the result of `_string_max_length(bt.system_type_id, @length)`,
or `null` when `@type` is `null` or does not resolve to a base system type.

### `_string_max_length`

```sql
create or alter function m._string_max_length
(
    @system_type_id int,
    @length         int
)
returns int
```

| Parameter         | Type  | Description                                                                                        |
|-------------------|-------|----------------------------------------------------------------------------------------------------|
| `@system_type_id` | `int` | System type id to classify against non-user-defined types in `sys.types`. `null` returns `null`.   |
| `@length`         | `int` | Input length; interpreted by the matching type family (see "Type families").                      |

**Returns:** `int` - the computed length, or `null` when `@system_type_id` is `null`.

---

## Specification

### Type families

`_string_max_length` classifies non-user-defined system types
(`is_user_defined = 0`) by `name`:

| Family      | System types                          | Result                                                                 |
|-------------|---------------------------------------|------------------------------------------------------------------------|
| `bytes`     | `varchar`, `char`, `varbinary`, `binary` | `@length` (returned unchanged, including `-1`)                       |
| `unicode`   | `nvarchar`, `nchar`                   | `-1` when `@length = -1`, otherwise `@length * 2`                      |
| `max`       | `text`, `ntext`, `xml`, `image`       | `-1` (regardless of `@length`)                                         |
| other       | any other system type (for example `int`) | `0`                                                               |

---

## Behavior

- `string_max_length` looks up `type_id(@type)` in `sys.types` (`rt`) and
  joins to the base system type row `bt` where
  `bt.user_type_id = rt.system_type_id` and `bt.user_type_id = bt.system_type_id`.
  This makes both system types and user-defined alias types resolve to their
  base system type.
- It then returns `_string_max_length(bt.system_type_id, @length)`.
- If `@type` is `null` or `type_id(@type)` finds no match, the scalar subquery
  returns no row and the function returns `null`.
- `_string_max_length` returns `null` immediately when `@system_type_id` is
  `null`.
- Otherwise `_string_max_length` starts from `0`, matches the type against
  `sys.types` rows with `user_type_id = system_type_id` and
  `is_user_defined = 0`, and computes the value for the matching family.
- An unmatched `@system_type_id`, or a system type outside the listed families,
  leaves the result at `0`.

---

## Convergence

Pure read of `sys.types`. Safe to call any number of times.

---

## Errors

None. The functions do not `throw`; unknown or `null` types yield `null` or `0`
as described above.

---

## Examples

```sql
select m.string_max_length(N'varchar', 50);
select m.string_max_length(N'nvarchar', 50);
select m.string_max_length(N'nvarchar', -1);
select m.string_max_length(N'text', 16);
select m.string_max_length(N'int', 4);
select m.string_max_length(N'unknown_type', 10);
select m._string_max_length(null, 10);
```

---

## Related

- [`column_info`](../column/column_info.md) - column metadata including type and length
- [`column_api`](../column/column_api.md) - `column_max_length` / `column_length` scalar helpers
- [`column_type_info`](../column/column_type_info.md) - type detail helper
