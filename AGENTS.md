# DbMold — Agent Orchestration (for AI Agents)

You are an agent working on DbMold. To keep token usage low, delegate
self-contained work to sub-agents instead of doing it inline. Sub-agents run in
their own context, so their file reads do **not** bloat this session.

## When to delegate

Delegate when the task is self-contained with a clear, reviewable deliverable:

- implement one object (or a `create_X` / `drop_X` pair) + its helpers,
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
You are adding to DbMold (C:\source\DbMold), a T-SQL idempotent
schema-molding library for SQL Server 2019+.

Read ONLY these files first:
- skills/dbmold-contribution/SKILL.md                                   (conventions + recipe)
- src/procedures/create_index.sql             (gold-standard "create" pattern)
- src/procedures/drop_index.sql               (gold-standard "drop" pattern)
- src/functions/index_info.sql                (introspection getter pattern)

Task: implement <OBJECT(S)> following skills/dbmold-contribution/SKILL.md exactly.

Contract: <paste the agreed JSON spec here>.

Deliverables:
1. src/... files (header comment: spec, result row, behavior, error states).
2. install-order.txt entries (dependency order).
3. tests/**/<object>.test.sql (sstr; every test asserts).
4. tests/sstr.json entry with "skip": false.
5. docs/<object>.md page.
6. README API-table row(s).

Rules: do NOT run npm build or sstr; do NOT read unrelated files; use grep +
targeted read; use targeted edit not full-file rewrite; use Assert.MaxEquals for
nvarchar(max); final message = bullet list of files changed, ≤ 15 lines.
```

## Prompt template — write tests for an existing object

```
You are adding sstr tests to DbMold (C:\source\DbMold).

Read ONLY:
- skills/dbmold-contribution/SKILL.md                             (test rules)
- tests/procedures/drop_index.test.sql  (test style + Assert patterns)
- src/procedures/<OBJECT>.sql           (the object under test)

Task: write tests/procedures/<OBJECT>.test.sql covering create/alter/no-change/
dry-run, idempotency, validation errors, and any force/edge flags.

Rules: every test asserts; Assert.MaxEquals for nvarchar(max); add a
tests/sstr.json entry with "skip": false; do NOT run sstr; final message ≤ 10 lines.
```

## Prompt template — write docs for an existing object

```
You are writing docs for DbMold (C:\source\DbMold).

Read ONLY:
- docs/create_index.md              (format to mirror)
- docs/drop_index.md                (drop-page format)
- src/procedures/<OBJECT>.sql       (header comment is the source of truth)

Task: write docs/<OBJECT>.md — signature, spec table, behavior, examples,
idempotency, related links. Stay factual to the header comment. Final message ≤ 5 lines.
```

## After delegation

1. Read the diff.
2. Verify `install-order.txt` ordering.
3. Verify `tests/sstr.json` flags.
4. Run `npm run build` and `npm run test:*`.

## Cost rules

- One feature per session.
- Give the complete contract in one message, then "go".
- Ask sub-agents for terse output.
- Review output; never re-do the work inline.
