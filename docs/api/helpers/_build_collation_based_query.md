# `_build_collation_based_query`

Builds and executes a batch of calls to a query-builder function, one per
configured comparison collation, accumulating each result into an output
`@query` string.

---

## Signature

```sql
create or alter procedure m._build_collation_based_query
    @fn_query_builder sysname,
    @query            nvarchar(max) out
```

| Parameter          | Type            | Description                                                              |
|--------------------|-----------------|--------------------------------------------------------------------------|
| `@fn_query_builder`| `sysname`       | Name of the query-builder function/object called once per collation.     |
| `@query`           | `nvarchar(max) out` | Output variable that receives the accumulated query text.            |

**Returns:** no result set. `@query` is updated by calling `@fn_query_builder`
for each collation and concatenating its result.

---

## Specification

The collation list is read from configuration key `compare-collations` via
`m.get_config('compare-collations')` (a comma-separated string). Each entry is
`string_split` on `,` and trimmed.

---

## Behavior

- If `@fn_query_builder` is `null`, empty, or whitespace (`len(...) = 0`), the
  procedure returns immediately without assigning `@query`.
- If `object_id(@fn_query_builder)` is `null` (object not found in the current
  database), the procedure does nothing.
- Calls `m.get_config('compare-collations')` into `@collations nvarchar(1000)`.
- If the configuration value is `null` or whitespace, the procedure does
  nothing.
- Otherwise it generates one generated statement per split, trimmed collation
  value:

  ```sql
  set @query = isnull(@query, N'') + <@fn_query_builder>('<collation>');
  ```

  with statements separated by a newline (`char(10)`).
- Executes the generated batch with:

  ```sql
  exec sp_executesql @query_builder, N'@query nvarchar(max) out', @query out
  ```

  so `@query` is passed through and updated by the generated statements.
- If the generated batch is empty/whitespace, `sp_executesql` is not called.

---

## Side effects

- Reads configuration via `m.get_config`.
- Executes dynamically generated T-SQL via `sp_executesql`.
- Calls `@fn_query_builder` once per configured collation.
- Modifies the `@query` output parameter.

---

## Convergence

Does not modify schema objects. Depends on external state read at call time
(`compare-collations` configuration, `@fn_query_builder` existence, and any
side effects of the builder function). Repeated calls with the same state
produce the same `@query` behavior; callers commonly reset `@query` (or rely on
`isnull(@query, N'')` for the first append).

---

## Errors

- Does not call `throw`.
- Errors raised by `m.get_config`, `sp_executesql`, the generated batch, or the
  invoked `@fn_query_builder` propagate to the caller.
- `@fn_query_builder` and collation values are interpolated into dynamic SQL as
  written; invalid identifiers or malformed values can produce T-SQL errors at
  execution time.

---

## Examples

```sql
declare @query nvarchar(max);

exec m._build_collation_based_query
    @fn_query_builder = N'dbo.build_column_expr',
    @query = @query output;

select @query;
```

---

## Related

- [`printl`](printl.md) - print a long string in chunks
- [`get_config`](../mold/functions/config/get_config.md) - read a DbMold
  configuration value
