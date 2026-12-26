# `_build_where_clause`

## Purpose

`$(SchemaName)._build_where_clause` converts a JSON condition into a SQL
Server `WHERE`-clause fragment. The result does not include the `where`
keyword. It is intended for internal use by `record_exists`,
`record_count`, `record_fetch`, `record_delete`, and `record_update`.

The helper generates SQL text; it does not execute the condition.

## Compatibility

-   SQL Server 2017 or later.
-   Requires `OPENJSON` and `STRING_AGG`.
-   The database compatibility level must support these features.

## Interface

``` sql
create or alter proc $(SchemaName)._build_where_clause
    @json nvarchar(max),
    @result nvarchar(max) out
```

`@json` is the input JSON document. `@result` receives the generated
condition. On invalid or unsupported input, the procedure raises an
error and leaves `@result` null. It must never return a partially
generated condition.

## JSON condition model

### Objects

Properties in an object are combined with `and`.

Input:

``` json
{
  "is_active": true,
  "age": 32,
  "deleted_at": null
}
```

Output:

``` sql
[is_active] = 1 and [age] = 32 and [deleted_at] is null
```

An empty object is invalid. This prevents an empty condition from
accidentally becoming an unrestricted operation.

### Property names are expressions

A property name represents a restricted T-SQL expression, not an
arbitrary SQL fragment.

Input:

``` json
{
  "age % 2": 0,
  "left(name, 1)": "A"
}
```

Output:

``` sql
[age] % 2 = 0 and left([name], 1) = N'A'
```

Property expressions are validated and normalized by the internal
`_validate_where_expression` procedure. Identifiers are delimited, and
unsupported syntax is rejected.

### Primitive values

  JSON value   Generated SQL
  ------------ ----------------------------------
  `null`       `expression is null`
  `true`       `expression = 1`
  `false`      `expression = 0`
  Number       `expression = number`
  String       `expression = N'escaped string'`

Strings are emitted as Unicode SQL literals. Apostrophes are escaped by
doubling them. For example, `"O'Brien"` becomes `N'O''Brien'`. JSON
values are always treated as data; a string containing SQL syntax
remains a string literal.

## Operator objects

A property value may be an object containing exactly one supported
operator. Operator names are case-insensitive. Unknown operators and
objects containing multiple operators are rejected.

  ---------------------------------------------------------------------------------
  Operator                Expected operand        Generated SQL
  ----------------------- ----------------------- ---------------------------------
  `not`                   Primitive or `null`     `<> value`, or `is not null`

  `>`                     Non-null primitive      `> value`

  `<`                     Non-null primitive      `< value`

  `>=`                    Non-null primitive      `>= value`

  `<=`                    Non-null primitive      `<= value`

  `<>`                    Non-null primitive      `<> value`

  `like`                  String                  `like N'...'`

  `not like`              String                  `not like N'...'`

  `in`                    Array of non-null       `in (...)`
                          primitives              

  `not in`                Array of non-null       `not in (...)`
                          primitives              

  `between`               Exactly two non-null    `between value1 and value2`
                          primitives              

  `not between`           Exactly two non-null    `not between value1 and value2`
                          primitives              
  ---------------------------------------------------------------------------------

Example:

``` json
{
  "age": { ">=": 18 },
  "name": { "like": "A%" },
  "status": { "in": ["new", "pending"] },
  "created_at": { "between": ["2026-01-01", "2026-12-31"] }
}
```

Generates a condition equivalent to:

``` sql
[age] >= 18
and [name] like N'A%'
and [status] in (N'new', N'pending')
and [created_at] between N'2026-01-01' and N'2026-12-31'
```

### Null handling

The direct `null` value generates `is null`. The `not` operator with
`null` generates `is not null`. Other comparison operators reject
`null`.

``` json
{
  "deleted_at": { "not": null },
  "status": { "not": "archived" }
}
```

Generates:

``` sql
[deleted_at] is not null and [status] <> N'archived'
```

### `in` and `not in`

Lists may contain only non-null primitive values. Nested arrays,
objects, and null entries are invalid.

An empty `in` list generates `1 = 0`; an empty `not in` list generates
`1 = 1`. These are the natural results of membership and non-membership
against an empty set.

### `between` and `not between`

The operand must be an array containing exactly two non-null primitive
values.

``` json
{ "age": { "between": [18, 65] } }
```

Generates:

``` sql
[age] between 18 and 65
```

## Logical arrays

An array combines condition nodes. Its items may be condition objects,
nested arrays, or the connector strings `"and"` and `"or"`.

Adjacent conditions are implicitly combined with `and`:

``` json
[
  { "age": 30 },
  { "is_active": true }
]
```

Generates:

``` sql
([age] = 30) and ([is_active] = 1)
```

An explicit connector overrides the implicit connector between its
neighboring conditions:

``` json
[
  { "age": 30 },
  "or",
  { "is_active": true }
]
```

Generates:

``` sql
([age] = 30) or ([is_active] = 1)
```

Nested arrays preserve grouping:

``` json
[
  [
    { "age": 30 },
    { "is_active": true }
  ],
  "or",
  { "name": { "like": "A%" } }
]
```

Generates:

``` sql
(([age] = 30) and ([is_active] = 1))
or ([name] like N'A%')
```

Connectors are case-insensitive and must occur between condition nodes.
Leading, trailing, and consecutive connectors are invalid. Empty arrays
and unsupported scalar array items are invalid.

## Expression validation

Expression parsing is separated from JSON traversal.
`_build_where_clause` relies on the stable internal boundary:

``` sql
$(SchemaName)._validate_where_expression
```

It accepts an expression and returns its validated, normalized form. The
current SQL-only backend is:

``` sql
$(SchemaName)._validate_where_expression_sql
```

This separation allows the backend to be replaced later---for example,
with a CLR implementation using SQL Server ScriptDom---without changing
the builder or its callers.

### Supported expression syntax

The current restricted expression language is intended to support:

-   Identifiers, including bracket-delimited identifiers.
-   Qualified identifiers.
-   Numeric and string literals.
-   Parentheses.
-   Unary `+` and `-`.
-   Arithmetic operators: `+`, `-`, `*`, `/`, `%`.
-   Function calls from this allowlist: `left`, `right`, `lower`,
    `upper`, `len`, `isnull`, and `coalesce`.

Function names are case-insensitive. Arity is constrained as follows:

  Function           Arity
  ------------ -----------
  `left`                 2
  `right`                2
  `lower`                1
  `upper`                1
  `len`                  1
  `isnull`               2
  `coalesce`     2 or more

This is intentionally not a general-purpose T-SQL parser. Arbitrary
function calls and raw SQL fragments are not accepted.

### Unsupported expression syntax

The restricted parser rejects or does not support:

-   `select` statements, subqueries, and table references.
-   SQL variables and system variables.
-   Comments, statement separators, and batch separators.
-   Assignment expressions.
-   Comparison or logical operators inside property expressions.
-   Functions outside the allowlist.
-   Operators or syntax not explicitly implemented by the parser.

Adding expression syntax requires an explicit parser change and
corresponding tests.

The validator checks syntax and normalizes the expression. It does not
verify that referenced columns exist, that functions are appropriate for
the eventual data types, or that the expression is valid against a
particular table.

## Security model

The JSON document is treated as data, not executable SQL:

-   Strings become escaped Unicode SQL literals.
-   Booleans become `1` or `0`.
-   Numbers are emitted as numeric literals.
-   Null checks use `is null` and `is not null`.
-   Operators and logical connectors are checked against fixed
    allowlists.
-   Property expressions pass through the expression validator.
-   Identifiers are delimited by the validator.
-   Unsupported shapes and syntax fail closed.

The helper generates SQL text rather than a parameterized statement plus
a parameter collection. Callers must independently quote and validate
table names and all other dynamic SQL fragments. Only trusted internal
code should concatenate the generated condition into a statement.

## Errors and failure behavior

Invalid input is rejected rather than ignored or weakened. Examples
include:

-   Invalid JSON or a root value other than an object or array.
-   Empty condition objects or arrays.
-   Unknown or multiple operators in one operator object.
-   Invalid operator operand types or counts.
-   Malformed logical-array sequences.
-   Unsupported property expressions.
-   Nesting deeper than the configured maximum of 32.

On failure, `@result` remains null and an error is raised. Callers must
not execute a partially generated condition.

## Design constraints

-   This is an internal low-level helper, not a schema-management API.
-   It operates in the current database; it does not provide
    cross-database resolution.
-   It does not inspect table metadata or verify column existence.
-   It does not infer or convert values to match column types.
-   It does not support arbitrary SQL expressions.
-   The JSON format describes conditions only; it does not describe
    joins, ordering, grouping, or projections.
- use existing helpers in the project if seemed useful.
- assess existing internal sprocs in src/mold/procedures/record to see if they work correctly.

## Examples

### Simple condition

Input:

``` json
{
  "is_active": true,
  "age": { ">=": 18 }
}
```

Output:

``` sql
[is_active] = 1 and [age] >= 18
```

### Expression key and membership

Input:

``` json
{
  "lower(email)": { "like": "%@example.com" },
  "id": { "not in": [10, 20, 30] }
}
```

Output:

``` sql
lower([email]) like N'%@example.com'
and [id] not in (10, 20, 30)
```

### Grouped conditions

Input:

``` json
[
  [
    { "status": "open" },
    { "priority": { ">=": 3 } }
  ],
  "or",
  { "assignee_id": null }
]
```

Output:

``` sql
(([status] = N'open') and ([priority] >= 3))
or ([assignee_id] is null)
```

## Testing

Keep expression-validator and builder tests independent under
`tests/mold/procedures`, using `sstr`.

Validator tests should cover:

-   Identifier and qualified-identifier normalization.
-   Bracketed identifiers and escaped closing brackets.
-   Arithmetic and parentheses.
-   Allowed function calls and arities.
-   String-literal escaping and normalization.
-   Rejection of malformed, unsupported, or injection-oriented
    expressions.

Builder tests should cover:

-   Every primitive JSON type and string escaping.
-   Every supported operator and invalid operand shape.
-   Empty `in` and `not in` lists.
-   Implicit `and`, explicit `and`/`or`, and nested grouping.
-   Invalid JSON, unsupported root values, malformed arrays, and empty
    conditions.
-   Maximum nesting depth.
-   Ensuring failures leave `@result` null and raise an error.

create a {sp-name}.test.sql file for each sproc in `tests/mold/procedures/record`.

the tests will later manually run by developer using `sstr` test runner tool.
