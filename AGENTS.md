# DbMold — Agent Orchestration (for AI Agents)

You are an agent working on DbMold. To keep token usage low, delegate
self-contained work to sub-agents instead of doing it inline. Sub-agents run in
their own context, so their file reads do **not** bloat this session.

## When to delegate

Delegate when the task is self-contained with a clear, reviewable deliverable:

- implement one object (a `create_X`, `X_info`, `drop_X`, `X_exists`) + its helpers,
- write tests for an object that already exists,
- write docs for an object that already exists.

Do **not** delegate while a contract is being negotiated — settle the JSON spec
inline first (that discussion is short), then hand off.

## Delegation rules

- One sub-agent = one object (or one pair). Do not give one agent unrelated objects.
- Sub-agents do **not** share your context. Always pass: the `skills/dbmold-contribution/SKILL.md` path,
  the exact contract, and the closest analog file(s).
- Review the result yourself; verify `install-order.txt` ordering and
  `tests/sstr.json` flags. Do not re-do the sub-agent's work.

## Prompt template — implement a procedure / pair

```
You are adding to DbMold (D:\source\DbMold), a T-SQL idempotent
schema-molding library for SQL Server 2017+.

Read ONLY these files first:
- skills/dbmold-contribution/SKILL.md   (conventions + recipe)

Task: implement <OBJECT(S)> following skills/dbmold-contribution/SKILL.md exactly.

Contract: <paste the agreed JSON spec here>.

Deliverables:
1. src/... files (header comment: spec, result row, behavior, error states, examples, dependencies).
2. install-order.txt entries (dependency order).
3. tests/**/<object>.test.sql (sstr; every test asserts).
4. tests/sstr.json entry with "skip": false.
5. docs/api/mold/<object>.md page.
6. README API-table row(s).

Rules:
- run `npm run build` to build a fresh install script.
- run `sstr run -c sstr.config.m.json` for unit testing.
- evaluate `sstr run` output to see if any tests fail.
- try to fix failed unit tests and make them pass.
- do NOT read unrelated files;
- use grep + targeted read;
- use targeted edit not full-file rewrite;
- final message = bullet list of files changed, ≤ 15 lines.
```

## Prompt template — write tests for an existing object

```
You are adding sstr tests to DbMold (D:\source\DbMold).

Read ONLY:
- skills/dbmold-contribution/SKILL.md          (test rules)
- tests/mold/procedures/drop_unique_constraint.test.sql  (test style + Assert patterns)
- tests/mold/functions/index_info.test.sql  (test style + Assert patterns)
- tests/mold/functions/unique_constraint_exists.test.sql  (test style + Assert patterns)
- src/mold/procedures/<OBJECT>.sql             (the object under test)

Task: write tests/mold/procedures/<OBJECT>.test.sql or tests/mold/functions/<OBJECT>.test.sql covering create/alter/no-change/
dry-run, idempotency, validation errors, and any force/edge flags.

Rules: every test asserts; Assert.MaxEquals for nvarchar(max); add a
tests/sstr.json entry with "skip": false; run sstr for unit testing;
evaluate output of sstr run to check any tests fail; fix failed tests by
fixing unit tests (if error results from them) or the created sp/udf helpers;
final message ≤ 10 lines.
```

## Prompt template — write docs for an existing object

```
You are writing docs for DbMold (D:\source\DbMold).

Read ONLY:
- docs/api/mold/create_index.md          (format to mirror)
- docs/api/mold/drop_index.md            (drop-page format)
- src/mold/procedures/<OBJECT>.sql       (header comment is the source of truth)

Task: write docs/api/mold/<OBJECT>.md — signature, spec table, behavior, examples,
idempotency, related links. Stay factual to the header comment. Final message ≤ 5 lines.
```

## Writing unit tests
- There should be an equivalent tests/mold/*/*.test.sql test file for
each src/mold/*/*.sql file.
- Each test file, contains a setup/teardown pair sprocs.
- Each test file contains one or more unit test procedures in `sstr` schema.
- All assertion procedures are described in docs/assertions.md.
- Use assertion procedures explained in docs/assertions.md for asserting in unit tests.
- Use `Max` version of assertions to work pass varchar(max), nvarchar(max) variable to assertion procedures.
e.g., use Assert.MaxEquals for nvarchar(max);
- Do not pass expressions to assertion procedures. declare local variables first, set expressions into them and pass variables to assertion procedures.

## After delegation

1. Read the diff.
2. Verify `install-order.txt` ordering.
3. Verify `tests/sstr.json` flags.

## Cost rules

- One feature per session.
- Give the complete contract in one message, then "go".
- Ask sub-agents for terse output.
- Review output; never re-do the work inline.

## source-code formatting rules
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