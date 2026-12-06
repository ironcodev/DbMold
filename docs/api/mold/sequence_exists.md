# `sequence_exists`

Returns whether a **sequence** matching the given name exists in the current
database. The function never raises.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter function sequence_exists
(
    @name object_name
)
returns bit
```

| Parameter | Type          | Description                                                  |
|-----------|---------------|--------------------------------------------------------------|
| `@name`   | `object_name` | Sequence: `Seq`, `Schema.Seq`, or `Db.Schema.Seq`.           |

**Returns:** `bit` — `1` if the sequence exists, `0` otherwise.

---

## Input formats

| Input                       | Resolves to                    |
|-----------------------------|--------------------------------|
| `'Sequence'`                | `dbo.Sequence` (or the caller's default schema) |
| `'Schema.Sequence'`         | `Schema.Sequence`              |
| `'Db.Schema.Sequence'`      | `Db.Schema.Sequence`           |
| `'[sales].[My.Sequence]'`   | `sales.[My.Sequence]`          |

A three-part name is accepted, but only the current database can match. A name
that targets another database yields `0`.

---

## Result

| Situation                                            | Result |
|------------------------------------------------------|--------|
| The sequence exists                                  | `1`    |
| The sequence does not exist                          | `0`    |
| The schema does not exist                            | `0`    |
| `@name` is null, empty, or whitespace-only           | `0`    |
| The name is invalid                                  | `0`    |
| The name targets another database                    | `0`    |
| The name starts with `#` (temp sequence)             | `0`    |
| A table, view, procedure, or other object with the same name exists | `0` |

Only schema-scoped sequence objects are recognized. A table, view, or stored
procedure with the same name does not satisfy this predicate.

The function uses `m.sequence_info` as its source, so it reads the current
database only. Sequences cannot be temporary objects, so a temp name always
yields `0`. An invalid or cross-database name also yields `0` rather than an
error.

---

## Examples

### By unqualified name

```sql
if m.sequence_exists(N'order_numbers') = 1
    print 'Sequence exists.';
```

### By schema-qualified name

```sql
if m.sequence_exists(N'sales.invoice_numbers') = 1
    print 'sales.invoice_numbers exists.';
```

### Guard a create call

```sql
if m.sequence_exists(N'sales.invoice_numbers') = 0
    exec m.create_sequence @spec = N'{
      "name": "sales.invoice_numbers",
      "type": "int",
      "start_with": 1
    }';
```

---

## Idempotency

Pure read — safe to call any number of times.

---

## Related

- [`create_sequence`](create_sequence.md) — create or converge a sequence
- [`drop_sequence`](drop_sequence.md) — drop a sequence
- [`sequence_info`](sequence_info.md) — read sequence metadata
