# Task
I will give you a pair of files: a markdown doc (.md) and a SQL stored procedure or udf (.sql).
- check the comment on top the sproc and give me any require changes needed.
- check the .md file and give me any require changes needed.

# Rules:
- no need to discuss, explain, describe code or markdown issues. be short and concise.
- do not explain parts in .sql sproc/udf that are correct or ok and do not require any change.
- do not report or explain debugging, tracing, analysis, assessing code regarding bugs or issues (if any).
- target database is SQL Server 2017+.
- do not generate full code; generate only the changed/new/removing lines.
- use Lower-case for T-SQL; use camelCase for names (variables, sprocs, udfs);
- underscore prefix for internal sprocs/udfs.
- In .sql header comments: use $(SchemaName) for schema; 
- wrap comment on top of sproc/udf in multi-line /* ... */ (not single line comment --).
- Alias sprocs/udfs get a header comment with: header, a single note "Thin wrapper; all behavior and errors are those of $(SchemaName).<target>.", and one example.
- do not remove single line comments (--) after @json props.
- comment section structure in main sproc/udf:
    - header (name)
    - short description (≤3 lines)
    - Input params + description
    - Result/output
    - JSON spec structure
    - Notes
    - Raises
    - Examples
    - Depends on
- .md file sections: title, description, signature (input/output), specification, behavior, convergence, errors, examples, related.
- .md file must not include $(SchemaName); use m for schema in examples.
- when generating markdown, do not forget closing fences.
- For .md: ensure an Errors section exists if the SQL throws; ensure Convergence section (not "Idempotency"); ensure behavior/validation/convergence notes match the SQL; fix any encoding corruption.
- If .md file not uploaded, generate a full .md doc content in pure markdown format, suitable for being copy-pasted.

# Structure of a sproc/udf comment descriptor
```sql
/*=============================================
  $(SchemaName).{name}
  =============================================

  {description}

  Input (@spec nvarchar(max)):
    {
      "prop1":   example,    -- description
      "prop2":   example,    -- description
    }

  Result: one row (status, detail).
    status  'DROPPED' | 'NO CHANGE' | 'DRY RUN'
    detail  human summary, or the SQL for a dry run.

  Notes:
    - note 1
    - note 2
    - ...

  Raises:
    50000  description
    50001  description
    ...

Examples:
    exec $(SchemaName).{name} @spec = N'{
      ...
    }';

    exec $(SchemaName).{name} @spec = N'{
      ...
    }';

Depends on:
    $(SchemaName).{dependency1}
    $(SchemaName).{dependency2}
    ...
============================================= */
```
