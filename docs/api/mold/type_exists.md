# `type_exists`

Returns whether a **user-defined type** matching the given name exists in the
current database. The function never raises.

A user-defined type is an alias type, a table type, or a CLR user type. System
types such as `int` do not satisfy the predicate.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter function type_exists
(
    @name object_name
)
returns bit
```

| Parameter | Type          | Description                                                |
|-----------|---------------|------------------------------------------------------------|
| `@name`   | `object_name` | Type: `Type`, `Schema.Type`, or `Db.Schema.Type`.          |

**Returns:** `bit` — `1` if the user-defined type exists, `0` otherwise.

---

## Input formats

| Input                       | Resolves to                    |
|-----------------------------|--------------------------------|
| `'Type'`                    | `dbo.Type` (or the caller's default schema) |
| `'Schema.Type'`             | `Schema.Type`                  |
| `'Db.Schema.Type'`          | `Db.Schema.Type`               |
| `'[sales].[My.Type]'`       | `sales.[My.Type]`              |

A three-part name is accepted, but only the current database can match. A name
that targets another database yields `0`.

---

## Result

| Situation                                            | Result |
|------------------------------------------------------|--------|
| A matching alias type exists                         | `1`    |
| A matching table type exists                         | `1`    |
| A matching CLR user type exists                      | `1`    |
| The type does not exist                              | `0`    |
| The schema does not exist                            | `0`    |
| `@name` is null, empty, or whitespace-only           | `0`    |
| The name is invalid                                  | `0`    |
| The name targets another database                    | `0`    |
| The name starts with `#` (temp type)                 | `0`    |
| The name is a system type such as `int`              | `0`    |
| A table, view, procedure, or other object with the same name exists | `0` |

The function resolves the name with `parse_table_name`, then looks for a row in
`sys.types` joined to `sys.schemas` where `is_user_defined = 1`. It reads the
current database only, so a table, view, or stored procedure with the same name
does not satisfy this predicate.

Types are schema-scoped objects and cannot be temporary, so a name starting
with `#` always yields `0`. An invalid or cross-database name also yields `0`
rather than an error.

---

## Examples

### By unqualified name

```sql
if m.type_exists(N'phone_number') = 1
    print 'Type exists.';
```

### By schema-qualified name

```sql
if m.type_exists(N'sales.money_amount') = 1
    print 'sales.money_amount exists.';
```

### Guard a drop call

```sql
if m.type_exists(N'sales.money_amount') = 1
    exec m.drop_type @spec = N'{ "name": "sales.money_amount" }';
```

### System types are not user-defined

```sql
select m.type_exists(N'int');
-- 0
```

---

## Idempotency

Pure read — safe to call any number of times.

---

## Related

- [`create_type`](create_type.md) — create or converge an alias or table type
- [`drop_type`](drop_type.md) — drop a user-defined type
- [`create_column`](create_column.md) — use a user-defined type in a table column
