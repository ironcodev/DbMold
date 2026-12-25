# `type_info`

Parses a T-SQL type declaration and returns a single row of normalized type
metadata. It is a thin wrapper that selects all columns from `parse_type`.

---

## Signature

```sql
create or alter function type_info
(
    @type nvarchar(150)
)
returns table
```

| Parameter | Type           | Description                                              |
|-----------|----------------|----------------------------------------------------------|
| `@type`   | `nvarchar(150)`| T-SQL type declaration. See "Input formats".            |

**Returns:** a table with exactly one row of parsed type metadata for any input
(including invalid or unknown input); use `is_valid` and `validation_error` to
check the parse result.

### Functions

| Function    | Alias | Parameters             | Returns | Description                              |
|-------------|-------|------------------------|---------|------------------------------------------|
| `type_info` | -     | `@type nvarchar(150)`  | `table` | Selects `*` from `parse_type(@type)`.    |

### Result columns

| Column             | Type            | Description                                                                 |
|--------------------|-----------------|-----------------------------------------------------------------------------|
| `base_type_name`   | `nvarchar(4000)`| Original base type token before resolution (whitespace trimmed).            |
| `type_schema`      | `sysname`       | Schema part supplied in the declaration, or `null`.                         |
| `type_name`        | `sysname`       | Resolved type name from `sys.types`, or `null` when unknown.                |
| `normalized_type`  | `nvarchar(4000)`| Normalized T-SQL type declaration (args applied, schema-qualified UDTs).    |
| `args`             | `nvarchar(4000)`| Raw text inside the parentheses, or `null` when there are no arguments.     |
| `arg1`             | `nvarchar(4000)`| First argument, trimmed, or `null`.                                         |
| `arg2`             | `nvarchar(4000)`| Second argument, trimmed, or `null`.                                        |
| `system_type_id`   | `tinyint`       | `sys.types.system_type_id` of the resolved type.                            |
| `user_type_id`     | `int`           | `sys.types.user_type_id` of the resolved type.                              |
| `type_schema_id`   | `int`           | `sys.types.schema_id` of the resolved type.                                 |
| `is_user_defined`  | `bit`           | 1 when the resolved type is user-defined.                                   |
| `is_table_type`    | `bit`           | 1 when the resolved type is a user-defined table type.                      |
| `is_assembly_type` | `bit`           | 1 when the resolved type is a CLR/assembly type.                            |
| `collation_name`   | `sysname`       | Collation of the resolved type, or `null`.                                  |
| `is_max`           | `int`           | 1 when the first argument is `max`.                                         |
| `char_length`      | `int`           | Length in characters for `nchar`/`nvarchar`; bytes for other string types; `-1` for `max`; `null` for non-length types. |
| `byte_length`      | `int`           | Length in bytes as `sys.columns.max_length` would store; `-1` for `max`.    |
| `precision`        | `int`           | Numeric precision (declared or resolved from the type), or `null`.          |
| `scale`            | `int`           | Numeric scale (declared or resolved from the type), or `null`.              |
| `fractional_scale` | `int`           | Fractional seconds scale for `datetime2`/`datetimeoffset`/`time`, or `null`.|
| `is_valid`         | `int`           | 1 when the declaration is valid; 0 for unknown base type, bad arguments, or table types. |
| `validation_error` | `nvarchar(4000)`| Validation message when `is_valid = 0`; otherwise `null`.                   |
| `is_nullable`      | `int`           | 1 when the declaration ends with `?`; otherwise 0.                          |

---

## Specification

`@type` accepts T-SQL type declaration syntax (whitespace- and
bracket-tolerant):

| Input                     | Meaning                                                |
|---------------------------|--------------------------------------------------------|
| `'int'`                   | System type.                                           |
| `'varchar(100)'`          | System type with length argument.                      |
| `'nvarchar(max)'`         | `max` length; `is_max = 1`, `char_length = -1`.        |
| `'decimal(18,2)'`         | Precision and scale arguments.                         |
| `'datetime2(7)'`          | Fractional seconds precision.                          |
| `'uniqueidentifier'`      | System type without arguments.                         |
| `'[dbo].[MyUdt]'`         | Schema-qualified user-defined type.                    |
| `'varchar(100)?'`         | Trailing `?` marks the type as nullable (`is_nullable = 1`). |

---

## Behavior

- Returns `select u.* from $(SchemaName).parse_type(@type) as u`.
- Resolves the base type against `sys.types`, preferring user-defined types,
  then a matching supplied schema, then `dbo`.
- Normalizes length types to `type(n)`, decimal/numeric to `type(p,s)`,
  temporal types to `type(n)`, and schema-qualified user-defined types to
  `[schema].[type]`.
- Always returns one row; invalid declarations are reported through
  `is_valid = 0` and `validation_error` instead of raising:
  - unknown base type: `Unknown type name: <name>`
  - table type: `User-defined table types cannot be used as column types: <name>`
  - malformed arguments: `Invalid argument(s) for type <name>: (<args>)`
- Current database only; cross-database type resolution is not supported.

---

## Convergence

Pure read — safe to call any number of times.

---

## Errors

None. The function does not `throw`; validation failures are returned in
`is_valid` and `validation_error`.

---

## Examples

```sql
select * from m.type_info(N'int');

select * from m.type_info(N'varchar(100)');

select * from m.type_info(N'[dbo].[MyUdt]');

select * from m.type_info(N'varchar(100)?');

select is_valid, validation_error
from m.type_info(N'not_a_type');
```

---

## Related

- [`type_exists`](type_exists.md) — check whether a user-defined type exists
- [`create_type`](../../procedures/type/create_type.md) — create or converge a type
- [`create_column`](../../procedures/column/create_column.md) — use a type declaration on a column
- [`column_type_info`](../column/column_type_info.md) — type metadata for an existing column
