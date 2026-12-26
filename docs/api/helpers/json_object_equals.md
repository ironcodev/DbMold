# `json_object_equals`

Compares two JSON objects for equality by property name, type, and value.
Property order is ignored because properties are ordered by key and aligned by
position before comparison. Nested arrays and objects are compared recursively
by `json_array_equals` and `json_object_equals`.

Property names are compared case-insensitively by default; pass a supported
collation selector through `@prop_collation` for case-sensitive property-name
comparison. String values are controlled by `@value_collation`.

---

## Signature

### `json_object_equals`

```sql
create or alter function $(SchemaName).json_object_equals
(
    @Json1 nvarchar(max),
    @Json2 nvarchar(max),
    @prop_collation sysname,
    @value_collation sysname
)
returns bit
```

| Parameter         | Type            | Description                                                                 |
|-------------------|-----------------|-----------------------------------------------------------------------------|
| `@Json1`          | `nvarchar(max)` | First JSON object.                                                          |
| `@Json2`          | `nvarchar(max)` | Second JSON object.                                                         |
| `@prop_collation` | `sysname`       | Collation selector for property names; default is case-insensitive.        |
| `@value_collation`| `sysname`       | Collation selector for string values; default is case-insensitive.          |

**Returns:** `bit` — `1` when the objects are equal, `0` otherwise.

### `__json_object_equals_prop`

Private helper function created during the script to generate the
property-name comparison predicate; it is dropped at the end of the script
(`drop function if exists`).

```sql
create or alter function $(SchemaName).__json_object_equals_prop
(
    @collation sysname
)
returns nvarchar(max)
```

| Parameter    | Type      | Description                                                        |
|--------------|-----------|--------------------------------------------------------------------|
| `@collation` | `sysname` | Collation specification split on `:` by `split_pair`.              |

**Returns:** `nvarchar(max)` — a SQL predicate fragment referencing `@cp`,
`s1.[name]`, and `s2.[name]`, using the left part of `@collation` as the
`COLLATE` name and the right part as the selector matched by `@cp`. Returns
`null` when no valid pair is found.

### `__json_object_equals_value`

Private helper function created during the script to generate the string-value
comparison predicate; it is dropped at the end of the script
(`drop function if exists`).

```sql
create or alter function $(SchemaName).__json_object_equals_value
(
    @collation sysname
)
returns nvarchar(max)
```

| Parameter    | Type      | Description                                                        |
|--------------|-----------|--------------------------------------------------------------------|
| `@collation` | `sysname` | Collation specification split on `:` by `split_pair`.              |

**Returns:** `nvarchar(max)` — a SQL predicate fragment referencing `@cv`,
`s1.[value]`, and `s2.[value]`, using the left part of `@collation` as the
`COLLATE` name and the right part as the selector matched by `@cv`. Returns
`null` when no valid pair is found.

### Functions

| Function                      | Visibility | Returns            | Description                                                                 |
|-------------------------------|------------|--------------------|-----------------------------------------------------------------------------|
| `json_object_equals`          | public     | `bit`              | Compare two JSON objects for equality.                                      |
| `__json_object_equals_prop`   | private    | `nvarchar(max)`    | Build the collation-based property-name comparison predicate.               |
| `__json_object_equals_value`  | private    | `nvarchar(max)`    | Build the collation-based string-value comparison predicate.                |

---

## Specification

- Object equality is property-count and property-pair aware:
  - property counts must match,
  - properties are ordered by `[key]` and assigned positions with
    `row_number() over (order by [key])`,
  - rows are joined by `[position]` and must have matching property names,
    types, and values.
- Property order in the JSON text does not affect the result.
- Type handling in the generated comparison:
  - property names use the collation-based comparison controlled by
    `@prop_collation`,
  - types `0`, `2`, `3` (null, number, boolean per source comments) compare raw
    `[value]` with `!=`,
  - type `1` (string) uses the collation-based comparison controlled by
    `@value_collation`,
  - type `4` (array) recurses into `json_array_equals`,
  - type `5` (object) recurses into `json_object_equals`.
- Default property-name and string-value equality is case-insensitive:
  - pass a supported case-sensitive selector such as `'cs'`, `'cs-ai'`, or
    `'cs-as'` to `@prop_collation` or `@value_collation` when needed.
- Recursive calls forward `@prop_collation` and `@value_collation` as the
  resolved `@cp` and `@cv` selectors.

---

## Behavior

- The function body is generated dynamically by `_json_equals_init` and
  `exec`. Initialization is delegated to `_json_equals_init` with arguments
  `'{}'`, `'[]'`, and `'both'`.
- Both inputs are parsed through `openjson(@TrimmedJson1)` and
  `openjson(@TrimmedJson2)` into table variables containing `[position]`,
  `[name]`, `[type]`, and `[value]`.
- If property counts differ, the function returns `0` immediately.
- When counts match, rows are joined on `[position]`; any mismatch in property
  name, type, scalar value, string collation comparison, nested array equality,
  or nested object equality sets `@Result` to `0`.
- `@prop_collation` applies to property names at the current object and is
  forwarded to nested comparisons; `@value_collation` applies to string values
  at the current object and is forwarded to nested comparisons.
- The temporary helpers `__json_object_equals_prop` and
  `__json_object_equals_value` are dropped after `json_object_equals` has been
  created.

---

## Convergence

Pure read/comparison with no persistent state. Repeated calls with the same
inputs and collation selectors return the same result. Equality of property
names and string values depends on the supplied selectors or the database
collation default. The helpers are dropped by the same script that creates the
function.

---

## Errors

- The function body contains no explicit `throw` or `raiserror`.
- JSON trimming and kind validation are delegated to `_json_equals_init`; the
  function parses the resulting trimmed inputs with `openjson`.
- `__json_object_equals_prop` and `__json_object_equals_value` do not validate
  `@collation` beyond splitting it with `split_pair`; input without a usable
  left/right pair returns `null`.

---

## Examples

```sql
select m.json_object_equals(
    N'{"a": 1, "b": "x"}',
    N'{"b": "X", "a": 1}',
    null,
    null
); -- 1 (property order ignored; default case-insensitive)

select m.json_object_equals(
    N'{"a": 1}',
    N'{"A": 1}',
    N'cs',
    null
); -- 0 (case-sensitive property names)

select m.json_object_equals(
    N'{"a": [1, 2]}',
    N'{"a": [1, 2]}',
    null,
    null
); -- 1 (nested array compared recursively)

select m.json_object_equals(
    N'{"a": "x"}',
    N'{"a": "X"}',
    null,
    N'cs'
); -- 0 (case-sensitive string value)
```

---

## Related

- [`json_array_equals`](json_array_equals.md) - compare two JSON arrays
- [`split_pair`](split_pair.md) - split helper used by the collation helpers
- `_json_equals_init` - shared JSON comparison initialization
- `_build_collation_based_query` - generates the collation comparison predicate
