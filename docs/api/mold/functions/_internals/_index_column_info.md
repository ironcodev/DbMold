# `_index_column_info`

Internal table-valued helper that parses a single index key-column element into a
bracket-stripped column name and a normalized sort order. It never raises;
callers decide how to handle invalid sort orders.

---

## Signature

```sql
create or alter function m._index_column_info
(
    @column nvarchar(max)
)
returns table
```

| Parameter | Type            | Description                                  |
|-----------|-----------------|----------------------------------------------|
| `@column` | `nvarchar(max)` | Index key-column element to parse.           |

**Returns:** a single row with the columns below.

| Column             | Type           | Description                                                       |
|--------------------|----------------|-------------------------------------------------------------------|
| `name`             | `sysname`      | Bracket-stripped, trimmed column name.                            |
| `sort_order`       | `nvarchar(20)` | `'ASC'`, `'DESC'`, or the raw uppercased sort value.              |
| `sort_order_valid` | `bit`          | `1` when sort is absent, `ASC`, or `DESC`; otherwise `0`.         |

---

## Specification

`@column` accepts one of the following forms:

| Input                              | `name`    | `sort_order` | `sort_order_valid` |
|------------------------------------|-----------|--------------|--------------------|
| `'Code'`                           | `Code`    | `ASC`        | `1`                |
| `'[Code]'`                         | `Code`    | `ASC`        | `1`                |
| `'{"name":"Price","sort":"desc"}'` | `Price`   | `DESC`       | `1`                |
| `'{"name":"Price"}'`               | `Price`   | `ASC`        | `1`                |
| `'{"name":"Price","sort":"foo"}'`  | `Price`   | `FOO`        | `0`                |

A plain string is always treated as the column name with ascending sort; there
is no trailing ` ASC` / ` DESC` suffix. Sort order is expressed with the object
form only.

---

## Behavior

- Trims leading whitespace before checking for `{`, then treats the input as a
  JSON object when the first non-space character is `{`.
- For object input, reads `name` and `sort` with `json_value`. The `name` is
  trimmed and all `[` / `]` characters are stripped before casting to `sysname`.
- For non-object input, the entire raw string is used as `name` (trimmed and
  bracket-stripped) and `sort` is `null`.
- `sort` is trimmed and uppercased into `sort_order`. A `null` sort defaults to
  `'ASC'` and is valid.
- `sort_order_valid` is `1` when the normalized sort is `null`, `'ASC'`, or
  `'DESC'`; any other value yields `0` while still being returned raw in
  `sort_order`.
- The function never raises. Procedures may throw on `sort_order_valid = 0`;
  table-valued functions stay lenient.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function never raises. Invalid JSON is subject to SQL Server's
`json_value` behavior; valid object input with an unrecognized sort is reported
via `sort_order_valid = 0` rather than an error.

---

## Examples

```sql
select * from m._index_column_info(N'Code');
select * from m._index_column_info(N'[Code]');
select * from m._index_column_info(N'{"name":"Price","sort":"desc"}');
select * from m._index_column_info(N'{"name":"Price"}');
select * from m._index_column_info(N'{"name":"Price","sort":"foo"}');
```

---

## Related

- [`index_info`](../index/index_info.md) - detailed index metadata
- [`create_index`](../../procedures/index/create_index.md) - create or sync an index
