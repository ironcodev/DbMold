# `_column_type_change`

Internal inline table-valued function that classifies a proposed column type
change and reports what, if anything, must be verified before `alter column`
can run.

Underscore-prefixed and internal. The function only classifies; it does not query
data. The caller performs the data and collation checks named by the returned
flags.

---

## Signature

```sql
create or alter function m._column_type_change
(
    @from_type      sysname,
    @from_length    int,
    @from_precision int,
    @from_scale     int,
    @to_type        sysname,
    @to_length      int,
    @to_precision   int,
    @to_scale       int
)
returns table
```

Both source and target are described by:

| Parameter | Type | Description |
|-----------|------|-------------|
| `@from_type` | `sysname` | Source canonical type name from `sys.types` (e.g. `'int'`, `'varchar'`). |
| `@from_length` | `int` | Source `sys.columns.max_length` semantics (`-1` for max; `nchar`/`nvarchar` in bytes). |
| `@from_precision` | `int` | Source `sys.columns.precision` (`null` for non-numeric). |
| `@from_scale` | `int` | Source `sys.columns.scale` (`null` for non-numeric/non-temporal). |
| `@to_type` | `sysname` | Target canonical type name. |
| `@to_length` | `int` | Target `sys.columns.max_length` semantics. |
| `@to_precision` | `int` | Target `sys.columns.precision`. |
| `@to_scale` | `int` | Target `sys.columns.scale`. |

**Returns:** a single row with:

| Column | Type / Values | Description |
|--------|---------------|-------------|
| `class` | `'widening'`, `'narrowing'`, `'lateral'`, `'forbidden'` | Classification of the change. |
| `requires_data_check` | `bit` | 1 when existing rows must be verified to fit the target. |
| `requires_collation_check` | `bit` | 1 when the code page / collation changes. |
| `reason` | `nvarchar` | Human-readable summary; `null` for `widening`. |

---

## Specification

`@length` follows `sys.columns.max_length`: `-1` means max, and `nchar`/`nvarchar`
lengths are in bytes (2 per character). The comparison logic divides by two
where the domain is defined in characters.

Classification:

- `widening` — target domain is a superset of source; no data check needed.
- `narrowing` — target domain is a subset; rows must be verified to fit.
- `lateral` — same family but encoding or collation changes (`n` ↔ `varchar`);
  always requires a data check, and a collation check when the target is the
  non-Unicode side.
- `forbidden` — different type family, or a change SQL Server will not accept.

---

## Behavior

The function normalizes character lengths (`nchar`/`nvarchar` divided by 2, max
kept as `-1`) and decimal integer digits (`precision - scale`) before
classifying:

- **Identity**: same type in the supported list, same character length, same
  integer digits, and same scale → `widening`.
- **Integer family** (`tinyint` < `smallint` < `int` < `bigint`): higher or equal
  rank → `widening`, else `narrowing`.
- **Character family** (`char`, `varchar`, `nchar`, `nvarchar`):
  - same type: length comparisons with `max` handling → `widening` / `narrowing`;
  - fixed to var (`char`→`varchar`, `nchar`→`nvarchar`): target `max` or target
    length ≥ source → `widening`, else `narrowing`;
  - var to fixed (`varchar`→`char`, `nvarchar`→`nchar`): `narrowing`;
  - same char family: non-Unicode to Unicode with target `max` or sufficient
    length → `widening`; Unicode to non-Unicode → `lateral`; else `narrowing`;
  - `char` to `nvarchar`: target `max` or length ≥ source → `widening`, else
    `narrowing`;
  - otherwise `forbidden`.
- **Binary family** (`binary`, `varbinary`): `binary`→`varbinary` with target
  `max` or length ≥ source → `widening`; `varbinary`→`binary` → `narrowing`;
  same type with length comparison; else `forbidden`.
- **Decimal family** (`decimal`, `numeric`): target integer digits ≥ source and
  target scale ≥ source → `widening`, else `narrowing`.
- **Temporal precision family** (`datetime2`, `datetimeoffset`, `time`, same
  type only): target scale ≥ source → `widening`, else `narrowing`.
- **Temporal family** (`smalldatetime` < `datetime` < `datetime2`): higher or
  equal rank → `widening`, else `narrowing`.
- **Float family** (`real`, `float`): `real`→`float` and same type → `widening`,
  else `narrowing`.
- **Money family** (`smallmoney` < `money`, same type only): higher or equal
  rank → `widening`, else `narrowing`.
- **Money to decimal/numeric** (`money` → `decimal`/`numeric`): target integer
  digits ≥ 15 and target scale ≥ 4 → `widening`, else `narrowing`.
- Everything else is `forbidden`.

Flags and reason:

- `requires_data_check = 1` when `class` is `narrowing` or `lateral`; otherwise
  `0`.
- `requires_collation_check = 1` when crossing between `nchar`/`nvarchar` and
  `char`/`varchar` in either direction; otherwise `0`.
- `reason` is populated for `forbidden` (`type change from <from> to <to> is not
  supported; use a manual migration.`), `narrowing` (warns existing values must
  fit), and `lateral` (warns Unicode to non-Unicode conversion may lose
  characters); it is `null` for `widening`.

---

## Convergence

Pure read-only classification. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select class, requires_data_check, requires_collation_check, reason
from m._column_type_change(N'int', 4, 10, 0, N'bigint', 8, 19, 0);
-- widening, 0, 0, null

select class, requires_data_check, requires_collation_check
from m._column_type_change(N'varchar', 100, 0, 0, N'varchar', 50, 0, 0);
-- narrowing, 1, 0

select class, requires_data_check, requires_collation_check
from m._column_type_change(N'nvarchar', 100, 0, 0, N'varchar', 100, 0, 0);
-- lateral, 1, 1

select class, reason
from m._column_type_change(N'int', 4, 10, 0, N'date', 3, null, null);
-- forbidden, 'type change from int to date is not supported; use a manual migration.'
```

---

## Related

- [`_column_type`](_column_type.md) - format a column type declaration
- [`column_type`](../column/column_api.md) - formatted type of an existing column
- [`column_info`](../column/column_info.md) - detailed column metadata
