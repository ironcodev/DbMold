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
| **Truncating data:** | empty a table | `truncate_table`, etc. |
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

## API Reference

The API is split into two reference pages:

- [Schema management API](docs/api/schema-management.md) — idempotent DDL helpers for tables, columns, constraints, indexes, sequences, types, and schema introspection.
- [General-purpose API](docs/api/general-purpose.md) — utility functions/procedures for strings, JSON, numbers, encoding, and other common tasks.

Notes:

- Internal helpers (names starting with `_`) are not part of the public API and are not listed.
- Each API has its own documentation page under [`docs/api/`](docs/api/) with usage details and examples.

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

## Contributing

Issues and pull requests are welcome. Please:

- Keep the API small and focused.
- Add tests for any new behavior.
- Follow the naming rule, source-code convention.
- Keep the code T-SQL-only.

---

## License

MIT — see [LICENSE](LICENSE).

