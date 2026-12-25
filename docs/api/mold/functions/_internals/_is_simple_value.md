# `_is_simple_value`

Internal scalar helper that checks whether a T-SQL expression is a "simple"
value, i.e. contains no top-level operators or subqueries.

---

## Signature

```sql
create or alter function m._is_simple_value
(
    @expr nvarchar(max)
)
returns bit
```

| Parameter | Type            | Description                          |
|-----------|-----------------|--------------------------------------|
| `@expr`   | `nvarchar(max)` | Expression text to inspect.          |

**Returns:** `bit` — `1` when the expression is considered simple, `0` otherwise.

---

## Behavior

- `null` input returns `1`.
- Trims leading and trailing whitespace, then strips a leading `N`/`n` prefix
  when followed by a single quote, so `N'x'` and `'x'` behave identically.
- Scans the expression character by character, tracking parenthesis depth and
  skipping quoted or bracketed regions:
  - `'...'` and `"..."` strings, with doubled-quote escaping.
  - `[...]` bracketed identifiers.
- At depth `0`, returns `0` when it encounters any of:
  - `+`, `-`, `*`, `/`, `%`, `&`, `|`, `^`, `=`, `<`, `>`, `,`
  - the keyword `select` (case-insensitive, identifier boundaries checked)
  - the keyword `in` (case-insensitive, identifier boundaries checked)
- Operators and keywords inside parentheses or string/bracket regions do not
  disqualify the expression.
- Returns `1` when no disqualifying construct is found.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function never raises.

---

## Examples

```sql
select m._is_simple_value(null);                 -- 1
select m._is_simple_value(N'42');                -- 1
select m._is_simple_value(N'N''hello''');        -- 1
select m._is_simple_value(N'getdate()');         -- 1
select m._is_simple_value(N'a + b');             -- 0
select m._is_simple_value(N'(a + b)');           -- 1
select m._is_simple_value(N'(select 1)');        -- 1
select m._is_simple_value(N'select 1');          -- 0
```

---

## Related

- [`_index_column_info`](_index_column_info.md) - internal index key-column parser
- [`column_default`](../column/column_api.md) - column default expression accessor
- [`column_formula`](../column/column_api.md) - computed column formula accessor
