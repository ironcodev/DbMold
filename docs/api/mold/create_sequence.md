# `create_sequence`

Creates or converges a `SEQUENCE` object from a JSON specification. Idempotent:
re-running the same `@spec` is safe.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure create_sequence
    @spec nvarchar(max)
```

| Parameter | Type            | Description                              |
|-----------|-----------------|------------------------------------------|
| `@spec`   | `nvarchar(max)` | JSON specification. See "Specification". |

**Returns:** one row — `status`, `detail`.

| Column   | Type            | Description                                     |
|----------|-----------------|-------------------------------------------------|
| `status` | `nvarchar(20)`  | `CREATED` · `ALTERED` · `NO CHANGE` · `DRY RUN` |
| `detail` | `nvarchar(max)` | Human summary, or the SQL for a dry run.        |

On error, no row is returned; the procedure `throw`s instead.

---

## Specification

```json
{
  "name":         "sales.invoice_numbers",
  "type":         "int",
  "start":        1,
  "increment":    1,
  "min":          1,
  "max":          999999,
  "cycle":        false,
  "cache":        true,
  "cache_size":   50,
  "rebuild":      false,
  "dryRun":       false,
  "timeout":      10000
}
```

| Property       | Type    | Required | Default | Description                                              |
|----------------|---------|----------|---------|----------------------------------------------------------|
| `name`         | string  | yes      | —       | Sequence: `Seq`, `Schema.Seq`, or `Db.Schema.Seq`. The schema must exist. |
| `type`         | string  | no       | `"bigint"` | Sequence data type. See "Supported types".             |
| `start`        | integer | no       | type-dependent | Start value. Defaults to the minimum value for an ascending sequence and to the maximum value for a descending one. |
| `increment`    | integer | no       | `1`     | Increment step. Cannot be `0`.                            |
| `min`          | integer | no       | type minimum | Minimum value.                                      |
| `max`          | integer | no       | type maximum | Maximum value.                                      |
| `cycle`        | boolean | no       | `false` | Restart at the opposite bound when the sequence is exhausted. |
| `cache`        | boolean | no       | `true`  | Enable or disable caching (`CACHE` / `NO CACHE`).          |
| `cache_size`   | integer | no       | `null` (engine default) | Explicit cache size. Requires `"cache": true`. |
| `rebuild`      | boolean | no       | `false` | Force the drop + create path even when the definition matches. |
| `dryRun`       | boolean | no       | `false` | Generate SQL without executing it.                        |
| `timeout`      | integer | no       | `10000` | App-lock timeout in milliseconds.                         |

Every numeric option must resolve to an integer value. Fractional values and
values outside the range of `type` are rejected. `start`, `increment`,
`min`, and `max` are validated against the range of `type`.

> The previous property names `start_with`, `increment_by`, `min_value`, and
> `max_value` are rejected with a rename hint. Use `start`, `increment`, `min`,
> and `max` instead.

### Supported types

`type` follows T-SQL declaration syntax and is parsed by `parse_type`. Only
integer types and scale-zero decimal types are supported:

| Type | Notes |
|------|-------|
| `tinyint` | Integer. |
| `smallint` | Integer. |
| `int` | Integer. |
| `bigint` | Integer; the default type. |
| `decimal(p,0)` | Scale-zero decimal. |
| `numeric(p,0)` | Scale-zero decimal. |

An empty `type`, a nullable type, a user-defined type, and any other system
type are rejected.

### Defaults

Omitted options are resolved to their defaults **before** convergence:

- `type` → `bigint`
- `min` → the minimum value of `type` (for example,
  `-9223372036854775808` for `bigint`)
- `max` → the maximum value of `type` (for example,
  `9223372036854775807` for `bigint`)
- `increment` → `1`
- `start` → `min` when `increment > 0`, otherwise `max`
- `cycle` → `false`
- `cache` → `true`; when `cache_size` is omitted, the engine-default cache
  size is used on create
- `rebuild` → `false`
- `dryRun` → `false`
- `timeout` → `10000`

> Because `type` defaults to `bigint`, a partial spec such as
> `{"name":"s","increment":2}` converges an existing `int` sequence to a
> `bigint` one (drop + create). Include `type` in every spec that should keep
> an existing non-`bigint` type.

`cache_size` is applied only when `cache` is `true`. On convergence, an omitted
`cache_size` preserves an existing explicit cache size; only the `CACHE` /
`NO CACHE` mode is converged.

---

## Behavior

- The current state is read from `m.sequence_info` under an exclusive
  application lock. The procedure owns a transaction, or a savepoint inside
  the caller's transaction.
- Absent sequence → it is created. The generated DDL is:

  ```sql
  create sequence [sales].[invoice_numbers]
      as int start with 1 increment by 1
      minvalue 1 maxvalue 999999 no cycle cache 50;
  ```

- `dryRun: true` returns the SQL instead of executing it.
- Present and identical → `NO CHANGE`.
- Present and different → `ALTERED`.
- A `start` change, or a current value outside the new `min` /
  `max` range, produces `alter sequence … restart with <start>`. This
  resets `current_value`.
- A `type` change or `rebuild: true` drops and recreates the sequence in the
  same transaction. This resets `current_value` and fails if the sequence has
  dependents, such as a default constraint using it.
- Only the current database is supported. Sequences are schema-scoped
  objects; temp sequences are not supported.
- If an object of another type already uses the resolved name, the create is
  refused with `50010`.

---

## Convergence

- Keyed by sequence **name** (the resolved `schema.name`).
- Compared attributes: type, `start`, `increment`, `min`,
  `max`, `cycle`, cache mode, and an explicit `cache_size` when one is
  supplied.
- Present and identical → `NO CHANGE`.
- Present and different → an `ALTER SEQUENCE` that preserves the current
  value where SQL Server allows it.
- A changed `start`, a changed type, or `rebuild: true` resets
  `current_value`.
- A failed recreate rolls back, restoring the original sequence.

---

## Errors

| Number  | Meaning                                                        |
|---------|----------------------------------------------------------------|
| `50000` | Invalid `@spec`: bad JSON, missing/empty/invalid `name`, cross-database name, target schema that does not exist, a legacy (`start_with`/`increment_by`/`min_value`/`max_value`) property, non-integer numeric option, `increment = 0`, `min > max`, an increment magnitude greater than `max - min`, `start` outside the bounds, value outside the type range, `cache_size` without `cache`, or empty/nullable type. |
| `50002` | Invalid or unsupported `type`, including a user-defined type or a non-zero scale. |
| `50003` | Could not acquire the app lock within `timeout`.               |
| `50010` | Another object already uses the resolved name; drop it manually first. |
| `50020` | The caller transaction is not committable.                     |

---

## Examples

### Create a sequence

```sql
exec m.create_sequence @spec = N'{
  "name": "order_numbers",
  "type": "bigint",
  "start": 1000,
  "increment": 1
}';
```

### Create a bounded, cycling sequence with no cache

```sql
exec m.create_sequence @spec = N'{
  "name": "sales.invoice_numbers",
  "type": "int",
  "min": 1,
  "max": 999999,
  "cycle": true,
  "cache": false
}';
```

### Set an explicit cache size

```sql
exec m.create_sequence @spec = N'{
  "name": "sales.invoice_numbers",
  "type": "int",
  "start": 1,
  "cache": true,
  "cache_size": 50
}';
```

### Preview without executing

```sql
exec m.create_sequence @spec = N'{
  "name": "sales.invoice_numbers",
  "type": "int",
  "start": 1,
  "dryRun": true
}';
```

### Force a rebuild

```sql
exec m.create_sequence @spec = N'{
  "name": "sales.invoice_numbers",
  "type": "int",
  "start": 1,
  "rebuild": true
}';
```

---

## Idempotency

Convergent. Re-running the same spec returns `NO CHANGE` and changes nothing.
A changed spec is applied atomically; a failed recreate restores the original
sequence. A plain alter preserves the current value where SQL Server allows,
but a `start` change, a `type` change, or `rebuild: true` resets
`current_value`.

---

## Related

- [`drop_sequence`](drop_sequence.md) — drop a sequence
- [`sequence_exists`](sequence_exists.md) — check whether a sequence exists
- [`sequence_info`](sequence_info.md) — read sequence metadata
