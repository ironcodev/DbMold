# `drop_type`

Drops a user-defined **type** from a JSON specification. Idempotent: a missing
type or a non-existent target schema is a silent no-op.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure drop_type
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
  "name":    "dbo.phone_number",
  "dryRun":  false,
  "timeout": 10000
}
```

| Property     | Type    | Required | Default | Description                                  |
|--------------|---------|----------|---------|----------------------------------------------|
| `name`       | string  | yes      | —       | Type: `Type`, `Schema.Type`, or `Db.Schema.Type`. |
| `dryRun`     | boolean | no       | `false` | Generate SQL without executing it.           |
| `timeout`    | integer | no       | `10000` | Accepted for consistency; no app-lock is taken. |

`name` accepts the same forms as `type_exists`. Only the current database is
supported, and types cannot be temporary objects.

---

## Behavior

- A target schema that does not exist, or a type that does not exist, is a
  silent `NO CHANGE` — checked before the dry-run path.
- Otherwise the generated DDL is:

  ```sql
  drop type [dbo].[phone_number];
  ```

- `dryRun: true` returns that SQL instead of executing it and does not run the
  dependency gate.
- Before a real drop, a dependency gate refuses the operation with `50010` when
  any of these references the existing type:

  | Check | What it detects |
  |-------|-----------------|
  | `sys.columns` with the type's `user_type_id` | A table column uses the type. |
  | `sys.parameters` with the type's `user_type_id` | A procedure or function parameter uses the type. |
  | `m.type_dependencies(<quoted schema.type>)` | A module references the type. |

- The drop uses a transaction and no application lock (`DROP TYPE` takes a
  Sch-M lock).
- Native SQL Server errors are rethrown and a transaction the procedure started
  is rolled back.
- Only the current database is supported. Types are schema-scoped objects; temp
  types are not supported.

### No-op cases

| Situation | Result |
|-----------|--------|
| The type does not exist | `NO CHANGE`, `type does not exist`. |
| The target schema does not exist | `NO CHANGE`; the type cannot exist. |
| The type is already dropped and the spec is re-run | `NO CHANGE`. |
| The type is missing and `dryRun: true` | `NO CHANGE`; the existence check precedes the dry-run path. |

---

## Errors

| Error   | When                                                              |
|---------|-------------------------------------------------------------------|
| `50000` | Invalid `@spec`: bad JSON, missing/empty `name`, invalid `name`, a temp name, a four-part name, or a cross-database name. |
| `50010` | The type is referenced by a dependent object. The message is `type is referenced by dependent objects; drop them first.` |
| Native SQL Server error | A drop that passes the gate still fails; the error is rethrown and the transaction is rolled back. |

---

## Examples

### Drop an alias type

```sql
exec m.drop_type @spec = N'{
  "name": "dbo.phone_number"
}';
```

### Drop by unqualified name

```sql
exec m.drop_type @spec = N'{ "name": "phone_number" }';
```

### Preview without dropping

```sql
exec m.drop_type @spec = N'{
  "name": "sales.money_amount",
  "dryRun": true
}';
```

### Re-run after the type is gone

```sql
exec m.drop_type @spec = N'{ "name": "sales.money_amount" }';
-- status = N'NO CHANGE'
```

### A dependent table blocks the drop

```text
Msg 50010, Level 16, State 1
type is referenced by dependent objects; drop them first.
```

---

## Idempotency

Convergent. Dropping an already-missing type is a no-op, and re-running a
successful drop returns `NO CHANGE`; re-running is safe.

---

## Related

- [`create_type`](create_type.md) — create or converge an alias or table type
- [`type_exists`](type_exists.md) — check whether a user-defined type exists
- [`create_column`](create_column.md) — define a column that may depend on the type
