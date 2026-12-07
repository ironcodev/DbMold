---
name: dbmold-contribution
description: Use when adding or modifying DbMold objects (schema-management procedures/functions or pure helpers). Contains conventions, naming, safety rules, the exact contribution recipe, and test rules.
---

# DbMold — Skill (for AI Agents)

You are contributing to **DbMold**: an idempotent, forward-only, dependency-free
T-SQL schema-molding library for SQL Server 2017+. Follow these rules exactly.
Do **not** re-read the whole repo — this file plus the nearest analog object is
sufficient context.

## Target/Supported database
- DbMold targets SQL Server 2017+ database.

## Single Database, Not Corss-Database
- Almost all sp/udf helpers in DbMold work just on current database. Cross-database operation is not supported.

## Make use of project's api
- Make use of existing sp/udf helpers in the project in src/helpers or src/mold
in developing other/new helpers.

## Database Schema Design & Migration Concepts
### Idempotent DDL design
— understanding why every procedure must be a safe no-op when the target matches.

### Declarative vs. imperative schema management
— `DbMold` sits between raw DDL and full migration engines (`Flyway`/`Liquibase`/`EF`); knowing the boundary is important so scope stays small.

### Foreign key modeling
— parent/child column pairs, composite keys (potential future feature), delete/update rules (cascade, set null, no action).

## Invariants (never violate)

- Pure T-SQL only. No CLR, no external tools, no assemblies.
- use lowercase for T-SQL reserved words.
- use snake-case in naming.
- Every mutating procedure is **idempotent**: re-running is a no-op when the
  target already matches the spec.
- Dynamic SQL only for DDL, and every identifier is `QUOTENAME`d before it is
  concatenated; execute via `sp_executesql`.
- use SQL Server's system procedures/functions/dmv if needed.
- use dynamic SQL for features in later versions of SQL Server, such as
optimize_for_sequential_key that is only available in SQL Server 2019+.
if target is a function not a procedure and dynamic sql is not possible,
make the whole function creation using a dynamic sql, .e.g. as in src/mold/functions/index_info.sql.
- create internal helpers if target's source-code gets too long.
- start name of internal helpers with underscore such as _index_column_info.
- suggest new general-purpose helpers if possible. put general-purpose helpers
in src/helpers/functions, src/helpers/procedures.
- add every new function/procedure i\to src/install-order.txt, pay attention to
dependency (a dependent object should be mentioned after its dependency).
- validate @spec json parameters using _validate_json_spec procedure.
example:

```sql
  create or alter procedure $(SchemaName).do_something(@spec nvarchar(max))
  as
  begin
    set nocount on

    declare @vjr int, @_spec nvarchar(max)

    exec @vjr = $(SchemaName)._validate_json_spec N'do_something', 'object', @spec, @_spec

    if @vjr = 0
      return;

    -- from this section onward, work with @_spec instead of @spec
    ...
  end
```

## Two object categories (place files correctly)

1. **Schema-management** — `src/mold/functions/` and `src/mold/procedures/`.
   Reasons about database objects and idempotency. This category is **finite**:
   tables, columns, primary keys, foreign keys, unique constraints, check
   constraints, defaults, indexes, views, sequences, types, triggers, schemas,
   synonyms. Do not invent new categories.
2. **Pure helpers** — `src/helpers/`. General-purpose; operate on inputs,
   tables, and rows; **no schema side effects**. Open-ended; extend freely.

## Naming (must match)

| Kind | Pattern | Example |
|---|---|---|
| Procedure (mutating) | `verb_noun` | `create_column`, `drop_index` |
| Predicate (UDF → bit) | `noun_verb` | `table_exists`, `index_exists` |
| Getter (UDF) | `*_info` / `*_default` / `*_type` / `*_api` | `column_info`, `index_info` |
| Internal helper | leading `_` | `_normalize_default`, `_index_column_info` |

## API contract

- **Procedures**: one `@spec nvarchar(max)` JSON parameter; return exactly one
  `(status, detail)` row. `status` ∈ `CREATED|ALTERED|NO CHANGE|DRY RUN`
  (drops: `DROPPED|NO CHANGE|DRY RUN`). Accept `dryRun:false`, `timeout:10000`.
  Raise errors with `throw` (no result row on error).
- **Functions**: positional parameters, **never** `@spec`. Predicates return
  `bit`; getters return a table or scalar. Functions **cannot throw** — return
  a `bit` validity column instead and let the calling procedure raise.

## Convergence pattern

Look up by the **stable identity** (name / column), then compare the **mutable
attributes** (definition), then decide. Do **not** filter the lookup by mutable
attributes. Example: `create_index` looks the index up **by name only**, then
compares key columns / include / unique / filter / options and rebuilds with
`WITH (DROP_EXISTING = ON)` when they differ.

## Index key-column contract

A `columns` entry is a **plain name** (ascending) or an object
`{"name":"...","sort":"asc"|"desc"}`. There is **no** trailing `" ASC"`/`" DESC"`.
Parse **only** via `_index_column_info` (returns `name`, `sort_order`,
`sort_order_valid`). Procedures `throw` when `sort_order_valid = 0`; TVFs stay
lenient.

## Safety rules (must follow)

- App-lock + transaction-or-savepoint (`sp_getapplock`, `save transaction`).
- `drop index if exists … on …` for idempotent drops.
- Data checks before destructive ALTERs (see `create_column`).
- Dependency gates before altering (see `column_dependencies`,
  `table_dependencies`).
- `forceDrop:true` → drop a PK/unique-constraint backing index via
  `alter table … drop constraint`.
- `quotename` every identifier.

## Reserved error states

`50000` invalid spec · `50001` target table missing · `50003` app-lock timeout ·
`50010` dependency/constraint block · `50011` clustered index already exists ·
`50020` caller transaction not committable.

## File layout (never edit `dist/`)

| Path | Purpose |
|---|---|
| `src/**/*.sql` | one object per file, `$(SchemaName)` placeholder |
| `src/install-order.txt` | dependency order: helpers → functions → procedures |
| `dist/` | generated by `build.js`; never edit |
| `tests/mold/**/*.test.sql` | sstr run -c sstr.config.m.json |
| `docs/mold/**/*.md` | one page per public object |
| `docs/helpers/**/*.md` | one page per public object |
| `tests/sstr.json` | `skip` flag per test file |

## Recipe (exact, in order)

1. Confirm the contract (JSON spec / params) before writing code.
2. Write the `src/mold` file; header comment = spec, result row, behavior, error states, examples, dependencies.
3. Add it to `install-order.txt` in dependency order.
4. Write `tests/mold/**/<object>.test.sql`: `dbo.*_setup` / `dbo.*_teardown` helpers,
   test procs in the `sstr` schema.
5. Add a `tests/sstr.json` entry: `"skip": false` for new; `"skip": true` for
   already-passed.
6. Write `docs/api/mold/**/<object>.md`.
7. Add a README API-table row.
8. Do **not** run build or tests — the maintainer runs them.

## Writing unit tests
- There should be an equivalent tests/mold/*/*.test.sql test file for
each src/mold/*/*.sql file.
- Each test file, contains a setup/teardown pair sprocs.
- Each test file contains one or more unit test procedures in `sstr` schema.
- All assertion procedures are described in docs/assertions.md.
- Use assertion procedures explained in docs/assertions.md for asserting in unit tests.
- Use `Max` version of assertions to pass `varchar(max)`, `nvarchar(max)` variables to assertion procedures. e.g., use `Assert.MaxEquals` for `nvarchar(max)`;
- Do not pass expressions to assertion procedures. declare local variables first, set expressions into them and pass variables to assertion procedures.
- Every test MUST assert at least once.
- Assert side effects (catalog state); avoid capturing the result row.
- Error paths: use `Assert.Raises` and a *_internal sp. Explanation can be found at docs/assertions.md.

## Efficiency rules (self-enforced)

- `grep` + targeted `read` (offset/limit); no full-file reads or re-reads.
- `edit` over full-file `write`.
- Terse: do the work + a ≤3-line summary.

## Objects' naming default contract
- **primary keys**: PK_{table}, e.g. PK_Users
- **foreign keys**: FK_{child-table}_{fk-col}_{parent-table};
examples: FK_OrderDetails_OrderId_Orders;
  - FK_SaleDocs_Creator_Users
  - FK_SaleDocs_Modifier_Users
  - FK_SaleDocs_Remover_Users
- **indexes**: {suffix}_{type?}_{table}_{col1}_{col2}_{...};
  suffix:
  - IX: non-unique non-clustered indexes
  - UX or UQ: unique indexes
  - CX or CLIX: clustered indexes (when not the PK)
  - PK: primary key indexes
  examples:
  - IX_OrderDetails_OrderId
  - IX_UserRole_Audit_UserId_RoleId
  - UX_Products_Code
  - IX_clustered_Products_code
  - CX_Products_code
- **default constraints**: DF_{table}_{column}; e.g. DF_Products_InStock

## JavaScript / TypeScript (CLI)
The `dbmold` CLI is `Node-based` (`npx dbmold`).

### Node.js CLI development
— argument parsing (-c/--config, -e/--env, -v, -?), exit codes, --help output, npx packaging.

### Config file handling
— loading `dbmold.config.json`, recursive merge of <base>.<env>.json over the base (arrays and scalars replaced), env resolution order (`--env` → `DBMOLD_ENV` → none).

### Process spawning
— invoking `sqlcmd` from `Node` (`child_process.spawn`), passing credentials safely (avoiding secrets in `argv` where possible; note `sqlcmd` limitations), handling `PATH` lookup and missing-sqlcmd errors.

### Interactive prompts
— prompting for connection details when no config file is present (but not when -c is given — that must fail hard).

### Cross-platform behavior
— Windows vs. macOS/Linux path handling, sqlcmd availability.

## Build & Distribution
### Build pipeline
— generating dist/install-mold.sql and dist/install-m.sql (e.g., npm run build), ensuring dist/ ships with the npm package.

### npm packaging
— files field, bin entry for dbmold, versioning, npx compatibility, pre-built dist/ in the tarball.

### SQL script assembly
— deterministic ordering of procedures/functions, idempotent install scripts (create or alter or if not exists), schema creation (mold/m).

### Dual-schema generation
— same API emitted under two schema names without code duplication (template substitution or a single source rendered twice).

## source-code formatting/indentation rules
1. Use `snake-case` for naming.
2. Use `lowercase` for T-SQL reserved words.
3. use `inner join` instead of `join`
4. put each join in one line.
5. make joins vertically aligned.
6. make first table after `from` clause vertically aligned with next table in next line that uses `inner join`, `left join` etc.
7. make second word of `inner join`, `left join` vertically aligned.
8. indent `inner join`, `left join` one tab after `from` clause. 
9. prefer single letter alias for tables, sub-queries or at most, 3 letters alias (use first letter of words as an acronym for a multi-part table name).
10. do not use `as` when using an alias for tables or columns or sub-queries.
11. make table names and their alias in joins vertically aligned.
12. make `on` part vertically aligned.
13. put `on` clauses for multi-column joins in multiple rows, but indent the rest and/or parts so that the rest on parts be almost vertically aligned with the first on.
14. make alias columns vertically aligned if possible.
15. make last comma at the end of the lines vertically aligned if possible.

### Alias examples

| table | alias |
|-------|-------|
| sys.objects | o |
| sys.tables | t |
| sys.columns | c |
| sys.schemas | s, sch |
| sys.types | t, ty |
| sys.xml_schema_collections | xsc |
| sys.default_constraints | dc |
| sys.computed_columns | cc |
| sys.extended_properties | ep |
| sys.index_columns | ic |
| sys.indexes | i |
| sys.foreign_key_columns | fkc |
| sys.foreign_keys | fk |

Example:
```sql
select
    c.name      column_name ,
    c.column_id column_id   ,
    t.name      type_name   ,
    s.name      schema_name
from          sys.columns c
  inner join  sys.types   t   on  t.user_type_id = c.user_type_id
  inner join sys.objects  o   on  o.object_id = c.object_id
  inner join sys.schemas  s   on  s.schema_id = o.schema_id;
```