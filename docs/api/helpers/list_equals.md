# `list_equals`

Compares two delimited string lists using a requested separator and collation
and returns `1` if they contain the same multiset of items (same items, same
counts, order-independent), otherwise returns `0`.

The file defines two functions: the public `list_equals` function and the
private, transient helper `__list_collate_equals_cte` used at install time to
build the collation branches.

---

## Signature

### `list_equals`

```sql
create or alter function m.list_equals
(
    @List1      nvarchar(max),
    @List2      nvarchar(max),
    @separator  nvarchar(1),
    @trim       bit,
    @collation  sysname
)
returns bit
```

| Parameter    | Type            | Description                                              |
|--------------|-----------------|----------------------------------------------------------|
| `@List1`     | `nvarchar(max)` | First delimited list.                                    |
| `@List2`     | `nvarchar(max)` | Second delimited list.                                   |
| `@separator` | `nvarchar(1)`   | Single-character delimiter used to split both lists.     |
| `@trim`      | `bit`           | Non-zero trims whitespace from each item before compare. |
| `@collation` | `sysname`       | Collation to apply to item comparison.                   |

**Returns:** `bit` - `1` if the lists match, `0` if they differ, `null` when
`@collation` is invalid or `@separator` is `null` (see "Behavior").

### `__list_collate_equals_cte` (private helper)

```sql
create or alter function dbo.__list_collate_equals_cte
(
    @collation sysname
)
returns nvarchar(max)
```

| Parameter    | Type      | Description                                             |
|--------------|-----------|---------------------------------------------------------|
| `@collation` | `sysname` | Collation spec in `name:short_name` form (split on `:`).|

**Returns:** `nvarchar(max)` - a SQL fragment that splits both lists with
`string_split`, applies `_collator` using the short collation name, optionally
trims items when `@trim <> 0`, applies `COLLATE <name>`, and sets `@Result`
with a CTE-based multiset comparison. Returns `null` when the spec does not
contain both a collation name and its short name.

This helper is created and dropped within the source script; it does not remain
installed.

---

## Specification

- `@collation` supports the following spec values:

| Collation token | Meaning                              |
|-----------------|--------------------------------------|
| `cs-as`         | Case-sensitive, accent-sensitive.    |
| `ci-as`         | Case-insensitive, accent-sensitive.  |
| `cs-ai`         | Case-sensitive, accent-insensitive.  |
| `ci-ai`         | Case- and accent-insensitive.        |
| `bin`           | Ordinal, case-sensitive.             |
| `bin-ci`        | Ordinal, case-insensitive.           |

- Case-insensitive means ignore-case; case-sensitive means do not ignore-case.
- The source header notes a default of `Latin1_General_100_CI_AS_SC`, though no
  default is declared in the function signature; callers pass `@collation`.

---

## Behavior

- `null` or whitespace-only inputs are treated as empty lists.
- Both empty returns `1`; one empty returns `0`. These checks run before
  collation/separator validation, so two empty (or whitespace-only) inputs
  return `1` even when `@separator` is `null` or `@collation` is invalid.
- The collation is resolved with `_get_collation(@collation, null)`. If it is
  invalid (`@valid = 0`) or `@separator` is `null`, the function returns `null`.
- Duplicate items are counted, so `('a,a,b') <> ('a,b,b')`.
- Comparison is order-independent, so `('a,b') = ('b,a')`.
- When `@trim` is non-zero, each item is trimmed before comparison; otherwise
  items are compared as-is.
- The collation is applied explicitly to every comparison, `group by` and
  `union` so the database/column default cannot change the outcome.
- Uses `string_split` (requires SQL Server 2016+ / compatibility level 130+).
- The collation branches are generated at install time by
  `_build_collation_based_query` using this file's
  `__list_collate_equals_cte` helper fragment.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`; it returns `null` for an invalid collation
or a `null` separator.

---

## Examples

```sql
select m.list_equals(N'a,b', N'b,a', N',', 0, N'ci-as');
select m.list_equals(N'a, b', N'a,b', N',', 1, N'ci-as');
select m.list_equals(N'a,a,b', N'a,b,b', N',', 0, N'ci-as');
select m.list_equals(N'A', N'a', N',', 0, N'ci-as');
select m.list_equals(N'A', N'a', N',', 0, N'cs-as');
select m.list_equals(N'a', N'b', N',', 0, N'not-a-collation');
```

---

## Related

- [`json_equals`](json_equals.md) - compare two JSON documents with a collation
