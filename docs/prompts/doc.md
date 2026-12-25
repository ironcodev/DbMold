# tasks
- task 1: check comment section of top of the sp/udf (.sql file) to see if it correctly matches what the sp/udf does. modify the comment section if needed.
- task 2: check doc file (.md file) to see if it matches with the .sql sp/udf. modify doc file if needed.
- task 3: check sp/udf (.sql file) to see if it works correctly. modify the source if needed. generate modified lines only.

do not need to explain about parts that require no change.
only report those parts that require change.

# comment section parts
- header: sp/udf name
- short general description (no more than 3 lines)
- sp/udf signature
- input parameters + description
- result/output
- json spec structure
- notes
- raises
- depends on
- examples

# comment section parts of alias sproc/udf
- header
- single note as: Thin wrapper; all behavior and errors are those of $(SchemaName)....
- one example

# .md doc file parts
- title
- description
- signature (input/output parameters)
- specification
- behavior
- convergence
- errors
- examples

# rules:
- no need to discuss/explain/describe code. just do the task.
- assume that target database is SQL Server 2017+.
- do not write or discuss with me your analysis, debuging,
tacing, logic assessing, troubleshooting process. do not speek about what is right and correct.
- report bugs if and only if you find a bug and you cannot directly present its fix and you do require
my confirmation. otherwise, just produce source code lines to fix the bug or issue (no ned to full rewrite the entire code).
- use multi-line comment /* ... */ instead of single line --
  for json spec and examles in comment lines on top of sproc/udfs,
  so that, the user can copy/paste them easier.
- do not generate full code. just write the changed/new/deleted line(s).
- do not forget closing fences in .md content.
- do not include $(SchemaName) in .md doc
- use lower-case for T-SQL codes.
- use camcel-case for naming variables, sprocs, udfs, etc.
- use underscore as prefix for internal sprocs/udfs.
- do not remove comments after @json props even when using multi-line comments.
- do not add long lines containing equal signs like below

=============================================

- in main udf/sp, for Examples and Input (@spec ...), do not add equal signs after starting and ending comment marker.
use this:

```sql
/*
...
*/
```

instead of this

```sql
/* =============================================
   ...
   ============================================= */
```

- use $(SchemaName) instead of m for schema in comment section in .sql file.
