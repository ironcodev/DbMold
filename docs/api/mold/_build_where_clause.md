# `_build_where_clause`

## Purpose

`$(SchemaName)._build_where_clause` is an internal dbmold stored procedure that converts a JSON condition specification into a SQL Server `WHERE`-clause fragment.

It is shared by higher-level record-operation procedures:

- `record_exists`
- `record_count`
- `record_fetch`
- `record_delete`
- `record_update`

Those procedures construct and execute their own dynamic queries. They delegate condition parsing and `WHERE`-clause generation to `_build_where_clause`. The helper is independent of any particular CRUD operation.

## Interface

```sql
create or alter proc $(SchemaName)._build_where_clause
    @json nvarchar(max),
    @result nvarchar(max) out
```

- `@json` contains the condition specification.
- `@result` receives the generated condition fragment, without the `where` keyword.

The fragment is intended for use by dbmold's trusted internal dynamic-query procedures.

## Compatibility

- Minimum SQL Server version: **SQL Server 2017**.
- SQL Server 2017 features may be used, including `string_agg`.
- The implementation must not depend on features introduced after SQL Server 2017.

## JSON condition model

The JSON document describes a condition using objects and arrays.

### Object properties

Each property/value represents a condition. Its property name is a column reference or a supported SQL expression. Its value is either a primitive value or an operator object. Conditions in the same object are joined with `and`.

| JSON | Generated fragment |
|---|---|
| `{"active": true}` | `[active] = 1` |
| `{"age": 32}` | `[age] = 32` |
| `{"[age]": 32}` | `[age] = 32` |
| `{"name": null}` | `[name] is null` |
| `{"active": true, "name": null}` | `[active] = 1 and [name] is null` |
| `{"age": 30, "active": true, "banned": false}` | `[age] = 30 and [active] = 1 and [banned] = 0` |

Property order is not semantically significant; callers must not rely on object-property order for query semantics.

### Primitive values

Primitive values have the following meaning:

- `null` generates `is null`.
- `true` generates `= 1`.
- `false` generates `= 0`.
- JSON numbers generate numeric SQL literals.
- JSON strings generate escaped Unicode SQL string literals using the uppercase `N` prefix.

String values are data, never SQL fragments. Apostrophes must be escaped by doubling them. Values must be serialized according to their JSON type; they must not be copied into the generated SQL as unvalidated SQL text.

### Operator objects

An object used as a property's value specifies an operator. It must contain exactly one supported operator.

Supported operators:

- `=`
- `>`
- `<`
- `>=`
- `<=`
- `<>` or `!=`
- `not`
- `between`
- `not between` or `!between`
- `like`
- `not like` or `!like`
- `in`
- `not in` or `!in`

| JSON | Generated fragment |
|---|---|
| `{"age": {">": 10}}` | `[age] > 10` |
| `{"name": {"like": "%aa%"}}` | `[name] like N'%aa%'` |
| `{"age": {"between": [20, 30]}}` | `[age] between 20 and 30` |
| `{"age": {"not": null}}` | `[age] is not null` |
| `{"name": {"!like": "t%"}}` | `[name] not like N't%'` |
| `{"age % 6": {"in": [1, 3, 4]}}` | `age % 6 in (1, 3, 4)` |

`between` requires exactly two operands. `in` and `not in` require an array of operands. Operands use the same safe value-serialization rules as primitive values.

The implementation contract must explicitly define `not` with non-null operands, empty `in`/`not in` lists, and null members of membership lists. These cases must not be guessed or emitted as ambiguous SQL.

| JSON | Generated fragment |
|---|---|
| `{"name": {"like": null}}` | error |
| `{"name": {"like": 23}}` | error |
| `{"name": {"like": true}}` | error |
| `{"name": {"like": {}}}` | error |
| `{"name": {"like": []}}` | error |

| JSON | Generated fragment |
|---|---|
| `{"age": {"in": null}}` | error |
| `{"age": {"in": 23}}` | error |
| `{"age": {"in": true}}` | error |
| `{"age": {"in": {}}}` | error |
| `{"age": {"in": []}}` | error (empty array) |
| `{"age": {"in": [1,null]}}` | ignore `null` |

| JSON | Generated fragment |
|---|---|
| `{"age": {"between": null}}` | error |
| `{"age": {"between": "a"}` | error |
| `{"age": {"between": true}` | error |
| `{"age": {"between": {}}` | error |
| `{"age": {"between": []}` | error |
| `{"age": {"between": [1]}` | error |
| `{"age": {"between": [1,2,3]}` | error |

### Logical arrays

An array represents a logical expression. Its items may be:

- An object condition.
- A nested array (a sub-expression).
- The string `"and"` or `"or"`, selecting the logical operator between adjacent expressions.

If no logical operator is specified, `and` is the default.

Example:

```json
[
  {"age": 30},
  "or",
  {"active": false}
]
```

Generates:

```sql
[age] = 30 or [active] = 0
```

Without an explicit operator:

```json
[
  {"age": 30},
  {"active": false}
]
```

Generates:

```sql
[age] = 30 and [active] = 0
```

A nested array is a sub-expression and must be enclosed in parentheses:

```json
[
  [
    {"age": 30},
    {"active": false}
  ],
  "or",
  {"name": {"like": "a%"}}
]
```

Generates:

```sql
([age] = 30 and [active] = 0) or [name] like N'a%'
```

Malformed logical sequences must be rejected, including misplaced or consecutive logical operators and expressions with missing operands.

## Property names and expression parsing

A property name may be:

1. A simple identifier, such as `age` or `active`.
2. A qualified or delimited identifier.
3. A SQL expression accepted by the restricted expression parser.

Simple identifiers are emitted as delimited identifiers (`age` becomes `[age]`). Qualified identifiers are parsed into identifier components and safely delimited component by component.

Expression keys such as `age % 2` and `left(name, 1)` are supported only when accepted by the restricted parser. They must never be copied into the generated SQL without validation.

Example 1:

```json
{ "age % 6": { "in": [1,3,4]}}
```

Generates:

```sql
[age] % 6 in (1,3,4)
```

Example 2:

```json
{ "left(name, 2)": "ma" }
```

Generates:

```sql
left(name, 2) = N'ma'
```

## Expression language
Property names that are expressions should be parsed using the following expression language.

```
Expression       -> LogicalOr

LogicalOr        -> LogicalAnd ('or' LogicalAnd)*

LogicalAnd       -> LogicalNot ('and' LogicalNot)*

LogicalNot       -> 'not' LogicalNot
                  | Comparison

Comparison       -> Bitwise
                    (CompareOp Bitwise
                    | 'is' 'null'
                    | 'is' 'not' 'null'
                    | 'between' Bitwise 'and' Bitwise
                    | 'in' '(' ExpressionList ')'
                    | 'like' Bitwise)?

Bitwise          -> Additive (BitwiseOp Additive)*

Additive         -> Multiplicative (('+' | '-') Multiplicative)*

Multiplicative   -> Unary (('*' | '/' | '%') Unary)*

Unary            -> ('+' | '-' | '~') Unary
                  | Primary

Primary          -> variable
                  | identifier
                  | FunctionCall
                  | Literal
                  | 'null'
                  | '(' Expression ')'
                  | CaseExpression
                  | CastExpression

FunctionCall     -> FunctionName '(' Arguments? ')'

Arguments        -> Expression (',' Expression)*

ExpressionList   -> Expression (',' Expression)*

FunctionName     -> identifier ('.' identifier)*

CaseExpression   -> 'case' Expression? WhenClause+
                    ('else' Expression)? 'end'

WhenClause       -> 'when' Expression 'then' Expression

CastExpression   -> 'cast' '(' Expression 'as' DataType ')'

CompareOp        -> '=' | '<>' | '!=' | '<' | '>' | '<=' | '>='

BitwiseOp        -> '&' | '|' | '^'
```

The parser validates permitted syntax; it does not prove that referenced columns exist or that an expression is valid for a particular table. SQL Server validates those details when the calling procedure's dynamic query is compiled against its target table.

## Security requirements

This procedure generates SQL text, so input validation is a security boundary.

- JSON values must be serialized as literals; they must never be concatenated as executable fragments.
- Property names and expressions must pass the restricted parser before being emitted.
- Identifiers must be safely delimited.
- Operators must be selected from the explicit supported-operator list, never copied from arbitrary input.
- Logical connectors must be exactly `and` or `or` (case normalization may be applied consistently).
- Unknown JSON shapes, operators, expression constructs, and malformed input must fail closed.
- Validation must not execute user-supplied input.
- Errors must not result in a partially validated condition being returned as a successful result.

The result is a SQL text fragment, not a parameterized query by itself. Correct literal serialization and strict expression validation are therefore essential. A future interface that returns SQL plus a parameter collection could provide stronger parameterization and may be considered separately.

## Error handling and edge cases

The implementation must define and consistently enforce behavior for:

- Invalid JSON.
- A top-level JSON value that is neither an object nor an array.
- Empty objects and arrays.
- Empty or whitespace-only property names.
- Operator objects containing zero or multiple operators.
- Unsupported operators.
- Incorrect operand types or operand counts.
- Malformed logical arrays.
- Unsupported or malformed expressions.
- Excessively deep nested arrays or other resource-exhaustion inputs.

Invalid specifications must raise a clear error rather than silently dropping conditions or generating a broader condition than requested.

Empty-condition behavior must be explicitly defined before implementation. In particular, callers must not accidentally interpret an empty or null result as permission to run an unrestricted `update` or `delete`.

## Scope and limitations

- The helper generates a condition fragment; it does not generate the `where` keyword.
- It does not choose the target table or columns. The calling CRUD procedure owns that context.
- It does not execute the generated query.
- It does not resolve or verify column existence against a target table.
- It does not provide arbitrary raw SQL expression support.
- It does not guarantee that a syntactically accepted expression is semantically valid for every table.
- Its expression language is intentionally smaller than T-SQL and grows only through explicit, reviewed extensions.
- Cross-database behavior is not a goal; dbmold's schema-changing APIs are focused on the current database.

## dbmold SQL conventions

- Use lowercase SQL keywords and built-in function names.
- Use uppercase `N` for Unicode string literals (`N'...'`).
- Prefer concise aliases and omit optional `as` for aliases.
- Use `inner join` rather than `join` where joins are needed.
- Keep reusable parsing, validation, and serialization logic separate from the top-level procedure.
- Keep the top-level procedure independent of CRUD-specific behavior.

## Intended responsibility split

| Component | Responsibility |
|---|---|
| `$(SchemaName)._build_where_clause` | Entry point; validates the JSON document and returns the complete condition fragment. |
| Recursive JSON/node helper(s) | Convert objects, operator objects, and logical arrays into condition fragments. |
| Expression validator/parser | Tokenize, parse, and validate property-name expressions against the approved grammar. |
| Value serializer/helper | Convert JSON primitives into correctly escaped SQL literals. |

Helper names and the precise division between stored procedures and functions may change during implementation, provided the responsibilities remain separated and the security requirements are preserved.

## Examples summary

Input:

```json
{"active": true, "name": null}
```

Output:

```sql
[active] = 1 and [name] is null
```

Input:

```json
{"age": {"between": [20, 30]}}
```

Output:

```sql
[age] between 20 and 30
```

Input:

```json
{"age % 6": {"in": [1, 3, 4]}}
```

Output:

```sql
age % 6 in (1, 3, 4)
```

Input:

```json
[
  [{"age": 30}, {"active": false}],
  "or",
  {"name": {"like": "a%"}}
]
```

Output:

```sql
([age] = 30 and [active] = 0) or [name] like N'a%'
```
