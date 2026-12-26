# `json_array_equals`

Compares two JSON arrays for equality, including item order, item count, and
JSON types. Nested arrays and objects are compared recursively by
`json_array_equals` and `json_object_equals`.

String items are compared case-insensitively by default. Pass a supported
collation selector through `@value_collation` for case-sensitive string
equality. Property-name equality in nested objects is controlled by
`@prop_collation`.

---

## Signature

### `json_array_equals`

```sql
create or alter function $(SchemaName).json_array_equals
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
| `@Json1`          | `nvarchar(max)` | First JSON array.                                                           |
| `@Json2`          | `nvarchar(max)` | Second JSON array.                                                          |
| `@prop_collation` | `sysname`       | Collation selector forwarded to nested object property comparisons.         |
| `@value_collation`| `sysname`       | Collation selector for string items; default is case-insensitive.           |

**Returns:** `bit` — `1` when the arrays are equal, `0` otherwise.

### `__json_array_equals_case`

Private helper function created during the script to generate the string
comparison predicate; it is dropped at the end of the script (`drop function if
exists`).

```sql
create or alter function $(SchemaName).__json_array_equals_case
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

| Function                    | Visibility | Returns            | Description                                                                 |
|-----------------------------|------------|--------------------|-----------------------------------------------------------------------------|
| `json_array_equals`         | public     | `bit`              | Compare two JSON arrays for equality.                                       |
| `__json_array_equals_case`  | private    | `nvarchar(max)`    | Build the collation-based string comparison predicate for string items.     |

---

## Specification

- Array equality is positional and type-aware:
  - item counts must match,
  - the count of items per `[type]` must match,
  - each pair at the same `[position]` must have the same `[type]` and equal
    values.
- `[10,20] <> [20,10]`.
- Type handling in the generated comparison:
  - types `0`, `2`, `3` (null, number, boolean per source comments) compare raw
    `[value]` with `!=`,
  - type `1` (string) uses the collation-based comparison controlled by
    `@value_collation`,
  - type `4` (array) recurses into `json_array_equals`,
  - type `5` (object) recurses into `json_object_equals`.
- Default string equality is case-insensitive:
  - `["a", "b"] == ["A", "b"]` by default,
  - `["a", "b"] <> ["A", "b"]` with `@value_collation` set to a supported
    case-sensitive selector such as `'cs'`, `'cs-ai'`, or `'cs-as'`.
- `@prop_collation` is forwarded to nested `json_object_equals` calls for
  property-name comparison; recursive calls forward `@prop_collation` and the
  resolved value collation `@cv`.

---

## Behavior

- The function body is generated dynamically by `_json_equals_init` and
  `exec`. Initialization is delegated to `_json_equals_init` with arguments
  `'[]'`, `'{}'`, and `'values'`.
- Both inputs are parsed through `openjson(@TrimmedJson1)` and
  `openjson(@TrimmedJson2)` into table variables containing `[position]`,
  `[type]`, and `[value]`.
- If item counts differ, the function returns `0` immediately.
- If per-type item counts differ, `@Result` becomes `0`.
- When counts match, rows are joined on `[position]`; any mismatch in type,
  scalar value, string collation comparison, nested array equality, or nested
  object equality sets `@Result` to `0`.
- Nested comparisons preserve `@prop_collation` and forward the resolved value
  collation `@cv`.
- The temporary helper `__json_array_equals_case` is dropped after
  `json_array_equals` has been created.

---

## Convergence

Pure read/comparison with no persistent state. Repeated calls with the same
inputs and collation selectors return the same result. String equality depends
on the database collation default or the supplied collation selector. The
helper is dropped by the same script that creates the function.

---

## Errors

- The function body contains no explicit `throw` or `raiserror`.
- JSON trimming and kind validation are delegated to `_json_equals_init`; the
  function parses the resulting trimmed inputs with `openjson`.
- `__json_array_equals_case` does not validate `@collation` beyond splitting it
  with `split_pair`; input without a usable left/right pair returns `null`.

---

## Examples

```sql
select m.json_array_equals(
    N'[{"a": 10, "b": true}]',
    N'[{"a": 10, "b": true}]',
    null,
    null
); -- 1

select m.json_array_equals(
    N'["a", "b"]',
    N'["A", "b"]',
    null,
    null
); -- 1 (default case-insensitive)

select m.json_array_equals(
    N'["a", "b"]',
    N'["A", "b"]',
    null,
    N'cs'
); -- 0 (case-sensitive value comparison)

select m.json_array_equals(
    N'[10, 20]',
    N'[20, 10]',
    null,
    null
); -- 0 (order matters)
```

---

## Related

- [`json_object_equals`](json_object_equals.md) - compare two JSON objects
- [`split_pair`](split_pair.md) - split helper used by the collation helper
- `_json_equals_init` - shared JSON comparison initialization
- `_build_collation_based_query` - generates the collation comparison predicate
