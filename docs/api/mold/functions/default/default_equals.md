# `default_equals`

Returns `1` when two default constraint definitions are equivalent after
normalization, otherwise returns `0`. Also available under the alias
`def_equals`.

---

## Signature

```sql
create or alter function default_equals
(
    @default_definition_a nvarchar(max),
    @default_definition_b nvarchar(max)
)
returns bit
```

| Parameter               | Type            | Description              |
|-------------------------|-----------------|--------------------------|
| `@default_definition_a` | `nvarchar(max)` | First default definition. |
| `@default_definition_b` | `nvarchar(max)` | Second default definition. |

**Returns:** `bit` — `1` when the definitions are equal, `0` otherwise.

Alias:

```sql
create or alter function def_equals
(
    @default_definition_a nvarchar(max),
    @default_definition_b nvarchar(max)
)
returns bit
```

`def_equals` delegates directly to `default_equals`.

---

## Specification

- Both inputs are default constraint definitions, such as
  `((0))`, `(getdate())`, or `N'abc'`.
- Each input is normalized via `_normalize_default_for_compare` before
  comparison.
- Normalized values are compared using the `Latin1_General_BIN2` collation.

---

## Behavior

- Null handling: if both inputs are null, returns `1`; if exactly one input is
  null, returns `0`.
- Non-null inputs are normalized and compared case-sensitively via
  `Latin1_General_BIN2`.
- Pure comparison; no database metadata is read.
- Never raises.

---

## Convergence

Pure read — safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m.default_equals(N'((0))', N'0');            -- 1
select m.default_equals(N'(getdate())', N'N''x'''); -- 0
select m.def_equals(null, null);                    -- 1
```

---

## Related

- [`default_exists`](default_exists.md) — check whether a default constraint exists
- [`create_default`](../../procedures/default/create_default.md) — create or converge a default constraint
- [`drop_default`](../../procedures/default/drop_default.md) — drop a default constraint
