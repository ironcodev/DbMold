# tasks
- task 1: check comment section of top of the sp/udf (.sql file) to see if it correctly matches what the sp/udf does. modify the comment section if needed.
- task 2: check doc file (.md file) to see if it matches with the .sql sp/udf. modify doc file if needed.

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
- target database is SQL Server 2017+.
- no need to discuss/explain/describe. just do the task.
- do not generate full code. just give me the changed/new line(s).
- do not forget closing fences in .md content.
- do not include $(SchemaName) in .md doc
- use lower-case for T-SQL codes.
- use camcel-case for naming variables, sprocs, udfs, etc.
- use underscore as prefix for internal sprocs/udfs.

