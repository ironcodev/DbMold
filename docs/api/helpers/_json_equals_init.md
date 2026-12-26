# `_json_equals_init`

Internal helper procedure that builds the common opening portion of the dynamic
`json_equals` function body, including null/empty handling, optional
empty-JSON tokens, JSON validation, and optional collation validation.
Used at install time to generate collation-specific `json_equals` implementations.

---

## Signature

```sql
create or alter procedure m._json_equals_init
(
    @valid_empty_json     varchar(2),
    @invalid_empty_json   varchar(2),
    @collation_validation varchar(6),
    @query                nvarchar(max) out
)
```

| Parameter               | Type            | Description                                                          |
|-------------------------|-----------------|----------------------------------------------------------------------|
| `@valid_empty_json`     | `varchar(2)`    | JSON token accepted as an empty value (e.g. `[]` or `{}`); `null` skips. |
| `@invalid_empty_json`   | `varchar(2)`    | JSON token rejected as an empty value; `null` skips.                 |
| `@collation_validation` | `varchar(6)`    | Which collation inputs to validate: `props`, `values`, or `both`.    |
| `@query`                | `nvarchar(max) out` | Output variable that receives the generated T-SQL text.          |

**Returns:** no result set. Appends generated T-SQL to `@query`.

---

## Specification

- `@valid_empty_json` is used to short-circuit equality for matching empty
  tokens and to validate that JSON inputs start with its first character.
- `@invalid_empty_json` is used to return `0` when either document equals the
  rejected empty token.
- `@collation_validation`:
  - `props` or `both` adds validation of `@prop_collation` using
    `_get_collation(@prop_collation, 'Latin1_General_100_CS_AI_SC')`.
  - `values` or `both` adds validation of `@value_collation` using
    `_get_collation(@value_collation, 'Latin1_General_100_CI_AS_SC')`.
  - Any other value adds no collation validation.

---

## Behavior

- If `@query` is `null`, it is initialized to an empty string.
- Appends boilerplate that:
  - declares `@Result bit = 0`,
  - returns `1` when both `@Json1` and `@Json2` are `null`,
  - returns `0` when only one is `null`,
  - trims both inputs with `trim_whitespace`,
  - returns `1` when both trimmed inputs are empty, `0` when only one is empty.
- When `@valid_empty_json` is supplied:
  - returns `1` when both trimmed documents equal it,
  - adds `ISJSON` validation returning `0` for invalid JSON,
  - checks both documents start with the same first character as the token.
- When `@invalid_empty_json` is supplied, returns `0` when either trimmed
  document equals it.
- Collation validation appends `declare` statements that read `[name]` and
  `[valid]` from `_get_collation`; when `[valid] = 0` the generated body returns
  `null`.
- The caller supplies surrounding quotes/bindings (`@Json1`, `@Json2`,
  `@prop_collation`, `@value_collation`) in the function where this generated
  text is embedded.

---

## Convergence

Source-generation helper. It does not modify schema or data and produces the
same appended text for the same inputs and `@query` value. It is normally used
only during installation/upgrade generation.

---

## Errors

- Does not call `throw`.
- Errors from referenced functions or invalid dynamic SQL text are raised by the
  caller when the generated text is executed.
- Parameter values are concatenated into the generated text as string literals;
  callers are expected to pass fixed internal tokens/collation names.

---

## Examples

```sql
declare @query nvarchar(max) = N'';

exec m._json_equals_init
    @valid_empty_json = '{}',
    @invalid_empty_json = null,
    @collation_validation = 'props',
    @query = @query output;

select @query;
```

---

## Related

- [`json_equals`](json_equals.md) - generated JSON equality function
- [`_get_collation`](_get_collation.md) - resolves/validates collation input
- [`trim_whitespace`](trim_whitespace.md) - trims whitespace from JSON text
