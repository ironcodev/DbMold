# `drop_sequence`

Drops a `SEQUENCE` object from a JSON specification. Idempotent: a missing
sequence or a non-existent target schema is a silent no-op.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure drop_sequence
    @spec nvarchar(max)
```

| Parameter | Type            | Description                              |
|-----------|-----------------|------------------------------------------|
| `@spec`   | `nvarchar(max)` | JSON specification. See "Specification". |

**Returns:** one row — `status`, `detail`.

| Column   | Type            | Description                              |
|----------|-----------------|------------------------------------------|
| `status` | `nvarchar(20)`  | `DROPPED` · `NO CHANGE` · `DRY RUN`      |
| `detail` | `nvarchar(max)` | Human summary, or the SQL for a dry run. |

On error, no row is returned; the procedure `throw`s instead.

---

## Specification

```json
{
  "name":    "sales.invoice_numbers",
  "dryRun":  false,
  "timeout": 10000
}
```

| Property     | Type    | Required | Default | Description                                  |
|--------------|---------|----------|---------|----------------------------------------------|
| `name`       | string  | yes      | —       | Sequence: `Seq`, `Schema.Seq`, or `Db.Schema.Seq`. |
| `dryRun`     | boolean | no       | `false` | Generate SQL without executing it.           |
| `timeout`    | integer | no       | `10000` | Accepted for consistency; no app-lock is taken. |

`name` accepts the same forms as `sequence_info` / `sequence_exists`. Only the
current database is supported, and sequences cannot be temporary objects.

---

## Behavior

- A target schema that does not exist, or a missing sequence, is a silent
  `NO CHANGE` — no DDL is generated or executed.
- Otherwise the generated DDL is:

  ```sql
  drop sequence if exists [sales].[invoice_numbers];
  ```

- `dryRun: true` returns that SQL instead of executing it.
- The drop uses a transaction and no application lock (`DROP SEQUENCE` takes a
  Sch-M lock).
- Dependencies — for example a default constraint that uses
  `NEXT VALUE FOR` the sequence — block the drop. The native SQL Server error
  is rethrown and the transaction is rolled back.
- Only the current database is supported. Sequences are schema-scoped
  objects; temp sequences are not supported.

### No-op cases

| Situation | Result |
|-----------|--------|
| The sequence does not exist | `NO CHANGE`, `sequence does not exist`. |
| The target schema does not exist | `NO CHANGE`; the sequence cannot exist. |
| The sequence is already dropped and the spec is re-run | `NO CHANGE`. |
| The sequence is missing and `dryRun: true` | `NO CHANGE`; the existence check precedes the dry-run path. |

---

## Errors

| Error   | When                                                              |
|---------|-------------------------------------------------------------------|
| `50000` | Invalid `@spec`: bad JSON, missing/empty `name`, invalid `name`, a temp name, or a cross-database name. |
| Native SQL Server error | A dependent object blocks the drop; the error is rethrown and the transaction is rolled back. |

---

## Examples

### Drop a sequence

```sql
exec m.drop_sequence @spec = N'{
  "name": "sales.invoice_numbers"
}';
```

### Drop by unqualified name

```sql
exec m.drop_sequence @spec = N'{ "name": "order_numbers" }';
```

### Preview without dropping

```sql
exec m.drop_sequence @spec = N'{
  "name": "sales.invoice_numbers",
  "dryRun": true
}';
```

### Re-run after the sequence is gone

```sql
exec m.drop_sequence @spec = N'{ "name": "sales.invoice_numbers" }';
-- status = N'NO CHANGE'
```

---

## Idempotency

Convergent. Dropping an already-missing sequence is a no-op, and re-running a
successful drop returns `NO CHANGE`; re-running is safe.

---

## Related

- [`create_sequence`](create_sequence.md) — create or converge a sequence
- [`sequence_exists`](sequence_exists.md) — check whether a sequence exists
- [`sequence_info`](sequence_info.md) — read sequence metadata
