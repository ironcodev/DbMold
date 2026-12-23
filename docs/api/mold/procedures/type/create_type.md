# `create_type`

Creates or converges a user-defined **type** from a JSON specification:
either an alias (user-defined data) type using `base_type`, or a table type
using `columns`. Idempotent: re-running the same `@spec` is safe.

> Use `m` for the schema if you installed `dist/install-m.sql`.

---

## Signature

```sql
create or alter procedure create_type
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

Exactly one of `base_type` or `columns` is required. The former creates an
alias type; the latter creates a table type. The old property name `type`
was renamed to `base_type` and is rejected with a hint.

### Alias type

```json
{
  "name":      "dbo.phone_number",
  "base_type": "varchar(20)",
  "nullable":  false,
  "rebuild":   false,
  "dryRun":    false,
  "timeout":   10000
}
```

| Property   | Type    | Required | Default | Description                                              |
|------------|---------|----------|---------|----------------------------------------------------------|
| `name`     | string  | yes      | —       | Type: `Type`, `Schema.Type`, or `Db.Schema.Type`. The schema must exist. |
| `base_type`| string  | yes      | —       | Base type declaration, parsed by `parse_type`. See "Base type". |
| `nullable` | boolean | no       | `false` | Whether the type is nullable. A trailing `?` on `base_type` also means nullable. |
| `rebuild`  | boolean | no       | `false` | Force the drop + create path even when the definition matches. |
| `dryRun`   | boolean | no       | `false` | Generate SQL without executing it.                        |
| `timeout`  | integer | no       | `10000` | App-lock timeout in milliseconds.                         |

### Table type

```json
{
  "name": "dbo.phone_list",
  "columns": [
    { "name": "phone", "type": "varchar(20)", "nullable": false },
    { "name": "is_primary", "type": "bit" }
  ],
  "rebuild": false,
  "dryRun":  false,
  "timeout": 10000
}
```

| Property   | Type    | Required | Default | Description                                              |
|------------|---------|----------|---------|----------------------------------------------------------|
| `name`     | string  | yes      | —       | Type: `Type`, `Schema.Type`, or `Db.Schema.Type`. The schema must exist. |
| `columns`  | array   | yes      | —       | One object per column. See "Table type columns".          |
| `rebuild`  | boolean | no       | `false` | Force the drop + create path even when the definition matches. |
| `dryRun`   | boolean | no       | `false` | Generate SQL without executing it.                        |
| `timeout`  | integer | no       | `10000` | App-lock timeout in milliseconds.                         |

`nullable` is not valid with `columns`; set nullability on each column.

### Base type

`base_type` follows T-SQL declaration syntax and is parsed by `parse_type`.
Examples: `int`, `varchar(20)`, `nvarchar(max)`, `decimal(10,2)`,
`datetime2(7)`.

SQL Server restricts the base type of an alias type. The supported families are:

| Family | Types |
|--------|-------|
| Integer | `bigint`, `int`, `smallint`, `tinyint` |
| Binary | `binary`, `varbinary` (including `varbinary(max)`) |
| Bit | `bit` |
| Character | `char`, `nchar`, `nvarchar` (including `nvarchar(max)`), `varchar` (including `varchar(max)`) |
| Date/time | `date`, `datetime`, `datetime2`, `datetimeoffset`, `smalldatetime`, `time` |
| Numeric | `decimal`, `numeric`; `float`, `real` |
| Other | `image`, `money`, `smallmoney`, `sql_variant`, `text`, `ntext`, `uniqueidentifier` |

Synonyms of those types are accepted as well. `sysname` is not valid as an
alias base type; use `nvarchar(128)` instead.

> An argument-less `decimal` or `numeric` is normalized by `parse_type` to
> `decimal(38,0)` / `numeric(38,0)`. Specify precision and scale explicitly
> when you need a different definition.

- A user-defined or assembly type cannot be the base type; `50002` is raised.
- A system type outside the list above (`sysname`, `xml`, `geography`,
  `geometry`, `hierarchyid`, `timestamp`/`rowversion`, ...) raises `50002`.
- `binary(max)`, `char(max)`, and `nchar(max)` are rejected with `50002`.
- An unknown type name or malformed argument raises `50002` with the
  `parse_type` validation message.
- A trailing `?` means nullable: `"base_type": "varchar(20)?"`.

### Nullability (alias types)

`nullable` defaults to `false`, so a type is created `not null` unless the spec
says otherwise. A trailing `?` on `base_type` sets it nullable. Setting
`"nullable": false` together with a trailing `?` is a conflict and raises
`50002`.

> SQL Server itself defaults an alias type to `NULL` when the nullability is
> omitted from `create type`. DbMold deliberately defaults to `false` instead,
> so specs are explicit and converge deterministically.

### Table type columns

`columns` must be a nonempty JSON array. Each entry supports:

| Property   | Type    | Required | Default | Description                                      |
|------------|---------|----------|---------|--------------------------------------------------|
| `name`     | string  | yes      | —       | Column name, at most 128 characters; unique within the type. |
| `type`     | string  | yes      | —       | Column type declaration, parsed by `parse_type`. |
| `nullable` | boolean | no       | `false` | Whether the column is nullable. A trailing `?` on `type` also means nullable. |

- Column order is significant and is compared during convergence.
- Column `type` may be any type valid for a table column, including an alias
  type (for example `dbo.money_amount`).
- Only `name`, `type`, and `nullable` are managed. Identity, defaults,
  computed expressions, collation, primary keys, unique/check constraints,
  and indexes on a table type are **not** managed by this object.
- `nullable` must be a JSON boolean. Setting it explicitly to `false` while
  the column `type` ends in `?` raises `50002`.

### Generated DDL

Alias type:

```sql
create type [dbo].[phone_number] from varchar(20) not null;
```

Table type:

```sql
create type [dbo].[phone_list] as table
(
    [phone] varchar(20) not null,
    [is_primary] bit not null
);
```

---

## Behavior

- The current state is read from `sys.types` — and from `sys.columns` for a
  table type — under an exclusive application lock. The procedure owns a
  transaction, or a savepoint inside the caller's transaction.
- Absent type → it is created.
- `dryRun: true` returns the generated SQL instead of executing it. No
  dependency check is performed.
- Present and identical → `NO CHANGE`.
- Present and different → `drop type` + `create type` in one batch; status
  `ALTERED`.
- `rebuild: true` → the same drop + create even when identical.
- Before a recreate (and only when `dryRun: false`) a dependency gate raises
  `50010` when a table column (`sys.columns`), a routine or table-valued
  parameter (`sys.parameters`), or an entry from `m.type_dependencies` uses
  the existing type.
- An existing **alias** type cannot be replaced by a table type, and an
  existing **table type** cannot be replaced by an alias type; `50010` is
  raised. Use the matching property (`base_type` or `columns`), or drop the
  type first.
- An existing **CLR user type** with the resolved name is not replaced;
  `50010` is raised.
- A memory-optimized table type is not supported; `50010` is raised.
- Types live in `sys.types`, a namespace separate from `sys.objects`, so an
  existing table, view, or procedure with the same name does not block a
  create.
- Only the current database is supported. Types are schema-scoped objects; temp
  type names are not supported.

---

## Convergence

Convergence is keyed by type **name** (the resolved `schema.name`).

### Alias types

Compared attributes:

- `system_type_id` — `decimal` (106) and `numeric` (108) are treated as the
  same family.
- character/binary length for `char`, `varchar`, `nchar`, `nvarchar`,
  `binary`, `varbinary`. `nchar`/`nvarchar` are compared in characters
  (`max_length` is bytes), and `-1` means `max`.
- precision and scale for `decimal` / `numeric`.
- scale for `time`, `datetime2`, `datetimeoffset`.
- `is_nullable`.

### Table types

Compared attributes, per column and in order:

- column count;
- column order;
- column name;
- `user_type_id` (this distinguishes alias/CLR types exactly);
- character/binary length for the system string/binary types;
- precision and scale for `decimal` / `numeric`;
- scale for `time`, `datetime2`, `datetimeoffset`;
- `is_nullable`.

### Limitations

- SQL Server has no `alter type`, so **any** difference, however small, is a
  drop + create. There is no in-place alteration.
- Because the type is dropped and recreated, dependents block the operation:
  columns, parameters, and modules using the type must be dropped first.
- Recreating a table type drops unmanaged properties (identity, defaults,
  computed expressions, collation, constraints, indexes) along with the type;
  if the managed columns match, the type is left untouched.

---

## Errors

| Number  | Meaning                                                        |
|---------|----------------------------------------------------------------|
| `50000` | Invalid `@spec`: bad JSON, missing/empty/invalid `name`, four-part name, temp name, cross-database name, target schema that does not exist, legacy `"type"` property, both or neither of `base_type`/`columns`, `nullable` with `columns`, missing/empty `base_type`, missing/empty/non-array `columns`, unknown/duplicate column property, invalid/duplicate column name, missing/empty column `type`, or a non-boolean column `nullable`. |
| `50002` | Invalid or unsupported base type or column type, including a user-defined/assembly base type, a system type outside the alias base-type list, `sysname`, `binary(max)`/`char(max)`/`nchar(max)`, or the `nullable` / trailing `?` conflict. |
| `50003` | Could not acquire the app lock within `timeout`.               |
| `50010` | An alias/table kind mismatch, a CLR type, a memory-optimized table type, or dependent objects block a recreate. |
| `50020` | The caller transaction is not committable.                     |

---

## Examples

### Create an alias type with defaults (not null)

```sql
exec m.create_type @spec = N'{
  "name": "dbo.phone_number",
  "base_type": "varchar(20)"
}';
```

### Create a nullable alias type

```sql
exec m.create_type @spec = N'{
  "name": "sales.money_amount",
  "base_type": "decimal(10,2)",
  "nullable": true
}';
```

### Nullable via the trailing `?`

```sql
exec m.create_type @spec = N'{
  "name": "sales.money_amount",
  "base_type": "decimal(10,2)?"
}';
```

### Create a table type

```sql
exec m.create_type @spec = N'{
  "name": "dbo.phone_list",
  "columns": [
    { "name": "phone", "type": "varchar(20)" },
    { "name": "is_primary", "type": "bit", "nullable": true }
  ]
}';
```

### Converge a table type

```sql
exec m.create_type @spec = N'{
  "name": "dbo.phone_list",
  "columns": [
    { "name": "phone", "type": "varchar(30)" },
    { "name": "is_primary", "type": "bit", "nullable": true }
  ]
}';
-- status = N'ALTERED'; detail = N'table type recreated'
```

### Preview without executing

```sql
exec m.create_type @spec = N'{
  "name": "dbo.phone_list",
  "columns": [ { "name": "phone", "type": "varchar(20)" } ],
  "dryRun": true
}';
```

### Force a rebuild

```sql
exec m.create_type @spec = N'{
  "name": "dbo.phone_list",
  "columns": [ { "name": "phone", "type": "varchar(20)" } ],
  "rebuild": true
}';
```

---

## Idempotency

Convergent. Re-running the same spec returns `NO CHANGE` and changes nothing.
A changed spec is applied atomically; a failed recreate rolls back, restoring
the original type. Recreating a type that has dependents fails with `50010`
before any DDL runs, so the original type is left intact.

---

## Related

- [`drop_type`](drop_type.md) — drop a user-defined type
- [`type_exists`](type_exists.md) — check whether a type exists
- [`create_column`](create_column.md) — add a column that may use a type
- [`create_table`](create_table.md) — create a table (columns, primary key)
