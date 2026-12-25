# `column_constraints`

Returns one row per constraint on a column or table: check constraints (`CC`),
default constraints (`D`), unique constraints (`UC`), and foreign keys on the
referencing side (`FKC`). The type of constraint can be filtered with `@type`,
and a two-part table name returns every constraint on that table.

---

## Signature

### `column_constraints`

```sql
create or alter function column_constraints
(
    @column $(SchemaName).object_name,
    @type   varchar(200)
)
returns table
```

| Parameter | Type                        | Description                                                        |
|-----------|-----------------------------|--------------------------------------------------------------------|
| `@column` | `$(SchemaName).object_name` | Column or table reference. See "Input formats".                    |
| `@type`   | `varchar(200)`              | Comma-separated constraint filter tokens. Empty = `All`. See "Specification". |

**Returns:** a table with one row per matching constraint/column pair.

| Column                     | Type            | Description                                                               |
|----------------------------|-----------------|---------------------------------------------------------------------------|
| `constraint_type`          | `varchar(3)`    | Constraint kind: `CC`, `D`, `UC`, or `FKC`.                               |
| `constraint_name`          | `sysname`       | Constraint name.                                                          |
| `constraint_object_id`     | `int`           | Constraint object id.                                                     |
| `parent_object_id`         | `int`           | Parent table object id.                                                   |
| `parent_object`            | `nvarchar(max)` | Quoted `schema.table` of the parent table.                                |
| `parent_column_id`         | `int`           | Column id on the parent table (`0` for table-level checks).               |
| `parent_column`            | `sysname`       | Column name on the parent table; `null` when `parent_column_id = 0`.      |
| `definition`               | `nvarchar(max)` | Check/default definition; `null` for `UC` and `FKC`.                      |
| `create_date`              | `datetime`      | Constraint create date.                                                   |
| `modify_date`              | `datetime`      | Constraint modify date.                                                   |
| `ms_shipped`               | `bit`           | `is_ms_shipped` flag (`0` for `UC` and `FKC`).                            |
| `published`                | `bit`           | `is_published` flag (`0` for `UC` and `FKC`).                             |
| `schema_published`         | `bit`           | `is_schema_published` flag (`0` for `UC` and `FKC`).                      |
| `disabled`                 | `bit`           | Disabled flag (`0` for `D` and `UC`).                                     |
| `not_for_replication`      | `bit`           | `is_not_for_replication` flag (`0` for `D` and `UC`).                     |
| `not_trusted`              | `bit`           | `is_not_trusted` flag (`0` for `D` and `UC`).                             |
| `uses_database_collation`  | `bit`           | `uses_database_collation` flag (`0` for `D`, `UC`, and `FKC`).            |
| `system_named`             | `bit`           | `is_system_named` flag.                                                   |
| `unique_index_id`          | `int`           | Backing unique index id for `UC`; `null` for other types.                 |

### `col_constraints`

```sql
create or alter function col_constraints
(
    @column $(SchemaName).object_name,
    @type   varchar(200)
)
returns table
```

Alias for `column_constraints`: returns the same columns and behaves
identically.

### `column_check_constraints`

```sql
create or alter function column_check_constraints
(
    @column $(SchemaName).object_name
)
returns table
```

Returns only `CC` rows from `column_constraints(@column, 'CC')`, projected to:

| Column                    | Type            | Description                                            |
|---------------------------|-----------------|--------------------------------------------------------|
| `constraint_name`         | `sysname`       | Check constraint name.                                 |
| `constraint_object_id`    | `int`           | Check constraint object id.                            |
| `parent_object`           | `nvarchar(max)` | Quoted `schema.table` of the parent table.             |
| `parent_column`           | `sysname`       | Column name; `null` for table-level checks.            |
| `definition`              | `nvarchar(max)` | Check constraint definition.                           |
| `create_date`             | `datetime`      | Create date.                                           |
| `modify_date`             | `datetime`      | Modify date.                                           |
| `ms_shipped`              | `bit`           | `is_ms_shipped` flag.                                  |
| `disabled`                | `bit`           | Disabled flag.                                         |
| `not_for_replication`     | `bit`           | `is_not_for_replication` flag.                         |
| `not_trusted`             | `bit`           | `is_not_trusted` flag.                                 |
| `published`               | `bit`           | `is_published` flag.                                   |
| `schema_published`        | `bit`           | `is_schema_published` flag.                            |
| `system_named`            | `bit`           | `is_system_named` flag.                                |
| `uses_database_collation` | `bit`           | `uses_database_collation` flag.                        |

### `col_ccs`

```sql
create or alter function col_ccs
(
    @column $(SchemaName).object_name
)
returns table
```

Alias for `column_check_constraints`: returns only `CC` rows with the same
projected columns.

### `col_ucs`

```sql
create or alter function col_ucs
(
    @column $(SchemaName).object_name
)
returns table
```

Returns only `UC` rows from `column_constraints(@column, 'UC')` with the full
`column_constraints` result shape.

---

## Specification

### Input formats

`@column` accepts the same forms as `parse_column_name` / `parse_table_name`:

| Input                              | Resolves to                          |
|------------------------------------|--------------------------------------|
| `'Table.Column'`                   | `dbo.Table.Column`                   |
| `'Schema.Table.Column'`            | `Schema.Table.Column`                |
| `'Db.Schema.Table.Column'`         | `Db.Schema.Table.Column`             |
| `'[sales].[My.Table].[My.Column]'` | `sales.[My.Table].[My.Column]`       |
| `'Schema.Table'` (table name)      | all constraints of `Schema.Table`    |
| `'Table'`                          | all constraints of `dbo.Table`       |

A column reference returns constraints on that column; a two-part table name
returns constraints for every column of that table.

### `@type` filter tokens

`@type` is split on commas; each token is trimmed and lower-cased. An empty
`@type` (per `is_empty`) is treated as `All`. Matching is case-insensitive and
whitespace-trimmed.

| Constraint kind | Accepted tokens                                                        |
|-----------------|------------------------------------------------------------------------|
| All             | `all`                                                                  |
| `CC`            | `cc`, `check-constraint`, `check constraint`                           |
| `UC`            | `uc`, `unique-constraint`, `unique constraint`                         |
| `D`             | `d`, `default`, `default-constraint`, `default constraint`             |
| `FKC`           | `fkc`, `foreign-key`, `foreign key`, `foreign-key-constraint`, `foreign key constraint` |

The special token `all` selects every kind. Multiple tokens may be combined
with commas (for example `'CC,UC'`). Unknown tokens match nothing.

---

## Behavior

- Current database only; cross-database references are not supported.
- `CC` rows come from `sys.check_constraints`; `D` rows from
  `sys.default_constraints`; `UC` rows from `sys.key_constraints` (`type = 'UQ'`)
  joined to their key columns (`sys.index_columns` with `key_ordinal > 0`);
  `FKC` rows from `sys.foreign_keys` joined to `sys.foreign_key_columns`.
- Column matching uses `columnproperty(object_id, column, 'columnid')`; a
  missing column yields no rows from parsed references with no matching
  constraints.
- For table-level check constraints (`parent_column_id = 0`), a column
  reference also matches when the token appears in
  `_normalize_check_constraint(definition)` (case-insensitive substring match).
- Default constraints match only on column-level `parent_column_id`.
- `UC` rows expand to one row per key column of the unique constraint.
- `FKC` rows are reported only for the referencing (child) side and expand to
  one row per child column of the foreign key.
- Constraints with `is_nullable`-style attributes not applicable to their kind
  are emitted as constant `0`/`null` values (see result table).
- Never raises.

---

## Convergence

Pure read — safe to call any number of times.

---

## Errors

None. The functions do not `throw`.

---

## Examples

```sql
-- all constraints on a column or a table
select * from m.column_constraints(N'dbo.Users.Age', '');
select * from m.col_constraints(N'dbo.Users', 'All');

-- filter by kind (aliases accepted)
select * from m.column_constraints(N'dbo.Users.Age', 'CC');
select * from m.column_constraints(N'dbo.Users.Age', 'check-constraint');
select * from m.column_constraints(N'dbo.Users.Email', 'UC,unique-constraint');
select * from m.column_constraints(N'dbo.Users.CreatedAt', 'default');
select * from m.column_constraints(N'dbo.Orders.UserId', 'foreign key');

-- convenience wrappers
select * from m.column_check_constraints(N'dbo.Users.Age');
select * from m.col_ccs(N'dbo.Users.Age');
select * from m.col_ucs(N'dbo.Users.Email');
```

---

## Related

- [`column_info`](column_info.md) — detailed column metadata
- [`column_api`](column_api.md) — scalar column property functions
- [`parse_column_name`](parse_column_name.md) — column name parser
- [`parse_table_name`](parse_table_name.md) — table name parser
