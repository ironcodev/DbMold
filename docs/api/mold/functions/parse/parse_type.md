# `parse_type`

Parses a T-SQL type declaration string and returns a single row of normalized
metadata describing the type. Intended as the single source of truth for type
resolution inside `create_column` and other helpers that reason about a
column's declared type.

---

## Signature

```sql
create or alter function parse_type
(
    @type nvarchar(4000)
)
returns table
```

| Parameter | Type            | Description                       |
|-----------|-----------------|-----------------------------------|
| `@type`   | `nvarchar(4000)` | Type declaration string. See "Input formats". |

**Returns:** a table with exactly one row.

| Column             | Type            | Description                                                                 |
|--------------------|-----------------|-----------------------------------------------------------------------------|
| `base_type_name`   | `nvarchar(4000)`| Base type name as supplied, brackets stripped.                              |
| `type_schema`      | `sysname`       | Explicit type schema part, or `null`.                                       |
| `type_name`        | `sysname`       | Resolved `sys.types.name`, or `null` when unknown.                          |
| `normalized_type`  | `nvarchar(4000)`| Canonical formatted type declaration; `null` when unknown.                  |
| `args`             | `nvarchar(4000)`| Raw argument text inside parentheses, or `null`.                            |
| `arg1`             | `nvarchar(4000)`| First trimmed argument, or `null`.                                          |
| `arg2`             | `nvarchar(4000)`| Second trimmed argument, or `null`.                                         |
| `system_type_id`   | `int`           | `sys.types.system_type_id`, or `null`.                                      |
| `user_type_id`     | `int`           | `sys.types.user_type_id`, or `null`.                                        |
| `type_schema_id`   | `int`           | `sys.types.schema_id`, or `null`.                                           |
| `is_user_defined`  | `bit`           | Whether the type is user-defined.                                           |
| `is_table_type`    | `bit`           | Whether the type is a user-defined table type.                              |
| `is_assembly_type` | `bit`           | Whether the type is a CLR/assembly type.                                    |
| `collation_name`   | `sysname`       | Type collation name, or `null`.                                             |
| `is_max`           | `bit`           | 1 when `arg1` is `max` (case-insensitive).                                  |
| `char_length`      | `int`           | Length in characters for `nchar`/`nvarchar`, otherwise `null`.              |
| `byte_length`      | `int`           | Matches stored `sys.columns.max_length` (`-1` for max).                     |
| `precision`        | `int`           | Numeric/date precision, or `null`.                                          |
| `scale`            | `int`           | Numeric/date scale, or `null`.                                              |
| `fractional_scale` | `int`           | Fractional seconds precision for `datetime2`/`datetimeoffset`/`time`.       |
| `is_valid`         | `bit`           | 1 when the type is usable as a column type.                                 |
| `validation_error` | `nvarchar(4000)`| Human-readable validation error, or `null` when valid.                      |
| `is_nullable`      | `bit`           | 1 when the input ended with `?`.                                            |

---

## Input formats

The input is trimmed, brackets are stripped from the base type name, and the
trailing `?` marks the column as nullable:

| Input                | Notes                                                        |
|----------------------|--------------------------------------------------------------|
| `'int'`              | System type with no arguments.                               |
| `'varchar(100)'`     | Single length argument.                                      |
| `'nvarchar(max)'`    | `max` length; `byte_length = -1`.                            |
| `'decimal(18,2)'`    | Precision and scale.                                         |
| `'datetime2(7)'`     | Fractional seconds precision `0..7`.                         |
| `'uniqueidentifier'` | Non-parameterized system type.                               |
| `'[dbo].[MyUdt]'`    | Schema-qualified user-defined type.                          |
| `'varchar(100)?'`    | Trailing `?` sets `is_nullable = 1`.                         |

### Parsing details

- Whitespace around the declaration, type name, and arguments is trimmed.
- `args` is populated when the cleaned string contains `(` and ends with `)`.
- Arguments are split at the first comma into `arg1` and trimmed `arg2`.
- A base name of the form `schema.type` (or `[schema].[type]`) yields both
  `type_schema` and `base_type_name`.
- Type lookup uses `sys.types` matching the base name and, when a schema part
  is given, that schema. System types (`is_user_defined = 0`) are preferred,
  then explicit schema matches, then `dbo`.

### Supported argument grammars

| Type(s)                                             | Allowed arguments                       | Normalization                          |
|-----------------------------------------------------|-----------------------------------------|----------------------------------------|
| `char`, `varchar`, `binary`, `varbinary`            | `max` or positive integer; default `1`  | `type(arg)`                            |
| `nchar`, `nvarchar`                                 | `max` or positive integer; default `1`  | `type(arg)`; `byte_length` is `arg * 2`|
| `decimal`, `numeric`                                | precision `1..38`, scale `0..precision` | `type(precision,scale)`; scale `0` if omitted |
| `datetime2`, `datetimeoffset`, `time`               | scale `0..7`                            | `type(scale)`; defaults to type scale  |
| User-defined types                                  | no arguments                            | quoted `schema.type` when schema given|
| Other system types                                  | no arguments                            | resolved type name                     |

---

## Behavior

- `char_length` is in characters for `nchar`/`nvarchar`; `byte_length` is in
  bytes (`arg * 2` for `nchar`/`nvarchar`) and matches what
  `sys.columns.max_length` stores, with `-1` for `max`.
- For length types without an argument, the default length is `1` (2 bytes for
  `nchar`/`nvarchar`).
- For `decimal`/`numeric`, precision comes from `arg1` (or the type's default
  precision) and scale from `arg2`, defaulting to `0` when `arg1` is supplied.
- For `datetime2`/`datetimeoffset`/`time`, `fractional_scale` equals `arg1`
  when supplied, otherwise the type's default scale.
- `is_valid = 0` when:
  - the base type is unknown (`type_name is null`);
  - a user-defined table type is used (`is_table_type = 1`);
  - arguments are malformed or supplied for a type that takes none.
- `validation_error` is emitted in priority order: unknown type, then
  user-defined table type, then invalid argument(s).
- Unknown types have `normalized_type = null`.
- Never raises; validation errors are returned via `is_valid` and
  `validation_error`.

---

## Convergence

Pure read — safe to call any number of times.

---

## Errors

None. The function does not `throw`; callers should raise using
`validation_error` verbatim when `is_valid = 0`.

---

## Examples

```sql
select * from m.parse_type(N'varchar(100)');

select * from m.parse_type(N'nvarchar(max)?');

select * from m.parse_type(N'decimal(18,2)');

select * from m.parse_type(N'datetime2(7)');

select * from m.parse_type(N'[dbo].[MyUdt]');

select normalized_type, is_valid, validation_error
from m.parse_type(N'varchar(0)');
```

---

## Related

- [`parse_object_name`](parse_object_name.md) — parse an object reference
- [`parse_table_name`](parse_table_name.md) — parse a table reference
- [`column_info`](../column/column_info.md) — column metadata
- [`create_column`](../../procedures/column/create_column.md) — create a column
