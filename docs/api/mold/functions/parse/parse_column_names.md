# `parse_column_names`

Parses a string as either a single column reference or a parenthesized list of
column names on a table, and returns the resulting db, schema, table, and
column parts as rows.

---

## Signature

```sql
create or alter function parse_column_names
(
    @name nvarchar(2000)
)
returns table
```

| Parameter | Type            | Description                                                  |
|-----------|-----------------|--------------------------------------------------------------|
| `@name`   | `nvarchar(2000)` | Column reference or `Table(Column, ...)` list. See "Input formats". |

**Returns:** a table with one row per parsed column.

| Column          | Type                       | Description                                                    |
|-----------------|----------------------------|----------------------------------------------------------------|
| `object_id`     | `int`                      | Resolved table object id, or `null` if unresolved.             |
| `db`            | `sysname`                  | Database name.                                                 |
| `schema`        | `sysname`                  | Schema name.                                                   |
| `table`         | `sysname`                  | Table name.                                                    |
| `column`        | `sysname`                  | Column name.                                                   |
| `real_table`    | `sysname`                  | Parsed real table name.                                        |
| `quoted_table`  | `$(SchemaName).object_name`| Quoted table reference.                                        |
| `quoted_column` | `$(SchemaName).object_name`| Quoted column reference.                                       |
| `ord`           | `int`                      | 1-based ordinal of the column in the list (or `1` for single-column form). |
| `sort`          | `varchar(4)`               | Sort direction token; `'asc'` by default for multi-column form. |
| `sort_valid`    | `bit`                      | `1` when `sort` is `asc`/`desc` (case-insensitive), `0` otherwise. |

---

## Input formats

The string is trimmed on both ends. Names are not validated against existing
database objects.

### Single column

| Input                            | Resolves to                          |
|----------------------------------|--------------------------------------|
| `'Table.Column'`                 | `{db_name()}.dbo.Table.Column`       |
| `'#Table.Column'`                | `tempdb.dbo.#Table.Column`           |
| `'##Table.Column'`               | `tempdb.dbo.##Table.Column`          |
| `'Schema.Table.Column'`          | `{db_name()}.Schema.Table.Column`    |
| `'Db.Schema.Table.Column'`       | `Db.Schema.Table.Column`             |
| `'[sales].[My.Table].[My.Column]'` | `{db_name()}.sales.[My.Table].[My.Column]` |

### Multiple columns

| Input                                  | Resolves to                          |
|----------------------------------------|--------------------------------------|
| `'Table(Col1, Col2)'`                  | `{db_name()}.dbo.Table` with columns `Col1`, `Col2` |
| `'Table([Col1], [Col2])'`              | quoted column names                  |
| `'Table(Col1, Col2 DESC)'`             | sort token parsed per column         |
| `'Table(Col1 ASC, [Col2])'`            | sort tokens parsed per column        |
| `'Table([Col1] ASC, [Col2] DESC)'`     | sort tokens parsed per column        |
| `'#Table(Col1, Col2)'`                 | temp table `tempdb.dbo.#Table`       |
| `'##Table(Col1, Col2)'`                | temp table `tempdb.dbo.##Table`      |
| `'Schema.Table(Col1, Col2)'`           | `{db_name()}.Schema.Table`           |
| `'Db.Schema.Table(Col1, Col2)'`        | `Db.Schema.Table`                    |
| `'[sales].[My.Table].[My(Col1, Col2)]'` | bracketed identifiers preserved     |

---

## Behavior

- Supports temp tables.
- Delegates the table portion to `parse_table_name` and the single-column form
  to `parse_column_name`.
- A multi-column form is recognized only when the trimmed input ends with `)`
  and contains a `(` at bracket depth 0. The text before the matching `(` is
  treated as the table reference; the text inside the parentheses is split into
  column items.
- Column items are parsed with `openjson`; commas separate items and double
  quotes inside an item are escaped. Each item is trimmed.
- An item is split on the last space: the leading part is `column`, the trailing
  part is `sort`; if there is no space, `column` is the whole item and `sort`
  defaults to `'asc'` in the multi-column form.
- In the single-column form `sort` comes from the trailing token after the last
  space (or is `null` when absent); `sort_valid` is `null` when `sort` is `null`.
- If a multi-column form is detected, the single-column branch does not emit
  rows. The single-column branch also requires `parse_column_name` to return a
  non-null `column`.
- Does not check validity of db, schema, table, or column names. Mainly used for
  primary key/foreign key references.
- Never raises.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select * from m.parse_column_names(N'Table.Column');

select * from m.parse_column_names(N'sales.Orders(Id ASC, Total DESC)');
```

---

## Related

- [`parse_column_name`](parse_column_name.md) — single column parser
- [`parse_table_name`](parse_table_name.md) — table name parser
- [`parse_constraint_name`](parse_constraint_name.md) — constraint name parser
