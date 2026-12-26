# `json_api`

Scalar JSON accessor helpers for reading typed values and inspecting JSON
documents.

Each function is a thin wrapper over SQL Server's `json_value` / `openjson` /
`json_type_name` behavior. The conversion helpers return `null` when the path
is missing, the value is JSON `null`, or the value cannot be converted.

---

## Signature

The path-based functions share this shape (the return type varies per
function):

```sql
create or alter function <function_name>
(
    @json nvarchar(max),
    @path nvarchar(4000)
)
returns <type>
```

`json_type_name` takes a type code instead, and `json_item` takes an array
index:

```sql
create or alter function json_type_name
(
    @type tinyint
)
returns varchar(20)

create or alter function json_item
(
    @json  nvarchar(max),
    @index int
)
returns nvarchar(max)
```

| Parameter | Type            | Description                                             |
|-----------|-----------------|---------------------------------------------------------|
| `@json`   | `nvarchar(max)` | JSON document to read.                                  |
| `@path`   | `nvarchar(4000)`| JSON path passed to `json_value`, e.g. `'$.user.name'`. |
| `@type`   | `tinyint`       | `openjson` type code to name.                           |
| `@index`  | `int`           | Array position for `json_item`.                         |

**Returns:** a scalar value; the return type and missing-value result depend on
the function (see "Functions").

### Functions

| Function         | Parameters          | Returns          | Description                                                          | Null / missing result |
|------------------|---------------------|------------------|----------------------------------------------------------------------|-----------------------|
| `json_type_name` | `@type`             | `varchar(20)`    | Maps an `openjson` type code to its name.                            | `null`                |
| `json_bool`      | `@json`, `@path`    | `bit`            | Reads a JSON boolean (`'true'` or `'1'` gives `1`, other values `0`).| `null`                |
| `json_byte`      | `@json`, `@path`    | `tinyint`        | Reads a JSON number as `tinyint`.                                    | `null`                |
| `json_int16`     | `@json`, `@path`    | `smallint`       | Reads a JSON number as `smallint`.                                   | `null`                |
| `json_int32`     | `@json`, `@path`    | `int`            | Reads a JSON number as `int`.                                        | `null`                |
| `json_int`       | `@json`, `@path`    | `int`            | Alias behavior of `json_int32`; reads a JSON number as `int`.        | `null`                |
| `json_int64`     | `@json`, `@path`    | `bigint`         | Reads a JSON number as `bigint`.                                     | `null`                |
| `json_item`      | `@json`, `@index`   | `nvarchar(max)`  | Returns the element at position `@index` from a JSON array.          | `null`                |
| `json_float`     | `@json`, `@path`    | `float`          | Reads a JSON number as `float`.                                      | `null`                |
| `json_exists`    | `@json`, `@path`    | `bit`            | 1 when `json_value(@json, @path)` is not `null`, otherwise 0.        | `0`                   |

---

## Specification

### `json_type_name`

Maps the `tinyint` type code to its `openjson` type name:

| `@type` | Result   |
|---------|----------|
| `0`     | `null` (string) |
| `1`     | `string` |
| `2`     | `number` |
| `3`     | `bool`   |
| `4`     | `array`  |
| `5`     | `object` |

Any other value (including `null`) returns `null`.

### `json_bool`

- Calls `json_value(@json, @path)`.
- Returns `null` when the extracted value is `null` (missing path, JSON `null`,
  or non-scalar in lax mode).
- Returns `1` when the extracted value is `'true'` or `'1'`; otherwise `0`.

### `json_item`

- Returns `null` when `is_json_array(@json) = 0`.
- Otherwise looks up the `openjson` row whose key equals
  `cast(@index as nvarchar(20))` and returns its `value`.
- Out-of-range or negative indices produce no matching row and return `null`.
- The returned value preserves its JSON type (object, array, or scalar) as
  returned by `openjson`.

### Numeric helpers

`json_byte`, `json_int16`, `json_int32`, `json_int`, `json_int64`, and
`json_float` all return `try_cast(json_value(@json, @path) as <type>)`.
Values that are missing, JSON `null`, non-numeric, or outside the target type's
range return `null` instead of raising a conversion error.

---

## Behavior

- All path-based helpers use SQL Server `json_value` in its default (lax)
  mode, except `json_item`, which uses `is_json_array` and `openjson`.
- `json_exists` reports whether a scalar value can be extracted at `@path`: a
  JSON `null`, a missing path, or a path resolving to an object or array
  returns `0`.
- `json_bool` treats only `'true'` and `'1'` as true; any other non-null
  extracted value returns `0`.
- `json_int` and `json_int32` are separate functions with identical behavior
  and return type.
- All functions are pure reads and do not modify data.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

The functions do not `throw`. Invalid JSON passed to `json_value`, `openjson`,
or `is_json_array` raises the underlying SQL Server JSON parsing error.
Conversion overflow for the numeric helpers is suppressed by `try_cast` and
returns `null`.

---

## Examples

```sql
select m.json_type_name(1);                       -- 'string'
select m.json_bool(N'{"active":true}', '$.active'); -- 1
select m.json_byte(N'{"n":255}', '$.n');            -- 255
select m.json_int16(N'{"n":32000}', '$.n');         -- 32000
select m.json_int32(N'{"n":42}', '$.n');            -- 42
select m.json_int(N'{"n":42}', '$.n');              -- 42
select m.json_int64(N'{"n":9000000000}', '$.n');    -- 9000000000
select m.json_float(N'{"n":1.5}', '$.n');           -- 1.5
select m.json_item(N'[10,20,30]', 1);               -- '20'
select m.json_item(N'{"a":1}', 0);                  -- null
select m.json_exists(N'{"a":1}', '$.a');            -- 1
select m.json_exists(N'{"a":null}', '$.a');         -- 0
```

---

## Related

- [`json_string`](json_string.md) - extract a scalar JSON string as
  `nvarchar(max)`
- [`varbinary_to_hex`](varbinary_to_hex.md) - binary/hex helper
- [`hex_to_varbinary`](hex_to_varbinary.md) - binary/hex helper
