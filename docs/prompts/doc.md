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
- no need to discuss/explain/describe. just do the task.
- use multi-line comment /* ... */ instead of single line --
  for json spec and examles in comment lines on top of sproc/udfs,
  so that, the user can copy/paste them easier.
- target database is SQL Server 2017+.
- do not generate full code. just give me the changed/new line(s).
- do not forget closing fences in .md content.
- do not include $(SchemaName) in .md doc
- use lower-case for T-SQL codes.
- use camcel-case for naming variables, sprocs, udfs, etc.
- use underscore as prefix for internal sprocs/udfs.

