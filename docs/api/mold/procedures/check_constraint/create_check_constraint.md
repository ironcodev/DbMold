# `create_check_constraint`

Creates/converges a `CHECK constraint` on a given table based on a JSON
specification in an idempotent manner (re-running the same `@spec` is safe).


## Signature

```sql
create or alter procedure create_check_constraint
    @spec nvarchar(max)
```

| Parameter | Type             | Description                              |
|-----------|------------------|------------------------------------------|
| `@spec`   | `nvarchar(max)`  | JSON specification. See "Specification". |

**Returns:** one row — `status`, `detail`.

| Column   | Type            | Description                                       |
|----------|-----------------|---------------------------------------------------|
| `status` | `nvarchar(20)`  | `CREATED` · `ALTERED` · `NO CHANGE` · `DRY RUN`   |
| `detail` | `nvarchar(max)` | Human summary, or the SQL for a dry run.          |

On error, no row is returned; the procedure `throw`s instead.

---

## Specification

```json
{
  "name":                "CK_products_price",
  "table":               "products",
  "definition":          "[price] > 0",
  "disabled":            false,
  "not_for_replication": false,
  "rebuild":             false,
  "dryRun":              false,
  "timeout":             10000
}
```

| Property               | Type    | Required | Default | Description                                  |
|------------------------|---------|----------|---------|----------------------------------------------|
| `name`                 | string  | no       | `CK_<table>_<hash>` | Constraint name. |
| `table`                | string  | yes      | —       | Table: `Tbl`, `Schema.Tbl`, or `Db.Schema.Tbl`. |
| `definition`           | string  | yes      | —       | Non-empty raw `CHECK` expression, e.g. `"[price] > 0"`. |
| `disabled`             | boolean | no       | `false` | Create (or converge to) a disabled constraint. |
| `not_for_replication`  | boolean | no       | `false` | Emit `CHECK NOT FOR REPLICATION`.             |
| `rebuild`              | boolean | no       | `false` | Force the drop + re-add even when unchanged.  |
| `dryRun`               | boolean | no       | `false` | Generate SQL without executing it.            |
| `timeout`              | integer | no       | `10000` | App-lock timeout in milliseconds.             |

`definition` must be a string: a JSON array or object is rejected.

**Default name:** `CK_<table>_<8 hex chars of SHA2_256(_normalize_check_constraint(definition))>`.
When that base is longer than 128 characters it becomes
`left(base, 119) + '_' + <the 8 hex chars>`.

---

## Behavior

- The current state is read in one catalog query (`sys.check_constraints`) by
  `parent_object_id` and name.
- Absent constraint → it is created. The generated DDL is:

  ```sql
  alter table [dbo].[products] with check add constraint [CK_products_price]
      check ([price] > 0);
  ```

  With `"not_for_replication": true` the expression is prefixed with
  `check not for replication`. With `"disabled": true` a second statement
  follows on the next line:

  ```sql
  alter table [dbo].[products] nocheck constraint [CK_products_price];
  ```
- `dryRun: true` returns the SQL instead of executing it: the create SQL when
  the constraint is absent, or the drop + create SQL when converging.
- Takes an exclusive application lock on the table and owns a transaction (or a
  savepoint inside the caller's transaction).
- Temp tables (`"table": "#t"`) are supported: the catalogs are read from
  `tempdb` and the DDL targets `tempdb.<schema>.<table>`.
- If an object on the table already uses the requested name, the create is
  refused with `50010`.
- A `create_cc` alias procedure is provided that simply forwards to
  `create_check_constraint`.
- Dependencies:
  - `_validate_json_spec`
  - `is_empty`
  - `parse_table_name`
  - `_normalize_check_constraint`
  - `check_constraint_equals`

---

## Convergence

- Keyed by constraint **name** (explicit or derived). A differently named
  check constraint on the same expression is not matched.
- Compared attributes: `definition` (after `_normalize_check_constraint`),
  `disabled` (`is_disabled`) and `not_for_replication`
  (`is_not_for_replication`). An enabled constraint must also be trusted
  (`is_not_trusted = 0`).
- Present and identical → `NO CHANGE` (unless `"rebuild": true`, or
  `dryRun: true`, in which case `DRY RUN` with the converge SQL is returned).
- Present and different, `rebuild: true`, or an enabled but untrusted
  constraint → `alter table … drop constraint <name>;` followed by the add
  statement, in the same transaction → `ALTERED`.
- A disabled constraint is untrusted by definition, so `is_not_trusted` is not
  compared when `"disabled": true`.
- `"rebuild": true` forces the drop + re-add even when unchanged.

---

## Errors

| Number  | Meaning                                                        |
|---------|----------------------------------------------------------------|
| `50000` | Invalid `@spec`: bad JSON, missing/empty `table`, supplied but empty `name`, missing/non-string/empty `definition`. |
| `50001` | Target table does not exist.                                   |
| `50003` | Could not acquire the app lock within `timeout`.               |
| `50010` | An object on the table already uses the name; drop it manually first. |
| `50020` | The caller transaction is not committable.                     |

---

## Examples

### Create a check constraint

```sql
exec m.create_check_constraint @spec = N'{
  "name": "CK_products_price",
  "table": "sales.Products",
  "definition": "[price] > 0"
}';
```

### Let the name be derived from the definition

```sql
exec m.create_check_constraint @spec = N'{
  "table": "sales.Products",
  "definition": "([price] > 0 and [price] < 10000)"
}';
```

### Create a disabled constraint

```sql
exec m.create_check_constraint @spec = N'{
  "name": "CK_products_price",
  "table": "sales.Products",
  "definition": "[price] > 0",
  "disabled": true
}';
```

### Preview without executing

```sql
exec m.create_check_constraint @spec = N'{
  "name": "CK_products_price",
  "table": "sales.Products",
  "definition": "[price] > 0",
  "dryRun": true
}';
```

---

## Convergence

Convergent. Re-running the same spec returns `NO CHANGE` and changes nothing;
a changed spec is applied atomically (drop + re-add in one transaction), so a
failed re-add restores the original constraint.

---

## Related

- [`create_unique_constraint`](create_unique_constraint.md) — create or sync a unique constraint
- [`create_cc`](#) — alias forwarding to `create_check_constraint`