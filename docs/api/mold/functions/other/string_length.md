# `string_length`

Returns the logical length of a type from its `sysname` name and raw
`sys.columns.max_length` value, with an internal helper that works from system
type metadata.

---

## Signature

### `string_length`

```sql
create or alter function $(SchemaName).string_length
(
    @type       sysname,
    @max_length int
)
returns int
```

| Parameter     | Type      | Description                                              |
|---------------|-----------|----------------------------------------------------------|
| `@type`       | `sysname` | Type name to resolve (system type or user-defined alias).|
| `@max_length` | `int`     | Raw `max_length` in bytes, as stored by SQL Server.      |

**Returns:** `int` — logical length of the type, or `null` if the type cannot be
resolved to a base system type.

### `_string_length`

```sql
create or alter function $(SchemaName)._string_length
(
    @system_type_id int,
    @max_length     int
)
returns int
```

| Parameter        | Type  | Description                                          |
|------------------|-------|------------------------------------------------------|
| `@system_type_id`| `int` | Base system type id (`sys.types.system_type_id`).    |
| `@max_length`    | `int` | Raw `max_length` in bytes.                           |

**Returns:** `int` — logical length for the system type, or `null` when
`@system_type_id` is `null`.

### Functions

| Function           | Visibility | Parameters                              | Returns | Description                                 |
|--------------------|------------|-----------------------------------------|---------|---------------------------------------------|
| `string_length`    | public     | `@type sysname, @max_length int`        | `int`   | Resolves `@type` to its base type, then delegates to `_string_length`. |
| `_string_length`   | internal   | `@system_type_id int, @max_length int`  | `int`   | Maps a system type id and `max_length` to a logical length. |

---

## Behavior

`string_length`:

- Resolves `@type` using `TYPE_ID(@type)` and joins the requested type (`rt`) to
  its base type (`bt`) in `sys.types` where
  `bt.user_type_id = rt.system_type_id` and `bt.user_type_id = bt.system_type_id`.
- Passes `bt.system_type_id` and `@max_length` to `_string_length`.
- Returns `null` when `@type` cannot be resolved or has no matching base system
  type row.

`_string_length`:

- Returns `null` when `@system_type_id` is `null`.
- Looks up the non-user-defined system type row in `sys.types` where
  `user_type_id = system_type_id`.
- Maps the type family as follows:
  - `varchar`, `char`, `varbinary`, `binary` (`bytes`): returns `@max_length`.
  - `nvarchar`, `nchar` (`unicode`): returns `-1` when `@max_length = -1`,
    otherwise `@max_length / 2` (character count).
  - `text`, `ntext`, `xml`, `image` (`max`): returns `-1`.
  - Any other type (including non-string types): returns `0`.
- Returns `0` when `@system_type_id` is not `null` but matches no system type
  row, because the result variable is initialized to `0`.

---

## Convergence

Pure read. Deterministic for the same inputs and safe to call any number of
times.

---

## Errors

None. The functions do not `throw`. Unresolvable type names produce `null` via
`TYPE_ID(@type)`.

---

## Examples

```sql
select m.string_length(N'varchar', 50);      -- 50
select m.string_length(N'nvarchar', 100);    -- 50
select m.string_length(N'nvarchar', -1);     -- -1
select m.string_length(N'text', 16);         -- -1
select m.string_length(N'int', 4);           -- 0
select m._string_length(167, 100);           -- 50 (nvarchar)
select m._string_length(null, 100);          -- null
```

---

## Related

- [`column_length`](../column/column_api.md) - logical length of a column
- [`column_max_length`](../column/column_api.md) - raw `sys.columns.max_length`
- [`column_api`](../column/column_api.md) - scalar column property functions
