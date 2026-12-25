# `sequence_summary`

Returns a compact summary row for a `SEQUENCE` object in the current database,
or an empty result set if the sequence does not exist.

`seq_summary` is an alias with identical behavior.

---

## Signature

```sql
create or alter function sequence_summary
(
    @name $(SchemaName).object_name
)
returns table
```

| Parameter | Type                        | Description                                            |
|-----------|-----------------------------|--------------------------------------------------------|
| `@name`   | `$(SchemaName).object_name` | Sequence: `Seq`, `Schema.Seq`, or `Db.Schema.Seq`.     |

Accepting the same name forms as the other sequence getters:

| Input                     | Resolves to                                    |
|---------------------------|------------------------------------------------|
| `'Sequence'`              | `dbo.Sequence` (or the caller's default schema) |
| `'Schema.Sequence'`       | `Schema.Sequence`                              |
| `'Db.Schema.Sequence'`    | `Db.Schema.Sequence`                           |
| `'[sales].[My.Sequence]'` | `sales.[My.Sequence]`                          |

**Returns:** one row per sequence (0 or 1 row).

| Column               | Type            | Description                                                              |
|----------------------|-----------------|--------------------------------------------------------------------------|
| `sequence_object_id` | `int`           | Object id of the sequence.                                               |
| `name`               | `sysname`       | Sequence name.                                                           |
| `type`               | `sysname`       | Sequence data type name, e.g. `bigint` or `decimal`.                     |
| `start`              | `decimal(38,0)` | Configured start/restart value.                                          |
| `increment`          | `decimal(38,0)` | Increment step.                                                          |
| `min`                | `decimal(38,0)` | Minimum value.                                                           |
| `max`                | `decimal(38,0)` | Maximum value.                                                           |
| `current`            | `decimal(38,0)` | Last value obligated by the sequence.                                    |
| `last_used`          | `decimal(38,0)` | Last used value tracked by SQL Server (`last_used_value`).               |
| `exhausted`          | `bit`           | `1` when the sequence has reached its bound, else `0`.                   |
| `options`            | `nvarchar(max)` | JSON-style text of sequence options. See "Behavior".                    |

All numeric sequence values are `decimal(38,0)`, which can represent the full
range of every SQL Server sequence data type.

---

## Behavior

- Built directly on `sequence_info`; each returned row maps to a
  `sequence_info` row.
- `options` is a JSON-style object with these keys:
  - `cache_size` — numeric cache size, or `null` when no explicit size is
    configured (for example, engine-default `CACHE`).
  - `cycling` — `true` when `is_cycling = 1`, else `false`.
  - `cached` — `true` when `is_cached = 1`, else `false`.
  - `ms_shipped` — `true` when `is_ms_shipped = 1`, else `false`.
  - `published` — `true` when `is_published = 1`, else `false`.
  - `schema_published` — `true` when `is_schema_published = 1`, else `false`.
- Returns `0` rows when the sequence is absent, the schema is absent, or the
  name is invalid.
- Current database only; temp tables and cross-database references are not
  supported.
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
select * from m.sequence_summary(N'sales.invoice_numbers');

select name, type, start, increment, current, exhausted
from m.seq_summary(N'dbo.order_numbers');
```

---

## Related

- [`sequence_info`](sequence_info.md) — detailed sequence metadata
- [`create_sequence`](create_sequence.md) — create or converge a sequence
- [`drop_sequence`](drop_sequence.md) — drop a sequence
- [`sequence_exists`](sequence_exists.md) — check whether a sequence exists
