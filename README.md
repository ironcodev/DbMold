# `DbMold`

> **Mold your SQL Server database schema — in json, easy, dependency-free and idempotent.**

`DbMold` is a package containing helper `T-SQL` stored procedures and functions that 
comes in handy in tackling SQL Server databases and makes development easier.

## Features

- **Dependency-free**: pure T-SQL, no CLR, no external library.
- **Declarative vs. imperative**: sits between raw DDL and full migration engines (`Flyway`/`Liquibase`/`EF`).
- **JSON specs**: one JSON string `@spec` parameter per procedure/udf, easy to call in `.sql` script or from any programming language.
- **up/down agnostic**: can be used in any update script in either direction, **up** (updating) or **down** (downgrading).
- **Idempotent**: safe to run repeatedly; no-op when nothing changes.
- **CI/CD friendly**: drop the scripts into any deployment pipeline.
- **Safe**: all identifiers are validated and quoted with `QUOTENAME` before being concatenated into dynamic SQL.

## Two sets of API

`DbMold` is actually two libraries in one and contains two sets of api:

### Schema-management API (finite, closed)
**Source**: [`./src/mold`](src/mold/)

A closed set of helpers that focus on **schema management** and make this job both **easy** and **idempotent** (**safe to run multiple times**).

These helpers usually are suitable for migration scripts, come in handy for DBAs.

> Helpers whose name starts with underline are meant for internal operations performed by other top-level helpers.
They should not be assumed as `DbMold` api.

### General-purpose helpers (open, growing)
**Source**: [`./src/helpers`](src/helpers/)
General-purpose procedures/functions that operate just on their inputs, not tables, and rows.

They are useful in any project and can be used in back-end codes, other stored procedures, functions,
views, etc. They come in handy for developers.

Examples: `is_decimal`, `is_empty`, `pad_left`, `pad_right`, `trim_whitespace`, `json_equals`,
`base64`/`hex` from/to `varbinary` conversion, `pagination_info`, `str_compare`, and more.

The list is open and growing. So, new helpers are welcome and can be added in the future.

---

## What `DbMold` is *not*
- It is **not** a migration tool to handle databse update/downgrade. It does not track versions, order
  scripts, or compute a plan. Use your own changeset tool for that.
- It is **not** a replacement for `Flyway`, `Liquibase`, or `EF Migrations`.
Those tools manage *when* and *in what order* migrations run; DbMold
  makes each *individual* migration idempotent and safe.
- It is **not** an audit tool that logs database schema changes.
- It is **not** a database maintenance, backup or rollback tool.
- It is **not** a tester or test runner that tests other stored procedures or functions.
- It is **not** a database tuning tool, detecting and resolving performance issues.
- It is **not** a data manipulation tool handling batch or bulk insert/update/delete operations.
- It is **not** a database design tool that helps in designing tables and satisfying business requirements.
- It is **not** a sp-template engine or tool that helps in writing stored procedures, functions, views, etc.
- It is **not** a data-science, business-intelligence or data search tool.

Most of the above items are `high-level` jobs/tools/requirements.

`DbMold` is in general a `Mid-level` tool that is aimed to make low-level `T-SQL` scripting easier.

`DbMold` is not designed to be used for a specific usage. It is a handy set of helpers that can be used by
any sql server developer, anywhere for any usage or requirement.

## Target and Requirements
- SQL Server 2017 or later;
  `OPTIMIZE_FOR_SEQUENTIAL_KEY` requires 2019+.

*Note*: `DbMold` schema management helpers generally work only
on current database. No `cross-database` schema operation is supported.
Only parsing helpers such as `parse_table_name`, `parse_column_name` support temp tables.

The main reason is, supporting temp tables requires quering `sys` tables
in `tempdb`, e.g. `tempdb.sys.tables` instead of `sys.tables`.

This in turn results in duplication/redundancy of queries and writing them
twice, once for current database's `sys` objects and another time for `tempdb`
and also use a condition based on a helper's input to determine which one
should be used.

Since it is rare that schema-management helpers could be useful
for temp tables, supporting temp tables are moved out of the table
in favor of writing queries only once in all helpers.

## Installation

There are two ways to install `DbMold` on a database:

- Manual
- Through CLI

### **Manual**

`DbMold` ships with two install scripts:

- `dist/install-mold.sql` — creates the `mold` schema (descriptive name).
- `dist/install-m.sql` — creates the `m` schema (shorthand for `mold`,
  the first letter of the project name).

Both expose the same API; only the schema name differs. Pick the one
that fits your preferences:

- Use `mold` if you value readability and brand recognition.
- Use `m` if you prefer a short, memorable prefix — especially useful
  when the package is used heavily and every keystroke counts.

> In `DbMold` documentation and examples, we used the shorter `m` schema.

Run the script on your database. The helpers will be created.

> The `install` scripts are also idempotent. It doesn't matter how many times you run them.
They drop existing procedures/functions (if already existed) and create them again.

### Through CLI
You can also use the cli `dbmold` tool that prompts you a database connection, connects to it and installs the scripts onto it. Refer to [CLI reference](docs/cli-reference.md) for more information.

## Why?

Writing a single idempotent DDL statement in SQL Server is surprisingly
painful. To "just add a column", you must:

1. Check that the table exists.
2. Check that the column does not already exist.
3. If it exists, check that its type and nullability match.
4. Check the default constraint, and its name (which is auto-generated
   and different on every server).
5. Build the right `ALTER` statement.
6. Wrap everything in error handling.

`DbMold` collapses all of this into a single call:

```sql
exec m.create_column N'{
  "table": "sales.Products",
  "name": "DiscountPrice",
  "type": "int",
  "nullable": true,
  "default":  "0"
}';
```

Run it once, run it a hundred times — the result is the same, and you never
get a "the column already exists" error.

---

## Specification
### Categories
`DbMold`'s schema management helpers mainly fall into 5 categories:

| Category | Description | Example |
|----------|-------------|---------|
| **Creat/Alter:** | create/update/sync an object | `create_table`, `create_column`, `create_default`, etc. |
| **Existence Check:** | check object existence |  `table_exists`, `column_exists`, `default_exists`, etc. |
| **Getting information:** | getting information for an object |  `column_info`, `index_info`, etc. |
| **Dropping objects:** | drop an object |  `drop_table`, `drop_column`, `drop_default`, `drop_index`, etc. |
| **Parsing:** | parse a string |  `parse_table_name`, `parse_column_name`, `parse_type`, etc. |

### Target objects
schema helpers in `DbMold` work mainly on the following objects:

- `tables`
- `columns`
- `constraints`
  - `default`
  - `check`
  - `unique`
- `foreign keys`
- `primary keys`
- `indexes`
- `types`
- `sequences`

### Naming
`DbMold` follows `snake-case` in naming (procedures, functions, columns of returned tables in TVF functions, etc.).

### Source-code
`DbMold` uses `lower-case` for reserved keywords such as `select`, `from`, `create`, `alter`
instead of `SELECT`, `FROM`, `CREATE`, `ALTER`. This is just a matter of preference, does not have any effect
on the functionality of provided api. This choice had no reason but less pressing keys on keyboard (`s` requires pressing
just `s` whereas `S` requires pressing `s` and a `shift` key).

## API Reference (schema-management)

Naming of schema management procedures/functions follows a simple rule:

| Helper type     | Pattern          | Example(s)                            |
|-----------------|------------------|---------------------------------------|
| Procedure (SP)  | `verb_noun`      | `create_column`, `create_table`, `create_foreign_key` |
| Function (UDF)  | `noun_verb`      | `column_exists`, `column_default`, `table_exists` |

### Procedures
#### Create/Alter
| Name                       | Purpose                                           |
|----------------------------|---------------------------------------------------|
| `create_table`             | Creates/Updates a table's columns, primary key and filegroups. |
| `create_column`            | Creates/Updates a column (type, nullability, default, etc.). |
| `create_default`           | Creates/Updates a default constraint.              |
| `create_foreign_key`       | Creates/Updates a foreign key.                     |
| `create_index`             | Creates/Updates an index.                          |
| `create_unique_constraint` | Creates/Updates a unique constraint.               |
| `create_check_constraint`  | Creates/Updates a check constraint.                |
| `create_primary_key`       | Creates/Updates a primary key.                     |
| `create_sequence`          | Creates/Updates a sequence.                        |
| `create_type`              | Creates/Updates a user-defined alias or table type. |

#### Rename
| Name                       | Purpose                                           |
|----------------------------|---------------------------------------------------|
| `rename_column`            | Renames a column, recreating dependent computed columns and renaming related constraint/index names. |

#### Drop
| Name                       | Purpose                                           |
|----------------------------|---------------------------------------------------|
| `drop_table`               | Drops a table if it exists.                        |
| `drop_column`              | Drops a column if it exists.                       |
| `drop_default`             | Drops a column's default constraint if it exists.  |
| `drop_foreign_key`         | Drops a foreign key if it exists.                  |
| `drop_index`               | Drops an index if it exists.                        |
| `drop_unique_constraint`    | Drops a unique constraint if it exists.            |
| `drop_check_constraint`     | Drops a check constraint if it exists.             |
| `drop_primary_key`          | Drops a primary key if it exists.                  |
| `drop_sequence`             | Drops a sequence if it exists.                     |
| `drop_type`                 | Drops a user-defined type if it exists.            |

### Functions
#### Existence check
| Name                 | Returns | Purpose                            |
|----------------------|---------|------------------------------------|
| `table_exists`       | `bit`   | Does the given table (or temp table) exist? |
| `column_exists`      | `bit`   | Does the given column exist?             |
| `default_exists`     | `bit`   | Does the given column have this default? |
| `index_exists`       | `bit`   | Does the given index exist?    |
| `foreign_key_exists` | `bit`   | Does the given foreign key exist?    |
| `primary_key_exists` | `bit`   | Does the given primary key exist?    |
| `unique_constraint_exists` | `bit` | Does the given unique constraint exist? |
| `check_constraint_exists` | `bit` | Does the given check constraint exist? |
| `sequence_exists`    | `bit`   | Does the given sequence exist?              |
| `type_exists`        | `bit`   | Does the given user-defined type exist?     |
| `record_exists`      | `bit`   | Does the given record exist?    |

#### Getting information
| Name                    | Returns | Purpose                            |
|-------------------------|---------|------------------------------------|
| *`column_info`           | `table` | returns detailed information of a column (its type, nullability, length, identity, default, computed info, parent/reference column, etc.).  |
| *`column_summary`        | `table` | returns summarized information of a column. can also return summarized information of all columns of a table if receives a table name. |
| *`column_type_info`      | `table` | returns type information of a column.   |
| *`column_xml_info`       | `table` | returns xml information of a column if its type is `xml`.   |
| `index_info`            | `table` | returns definition and options of an index.      |
| `primary_key_info`      | `table` | returns definition and options of a table's primary key. |
| `sequence_info`         | `table` | returns definition and options of a sequence.    |
| `type_info`             | `table` | returns detailed information of a given type, e.g. `varchar(100)`, `int`, `decimal(10, 3)` , `time(2)`, etc..   |

* can work on all columns of a table if receives a table name.

#### Column api
| Function | Returns | Description |
|---|---|---|
| `is_nullable(@column)` | `bit` | Returns whether the column is nullable. |
| `is_identity(@column)` | `bit` | Returns whether the column is an identity column. |
| `is_sparse(@column)` | `bit` | Returns whether the column is sparse. |
| `is_computed(@column)` | `bit` | Returns whether the column is computed. |
| `is_filestream(@column)` | `bit` | Returns whether the column is filestream. |
| `is_xml(@column)` | `bit` | Returns whether the column is XML. |
| `is_persisted(@column)` | `bit` | Returns whether the computed column is persisted. |
| `is_rowguidcol(@column)` | `bit` | Returns whether the column is a rowguidcol. |
| `column_type(@column)` | `nvarchar(517)` | Returns the column type together with its size, length, scale, etc. |
| `column_typename(@column)` | `sysname` | Returns the column type name. |
| `column_collation(@column)` | `sysname` | Returns the column collation. |
| `column_desc(@column)` | `nvarchar(max)` | Returns the column description. |
| `column_default(@column)` | `nvarchar(max)` | Returns the normalized default value of the column. |
| `column_scale(@column)` | `tinyint` | Returns the column scale. |
| `column_precision(@column)` | `tinyint` | Returns the column precision. |
| `column_formula(@column)` | `nvarchar(max)` | Returns the normalized computed column definition. |
| `is_primary_key(@column)` | `bit` | Returns whether the column is part of a primary key. |
| `is_foreign_key(@column)` | `bit` | Returns whether the column is part of a foreign key. |
| `column_parent(@column)` | `nvarchar(max)` | Returns the parent column reference(s) for a foreign key column. |
| `column_default_name(@column)` | `sysname` | Returns the name of the default constraint on the column. |
| `column_fk_name(@column)` | `nvarchar(max)` | Returns the foreign key constraint name(s) on the column (child side), comma-separated. |
| `column_pk_name(@column)` | `sysname` | Returns the primary key constraint name on the column. |
| `column_max_length(@column)` | `int` | Returns the column max length in bytes (mirrors `COL_LENGTH`). |
| `column_length(@column)` | `int` | Returns the logical length for string columns (i.e. `max_length / 2`). |
| `has_user_defined_type(@column)` | `bit` | Returns whether the column uses a user-defined type. |
| `col_filter(@name, @filter)` | `table` | Filters columns of an object using a JSON filter specification. |

**Alias functions**
| Alias | Target |
|---|---|
| `col_type(@column)` | `column_type` |
| `col_typename(@column)` | `column_typename` |
| `col_collation(@column)` | `column_collation` |
| `col_desc(@column)` | `column_desc` |
| `col_def(@column)` | `column_default` |
| `col_scale(@column)` | `column_scale` |
| `col_precision(@column)` | `column_precision` |
| `col_formula(@column)` | `column_formula` |
| `is_pk(@column)` | `is_primary_key` |
| `is_fk(@column)` | `is_foreign_key` |
| `col_parent(@column)` | `column_parent` |
| `col_def_name(@column)` | `column_default_name` |
| `col_fk_name(@column)` | `column_fk_name` |
| `col_pk_name(@column)` | `column_pk_name` |
| `col_max_length(@column)` | `column_max_length` |
| `col_length(@column)` | `column_length` |
| `has_udt(@column)` | `has_user_defined_type` |

#### Table api
| Name                       | Returns | Purpose                            |
|----------------------------|---------|------------------------------------|
| `has_incoming_foreign_key` | `bit` | returns `true` if given table has at list one `incoming` foreign key, otherwise `false` |
| `has_outgoing_foreign_key` | `bit` | returns `true` if given table has at list one `outgoing` foreign key, otherwise `false` |
| `has_primary_key` | `bit` | returns `true` if given table has a `primary key`, otherwise `false` |
| `has_identity` | `bit` | returns `true` if given table has an identity column, otherwise `false` |
| `has_filestream` | `bit` | returns `true` if given table has a `filestream` column, otherwise `false` |
| `has_xml` | `bit` | returns `true` if given table has a `xml` column, otherwise `false` |
| `has_computed_columns` | `bit` | returns `true` if given table has a computed column, otherwise `false` |
| `has_sparse_columns` | `bit` | returns `true` if given table has a sparse column, otherwise `false` |
| `has_persisted_columns` | `bit` | returns `true` if given table has a persisted computed column, otherwise `false` |
| `has_column_of_type` | `bit` | returns `true` if given table has a column of given type, otherwise `false` |

#### Parsing
| Name                         | Returns | Purpose                            |
|------------------------------|---------|------------------------------------|
| `parse_type`         | `table` | Parses given type and returns its detailed information, e.g. `parse_type('decimal(10,3)')`, `parse_type('varchar(max)')`, `parse_type('datetime2(7)')`.   |
| `parse_column_name`  | `table` | returns detailed `db/schema/table/column` info for a given column (supports single column only).  |
| `parse_column_names`  | `table` | returns detailed `db/schema/table/column` info for a given column in the format `MyTable(Col1, Col2)` or `MyTable.MyCol`. |
| `parse_table_name`   | `table` | returns detailed `db/schema/table` info for a given table name. |

#### Other
| Name                         | Returns | Purpose                            |
|------------------------------|---------|------------------------------------|
| `object_id`           | `int` | returns `object_id` of an object based on separated argumentes (`@db`, `@schema`, `@name` and `@type`). |
| `column_default`           | `nvarchar(max)` | Current default of a column. |
| `quote_name`           | `$(SchemaName).object_name` | returns final `quoted` name based on given separated `db/schema/table/column` arguments. |
| `string_length`       | `int` | returns final length of a string type based on its name and max_length. for example `string_length('nvarchar', 100)` returns `50` since `nvarchar` is unocide and final length of the string will be `50`. It does reverse of what `string_max_length` performs. |
| `string_max_length`   | `int` | returns `max_length` of a string type based on its name and given length. for example  `string_max_length('nvarchar', 10)` returns `20`, since `nvarchar` is unicode. It does reverse of what `string_length` performs. |

Detailed references live in [`docs/`](docs/): [`create_table`](docs/api/mold/create_table.md),
[`create_column`](docs/api/mold/create_column.md), [`rename_column`](docs/api/mold/rename_column.md),
[`create_foreign_key`](docs/api/mold/create_foreign_key.md),
[`drop_column`](docs/api/mold/drop_column.md), [`drop_foreign_key`](docs/api/mold/drop_foreign_key.md),
[`create_sequence`](docs/api/mold/create_sequence.md), [`drop_sequence`](docs/api/mold/drop_sequence.md),
[`sequence_exists`](docs/api/mold/sequence_exists.md), [`sequence_info`](docs/api/mold/sequence_info.md),
[`create_type`](docs/api/mold/create_type.md), [`drop_type`](docs/api/mold/drop_type.md),
[`type_exists`](docs/api/mold/type_exists.md),
[`table_exists`](docs/api/mold/table_exists.md), [`column_exists`](docs/api/mold/column_exists.md).

---

## API Reference (general-purpose)

The general-purpose non-schema management helpers follow no conventions in their naming but `snake-case`.

| Name                       | Returns | Purpose                                           |
|----------------------------|---------|------------------------------------------|
| `base64_to_varbinary` | `varbinary(max)` | converts given `based64` string into byte array |
| `hex_to_varbinary` | `bit` | converts given `hex` string into byte array |
| `is_decimal` | `bit` | returns `true` if given argument contains a decimal number, otherwise `false` |
| `is_zero` | `bit` | returns `true` if given argument contains zero number (either  as integer or decimal), otherwise `false` |
| `is_empty` | `bit` | returns `true` if given argument if `null`, zero-length string or whitespace only string, otherwise `false` |
| `is_integer` | `bit` | returns `true` if given argument contains an `integer` number, otherwise `false` |
| `is_null_or_empty` | `bit` | returns `true` if given argument if `null` or zero-length string, otherwise `false` |
| `is_null_or_whitespace` | `bit` | returns `true` if given argument if `null`, zero-length string or whitespace only string, otherwise `false` (same as `is_empty`) |
| `is_whitespace` | `bit` | returns `true` if given value consists of only whitesapce characters, otherwise `false` |
| `json_array_equals` | `bit` | returns `true` if the two json array strings are equal, otherwise `false` |
| `json_object_equals` | `bit` | returns `true` if the two json object strings are equal, otherwise `false` |
| `json_equals` | `bit` | returns `true` if the two json values are equal, otherwise `false` |
| `list_equals` | `bit` | returns `true` the two comma-separated list of items are equal, otherwise `false` |
| `pad_left` | `nvarchar(max)` | pads more characters to the left side of a string value if its length is less than given size |
| `pad_right` | `nvarchar(max)` | pads more characters to the right side of a string value if its length is less than given size |
| `pagination_info` | `table` | based on a `page`, `page_size`, `record_count` value, validates the arguments and returns back a table containing information useful for pagination, including `page_count`, `from_row`, `to_row` |
| `quote` | `nvarchar(max)` | encloses a string with quotation characters if required |
| `shift_left` | `bigint` | shifts given integer value by given number of bits to left |
| `shift_right` | `bigint` | shifts given integer value by given number of bits to right |
| `string_compare` | `smallint` | compares two strings in either `case-insensitive` or `case-sensitive` way (based on the requested casing) and returns `1`, `0` or `-1` based on the result. |
| `string_equals` | `bit` | checks equality of two strings in either `case-sensitive` or `case-insaensitive` way (based on waht requested) |
| `trim_both` | `nvarchar(max)` | trimms all characters from both sides of a string |
| `trim_invisible_characters` | `nvarchar(max)` | trimms invisible characters in a string |
| `trim_left` | `nvarchar(max)` | trimms given characters from the left side of a string|
| `trim_right` | `nvarchar(max)` | trimms given characters from the right side of a string |
| `trim_trailing_zeros` | `nvarchar(max)` | trimms traling zeros from the right side of  a string |
| `trim_whitespace` | `nvarchar(max)` | trims all whitespace characters from both sides of a string (trimms any types of whitespace characters, unicode, non-unicode, compared to SQL Server's own `trim` function that only supports non-unicode characters getting trimmed ) |
| `varbinary_to_base64` | `nvarchar(max)` | converts a byte array (`varbinary`) to base64 string |
| `varbinary_to_hex` | `nvarchar(max)` | converts a byte array (`varbinary`) to hex string |

## Testing
`DbMold` uses [sql-server-test-runner](https://www.npmjs.com/package/sql-server-test-runner) for unit testing its
procedures/functions. Each object has a
matching `tests/**/*.test.sql` and test procedures live in the `sstr` schema.

```bash
npm run build      # regenerate dist/ from src/
npm run test:m     # run tests against schema `m`
npm run test:mold  # run tests against schema `mold`
```

`npm run test:*` first regenerates `dist/` (via a `pretest` hook), then runs the
suite through `sstr` against a local SQL Server. Requirements:

- `sqlcmd` on `PATH` (the [SQL Server command-line tools](https://learn.microsoft.com/sql/tools/sqlcmd)).
- A running local SQL Server instance (connection details are in
  `sstr.config.m.json` / `sstr.config.mold.json`).

To run a single test file, toggle it in [`tests/sstr.json`](tests/sstr.json)
(`"skip": false`). You can also invoke the runner directly:

```bash
sstr run -c sstr.config.m.json
```

---

## Examples

### Add/Update a column to a table

```sql
exec m.create_column N'{
  "table": "sales.Products",
  "name": "DiscountPrice",
  "type": "int?",
  "default": "0"
}';
```

You don't need to specify all props. For instance, there is a `nullable` prop that defaults to `false` (`NOT NULL`). Passing `true` means the column is nullable. However, when the `type` prop ends in `?`, has the same meaning. Also, an omitted `default` prop means column's `default` should be left untouched if column already exists.

> See [`create_column`](docs/api/mold/create_column.md) for the full specification:

### Create a table

```sql
exec m.create_table N'{
  "name": "sales.Docs",
  "columns": [
    { "name": "Id", "type": "int", "identity": { "seed": 1, "increment": 1 } },
    { "name": "Body", "type": "nvarchar(max)?" }
  ],
  "primaryKey": "Id"
}';
```

> See [`create_table`](docs/api/mold/create_table.md) for the full specification.

### Create a foreign key

```sql
exec m.create_foreign_key N'{
  "child": "sales.OrderDetails.OrderId",
  "parent": "sales.Orders.Id",
  "onDelete": "cascade",
  "onUpdate": "cascade"
}';
```

### Check existence

```sql
IF m.table_exists('sales.Products') = 1
    print 'Table exists.';

IF m.column_exists('sales.Products.IsShipped') = 1
    print 'Column exists.';
```

### Drop

```sql
exec m.drop_column N'{ "name": "sales.Products.IsShipped" }';
exec m.drop_table '#tmp1';
```

---

## Contributing

Issues and pull requests are welcome. Please:

- Keep the API small and focused.
- Add tests for any new behavior.
- Follow the naming rule, source-code convention.
- Keep the code T-SQL-only.

---

## License

MIT — see [LICENSE](LICENSE).

