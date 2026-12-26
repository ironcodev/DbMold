# `json_string`

Extracts a scalar string value from a JSON document at the given path,
returning `nvarchar(max)` so values exceeding 4000 characters are preserved.

The page also documents the internal path helpers `_json_normalize_path` and
`_json_split_path`, and the legacy walker `json_string_legacy`.

---

## Signature

```sql
create or alter function json_string_legacy
(
    @json nvarchar(max),
    @path nvarchar(4000)
)
returns nvarchar(max)

create or alter function json_string
(
    @json nvarchar(max),
    @path nvarchar(4000)
)
returns nvarchar(max)
```

| Parameter | Type             | Description                                      |
|-----------|------------------|--------------------------------------------------|
| `@json`   | `nvarchar(max)`  | JSON document to read.                           |
| `@path`   | `nvarchar(4000)` | Path to a scalar value; see "Specification".     |

**Returns:** the scalar value as `nvarchar(max)`, or `null` when the path does
not resolve to a scalar value.

### Internal helpers

| Function             | Parameters      | Returns                    | Description                                                     |
|----------------------|-----------------|----------------------------|-----------------------------------------------------------------|
| `_json_normalize_path` | `@path nvarchar(4000)` | `nvarchar(4000)` | Strips a leading `$.` and inserts `.` before `[` when missing.  |
| `_json_split_path`   | `@norm nvarchar(4000)` | table                      | Splits a normalized path into one segment row (segment, flags, rest). |

---

## Specification

### Supported path syntax

- Top-level property: `$.name`
- Nested object properties: `$.address.city.zip`
- Array indices: `$.items[0].name`, `$.matrix[1][2]`
- Leading `$.` is optional; `name` and `$.name` are equivalent.

### `_json_normalize_path`

- If `@path` starts with `$.`, strips those two characters.
- Scans for `[` and inserts a `.` before it when the preceding character is not
  `.`.
- Removes a leading `.` left when the original path started with `[`.
- Returns the normalized `nvarchar(4000)` path.

### `_json_split_path`

Given a normalized path, returns a single-row table with:

| Column           | Description                                                                 |
|------------------|-----------------------------------------------------------------------------|
| `segment`        | Text before the first `.`, or the whole path when no `.` remains.            |
| `is_array_index` | `1` when `segment` starts with `[`, otherwise `0`.                           |
| `array_index`    | `try_cast` of the bracketed text to `int`; `null` when not an array index or not numeric. |
| `rest`           | Text after the first `.`, or `null` when no `.` remains.                     |

Note: the source file defines `_json_split_path` twice; because both definitions
have the same name and parameter type, the second (simpler two-apply) definition
is the effective one after the script runs.

### `json_string`

The function body is generated dynamically at install time using
`_minimum_supported_server()`:

- **SQL Server 2025+:** returns `json_value(@json, @path returning nvarchar(max))`.
- **Older versions:** returns `json_string_legacy(@json, @path)`.

### `json_string_legacy`

Walks the JSON graph segment by segment:

1. Normalizes the path with `_json_normalize_path`.
2. Loops with `_json_split_path(@norm)`, reading `segment`, `is_array_index`,
   `array_index`, and `rest`.
3. At each step, uses `openjson(@current)` and matches the row key to either
   `cast(@array_index as nvarchar(20))` (array index) or `@segment` (property).
4. Stops when the path is exhausted and returns the scalar `value`; returns
   `null` for arrays, objects, JSON `null`, or missing matches.

---

## Behavior

- Only scalar values are returned. If the path resolves to an object or array,
  the function returns `null`.
- Returns `null` if the path does not exist, or if the path attempts to descend
  past a scalar value.
- Negative or non-numeric array indices are treated as no-match (`null`).
- Property names containing a literal `.` or `[` cannot be addressed, because
  the path is split on those characters.
- On SQL Server 2025+ `json_string` delegates to `json_value(... returning
  nvarchar(max))`; on older servers it delegates to `json_string_legacy`.
- `json_string_legacy` is a scalar UDF loop; the source notes it is not
  inlineable and performs a full `OPENJSON` scan of the current sub-document per
  path segment. Avoid it in high-frequency queries over large JSON documents.
- All functions are pure reads and do not modify data.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

The functions do not `throw`. Malformed JSON passed to `openjson` or
`json_value` raises the underlying SQL Server JSON parsing error.

---

## Examples

```sql
select m.json_string(N'{"name":"Ada"}', '$.name');              -- 'Ada'
select m.json_string(N'{"name":"Ada"}', 'name');                -- 'Ada'
select m.json_string(N'{"items":[{"name":"A"}]}', '$.items[0].name'); -- 'A'
select m.json_string(N'{"matrix":[[1,2],[3,4]]}', '$.matrix[1][1]');  -- '4'
select m.json_string(N'{"obj":{"a":1}}', '$.obj');              -- null
select m.json_string(N'{"a":1}', '$.missing');                  -- null
select m.json_string(N'{"name":"Ada"}', '$.name.first');        -- null
select m._json_normalize_path(N'$.matrix[1][2]');               -- N'matrix.[1].[2]'
select * from m._json_split_path(N'items[0].name');
```

---

## Related

- [`json_api`](json_api.md) - typed JSON accessors and JSON type helpers
- [`varbinary_to_hex`](varbinary_to_hex.md) - binary/hex helper
- [`hex_to_varbinary`](hex_to_varbinary.md) - binary/hex helper
