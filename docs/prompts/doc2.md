I will give you a pair of files: a markdown doc (.md) and a SQL stored procedure (.sql). Compare them and report only the parts that require change — do not explain parts that are correct.

Rules:
- Target: SQL Server 2017+.
- Do not generate full code; give only the changed/new lines.
- Lower-case T-SQL; camelCase for names (variables, sprocs, udfs); underscore prefix for internal sprocs/udfs.
- In .sql header comments: use $(SchemaName) (not m) for schema; wrap JSON spec and examples in multi-line /* ... */ (not --), with no ==== separator lines; keep inline -- comments after JSON properties; Examples use $(SchemaName).
- Alias sprocs/udfs get a header comment with: header, a single note "Thin wrapper; all behavior and errors are those of $(SchemaName).<target>.", and one example.
- .md parts to check: title, description, signature (input/output), specification, behavior, convergence, errors, examples.
- .md must not include $(SchemaName); use m for schema in examples.
- Do not forget closing fences in .md content.
- Required comment sections in main sproc/udf: header (name), short description (≤3 lines), signature, input params + description, result/output, JSON spec structure, notes, raises, depends on, examples.
- For .md: ensure an Errors section exists if the SQL throws; ensure Convergence section (not "Idempotency"); ensure behavior/validation/convergence notes match the SQL; fix any encoding corruption.
- If .md file not uploaded, generate a full .md doc content in pure markdown format, suitable for being copy-pasted.

Report only discrepancies that need change.