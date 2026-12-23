# `sequence_info`

Returns information about a `SEQUENCE` object in the current database, as
catalog metadata. A name resolves to at most one sequence, so the result holds
0 or 1 row. Read-only: it never changes the schema.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter function sequence_info
(
    @name object_name
)
returns table
```

| Parameter | Type          | Description                                                  |
|-----------|---------------|--------------------------------------------------------------|
| `@name`   | `object_name` | Sequence: `Seq`, `Schema.Seq`, or `Db.Schema.Seq`.           |

Accepts the same name forms as the other sequence getters:

| Input                       | Resolves to                    |
|-----------------------------|--------------------------------|
| `'Sequence'`                | `dbo.Sequence` (or the caller's default schema) |
| `'Schema.Sequence'`         | `Schema.Sequence`              |
| `'Db.Schema.Sequence'`      | `Db.Schema.Sequence`           |
| `'[sales].[My.Sequence]'`   | `sales.[My.Sequence]`          |

**Returns:** one row per sequence (0 or 1 row).

| Column             | Type            | Description                                                              |
|--------------------|-----------------|--------------------------------------------------------------------------|
| `object_id`        | `int`           | Object id of the sequence.                                               |
| `db`               | `sysname`       | Database name (always the current database).                             |
| `schema_name`      | `sysname`       | Sequence schema name.                                                    |
| `sequence_name`    | `sysname`       | Sequence name.                                                           |
| `type_name`        | `sysname`       | Sequence data type name, e.g. `bigint` or `decimal`.                     |
| `type_schema_name` | `sysname`       | Schema of the sequence data type.                                        |
| `system_type_id`   | `int`           | System type id of the data type.                                         |
| `user_type_id`     | `int`           | User type id of the data type.                                           |
| `precision`        | `tinyint`       | Declared precision of the data type.                                     |
| `scale`            | `tinyint`       | Declared scale of the data type (always `0` for supported sequences).    |
| `start_value`      | `decimal(38,0)` | Configured start/restart value.                                          |
| `increment`        | `decimal(38,0)` | Increment step.                                                          |
| `minimum_value`    | `decimal(38,0)` | Minimum value.                                                           |
| `maximum_value`    | `decimal(38,0)` | Maximum value.                                                           |
| `current_value`    | `decimal(38,0)` | Last value obligated by the sequence (the most recent `NEXT VALUE FOR` result, or the start value if unused). |
| `is_cycling`       | `bit`           | `1` when the sequence cycles at its bounds, else `0`.                    |
| `is_cached`        | `bit`           | `1` when caching is enabled, else `0`.                                   |
| `cache_size`       | `int`           | Explicit cache size; `null` when no explicit size is configured (for example, engine-default `CACHE`). |
| `is_exhausted`     | `bit`           | `1` when the sequence has reached its bound, else `0`.                   |
| `create_date`      | `datetime`      | Sequence creation date.                                                  |
| `modify_date`      | `datetime`      | Date of the last sequence modification.                                  |

All five sequence value columns — `start_value`, `increment`, `minimum_value`,
`maximum_value`, and `current_value` — are `decimal(38,0)`, which can represent
the full range of every SQL Server sequence data type.

`current_value` is the **last value obligated** by the sequence: the value
returned by the most recent `NEXT VALUE FOR` call, or the start value when the
sequence has never been used. It is not necessarily the value the next
`NEXT VALUE FOR` call will return, and for a cached sequence it can move in
cache-sized steps. `start_value` is the value the sequence is configured to
start or restart with.

---

## Behavior

- Only `sys.sequences` rows participate. A table, view, procedure, or other
  object with the same name never satisfies the lookup.
- Returns `0` rows when the sequence is absent, the schema is absent, the name
  is invalid, or the specification targets another database.
- Metadata is read from the **current database** only. Sequences are
  schema-scoped objects; temp sequences are not supported.
- `cache_size` is `null` when no explicit cache size is configured, for
  example when the sequence was created or altered with `CACHE` and no size.
- The function never raises.

---

## Examples

### Read a sequence's metadata

```sql
select sequence_name,
       type_name,
       start_value,
       increment,
       current_value
from m.sequence_info(N'sales.invoice_numbers');
```

### Inspect the cache configuration

```sql
select is_cached,
       cache_size
from m.sequence_info(N'sales.invoice_numbers');
```

### Check for the presence of a sequence

```sql
if exists (select 1 from m.sequence_info(N'dbo.order_numbers'))
    print 'order_numbers exists';
```

---

## Idempotency

Pure read — safe to call any number of times.

---

## Related

- [`create_sequence`](create_sequence.md) — create or converge a sequence
- [`drop_sequence`](drop_sequence.md) — drop a sequence
- [`sequence_exists`](sequence_exists.md) — check whether a sequence exists
- [`primary_key_info`](primary_key_info.md) — read primary-key metadata
