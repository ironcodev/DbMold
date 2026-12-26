# General-Purpose API Reference

General-purpose helpers live under `src/helpers/`. They operate on their inputs (not on schema metadata) and can be used in scripts, procedures, functions, and views.

> Internal helpers (names starting with `_`) are not listed.

## String / text

| Name | Returns | Purpose |
|------|---------|---------|
| [`is_empty`](helpers/is_empty.md) | `bit` | Returns whether the value is null, empty, or whitespace. |
| [`is_null_or_empty`](helpers/is_null_or_empty.md) | `bit` | Returns whether the value is null or empty. |
| [`is_null_or_whitespace`](helpers/is_null_or_whitespace.md) | `bit` | Returns whether the value is null, empty, or whitespace. |
| [`is_whitespace`](helpers/is_whitespace.md) | `bit` | Returns whether the value contains only whitespace. |
| [`trim_whitespace`](helpers/trim_whitespace.md) | `nvarchar(max)` | Trims Unicode whitespace from both sides of a string. |
| [`trim_left`](helpers/trim_left.md) | `nvarchar(max)` | Trims characters from the left side of a string. |
| [`trim_right`](helpers/trim_right.md) | `nvarchar(max)` | Trims characters from the right side of a string. |
| [`trim_both`](helpers/trim_both.md) | `nvarchar(max)` | Trims characters from both sides of a string. |
| [`trim_invisible_characters`](helpers/trim_invisible_characters.md) | `nvarchar(max)` | Removes invisible/control characters from a string. |
| [`trim_trailing_zeros`](helpers/trim_trailing_zeros.md) | `nvarchar(max)` | Removes trailing zeros from a numeric string. |
| [`pad_left`](helpers/pad_left.md) | `nvarchar(max)` | Left-pads a string to a target length. |
| [`pad_right`](helpers/pad_right.md) | `nvarchar(max)` | Right-pads a string to a target length. |
| [`quote`](helpers/quote.md) | `nvarchar(max)` | Quotes/encloses a string when needed. |
| [`split_pair`](helpers/split_pair.md) | `nvarchar(max)` | Splits a value into a pair. |
| [`string_compare`](helpers/string_compare.md) | `smallint` | Compares two strings with configurable case sensitivity. |
| [`string_equals`](helpers/string_equals.md) | `bit` | Checks string equality with configurable case sensitivity. |
| [`str_compare`](helpers/str_compare.md) | (procedure) | Procedure variant for string comparison. |

#### String / text aliases
| Alias | Target |
|-------|--------|
| [`ltrim_whitespace`](helpers/trim_whitespace.md) | [`trim_whitespace`](helpers/trim_whitespace.md) |
| [`rtrim_whitespace`](helpers/trim_whitespace.md) | [`trim_whitespace`](helpers/trim_whitespace.md) |

## JSON

| Name | Returns | Purpose |
|------|---------|---------|
| [`is_json_array`](helpers/is_json_array.md) | `bit` | Returns whether the value is a JSON array. |
| [`json_array_equals`](helpers/json_array_equals.md) | `bit` | Compares two JSON arrays for equality. |
| [`json_object_equals`](helpers/json_object_equals.md) | `bit` | Compares two JSON objects for equality. |
| [`json_equals`](helpers/json_equals.md) | `bit` | Compares two JSON values for equality. |
| [`json_string`](helpers/json_string.md) | `nvarchar(max)` | Returns a JSON-escaped/stringified value. |

#### JSON aliases
| Alias | Target |
|-------|--------|
| [`json_string_legacy`](helpers/json_string.md) | [`json_string`](helpers/json_string.md) |

#### JSON accessors (`json_api`)
| Name | Returns | Purpose |
|------|---------|---------|
| `json_type_name` | `nvarchar(max)` | Returns the JSON value type name. |
| `json_bool` | `bit` | Reads a boolean value from JSON. |
| `json_byte` | `tinyint` | Reads a tinyint/byte value from JSON. |
| `json_int16` | `smallint` | Reads a smallint value from JSON. |
| `json_int32` | `int` | Reads an int value from JSON. |
| `json_int` | `int` | Reads an int value from JSON. |
| `json_int64` | `bigint` | Reads a bigint value from JSON. |
| `json_item` | `nvarchar(max)` | Reads a JSON item by path. |
| `json_float` | `float` | Reads a float value from JSON. |
| `json_exists` | `bit` | Checks whether a JSON path exists. |

## Numbers / comparison

| Name | Returns | Purpose |
|------|---------|---------|
| [`is_decimal`](helpers/is_decimal.md) | `bit` | Returns whether the value is a decimal number. |
| [`is_zero`](helpers/is_zero.md) | `bit` | Returns whether the numeric value is zero. |
| [`list_equals`](helpers/list_equals.md) | `bit` | Compares two delimited lists for equality. |

## Binary / encoding

| Name | Returns | Purpose |
|------|---------|---------|
| [`hex_to_varbinary`](helpers/hex_to_varbinary.md) | `varbinary(max)` | Converts a hex string to `varbinary`. |
| [`varbinary_to_hex`](helpers/varbinary_to_hex.md) | `nvarchar(max)` |  |

## Utility

| Name | Returns | Purpose |
|------|---------|---------|
| [`pagination_info`](helpers/pagination_info.md) | `table` | Returns pagination metadata (page count, row range) for paging inputs. |
| [`server_version`](helpers/server_version.md) | `nvarchar(max)` | Returns SQL Server version information. |
| [`is_sql_server`](helpers/is_sql_server.md) | `bit` | Returns whether the current server is SQL Server. |
| [`shift_left`](helpers/shift_left.md) | `bigint` | Bitwise left shift for integer values. |
| [`shift_right`](helpers/shift_right.md) | `bigint` | Bitwise right shift for integer values. |
| [`printl`](helpers/printl.md) | (procedure) | Prints a message (with line handling). |
