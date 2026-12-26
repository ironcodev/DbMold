# `json_equals`

Compares two JSON documents for equality, using a requested collation to compare
property names and values. Returns `1` when the documents are equal, `0` when
they differ, and `null` when a collation cannot be resolved.

The file defines two functions: the public `json_equals` function and the
private, transient helper `__json_equals_scalar` used at install time to build
the collation branches.

---

## Signature

### `json_equals`

```sql
create or alter function m.json_equals
(
    @Json1           nvarchar(max),
    @Json2           nvarchar(max),
    @prop_collation  sysname,
    @value_collation sysname
)
returns bit
```

| Parameter         | Type            | Description                                   |
|-------------------|-----------------|-----------------------------------------------|
| `@Json1`          | `nvarchar(max)` | First JSON document.                          |
| `@Json2`          | `nvarchar(max)` | Second JSON document.                         |
| `@prop_collation` | `sysname`       | Collation for comparing object property names.|
| `@value_collation`| `sysname`       | Collation for comparing JSON values.          |

**Returns:** `bit` - `1` if equal, `0` if different, `null` when the value
collation is unknown (see "Behavior").

### `__json_equals_scalar` (private helper)

```sql
create or alter function m.__json_equals_scalar
(
    @collation sysname
)
returns nvarchar(max)
```

| Parameter    | Type      | Description                                             |
|--------------|-----------|---------------------------------------------------------|
| `@collation` | `sysname` | Collation spec in `name:short_name` form (split on `:`).|

**Returns:** `nvarchar(max)` - a SQL `case` fragment comparing `@TrimmedJson1`
and `@TrimmedJson2` with `COLLATE <name>`, or `null` when the spec does not
contain both a collation name and its short name.

This helper is created and dropped within the source script; it does not remain
installed.

---

## Specification

- `@prop_collation` and `@value_collation` use the collation spec understood by
  the collation helpers: a short token selecting case/accent sensitivity or
  binary behavior.

| Collation token | Meaning                              |
|-----------------|--------------------------------------|
| `cs-as`         | Case-sensitive, accent-sensitive.    |
| `ci-as`         | Case-insensitive, accent-sensitive.  |
| `cs-ai`         | Case-sensitive, accent-insensitive.  |
| `ci-ai`         | Case-insensitive, accent-insensitive.|
| `bin`           | Ordinal, case-sensitive.             |
| `bin-ci`        | Ordinal, case-insensitive.           |

---

## Behavior

- Validates both inputs with `ISJSON`:
  - If either input is not valid JSON, the two trimmed inputs are compared as
    strings using the `@value_collation` collation and the result is `1` or `0`.
    If the value collation is unknown, the function returns `null`.
- For valid JSON, compares the first character of the trimmed inputs. Different
  first characters mean different JSON types and return `0`.
- Arrays are delegated to `json_array_equals(@TrimmedJson1, @TrimmedJson2,
  @prop_collation, @cv)`.
- Objects are delegated to `json_object_equals(@TrimmedJson1, @TrimmedJson2,
  @prop_collation, @cv)`.
- Any other valid JSON (i.e. a scalar value that is neither an array nor an
  object) returns `0`.
- The collation branches are generated at install time by
  `_build_collation_based_query`, one branch per supported collation pair using
  this file's `__json_equals_scalar` helper fragment.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`; an unrecognized value collation yields
`null` for the non-JSON comparison path.

---

## Examples

```sql
select m.json_equals(N'{"a":1}', N'{"a":1}', N'ci-as', N'ci-as');
select m.json_equals(N'{"a":1}', N'{"a":2}', N'ci-as', N'ci-as');
select m.json_equals(N'[1,2]', N'[2,1]', N'ci-as', N'ci-as');
select m.json_equals(N'{"a":"x"}', N'{"a":"X"}', N'ci-as', N'ci-as');
select m.json_equals(N'{"a":"x"}', N'{"a":"X"}', N'ci-as', N'cs-as');
```

---

## Related

- [`list_equals`](list_equals.md) - compare delimited string lists with a collation
- [`json_array_equals`](json_array_equals.md) - JSON array comparison
- [`json_object_equals`](json_object_equals.md) - JSON object comparison
