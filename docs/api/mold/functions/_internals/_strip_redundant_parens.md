# `_strip_redundant_parens`

Internal helper that strips redundant parentheses from a SQL expression while
respecting string literals, quoted identifiers, and nested parentheses.

> Internal helper (leading underscore). Not part of the public API; use at
> your own risk and expect signatures to change.

---

## Signature

```sql
create or alter function m._strip_redundant_parens
(
    @expr nvarchar(max)
)
returns nvarchar(max)
```

| Parameter | Type            | Description                          |
|-----------|-----------------|--------------------------------------|
| `@expr`   | `nvarchar(max)` | SQL expression to normalize.         |

**Returns:** `nvarchar(max)` trimmed expression with redundant parentheses
removed, or `null` when `@expr` is `null`.

---

## Specification

- First trims outer whitespace and peels **one** outer wrapper via
  `m._strip_one_outer_paren` (only when it wraps the entire expression).
- Then scans the expression left to right:
  - quoted regions (`'...'`, `"..."`, `[...]`) are copied verbatim, honoring
    escaped repeated quotes (`''`, `""`) inside single/double quotes;
  - a parenthesized group is replaced by its trimmed inner text when
    `m._is_simple_value(@inner) = 1`, otherwise the parenthesized group is
    kept as-is;
  - all other characters are copied verbatim.
- The final result is trimmed.

---

## Behavior

- `null` input returns `null`.
- Quoted strings and bracketed identifiers are preserved, including escaped
  quotes; parentheses inside quotes are not treated as grouping delimiters.
- Parenthesis depth is tracked so the matching closing parenthesis is found
  even with nested groups and quoted content.
- A group is unwrapped only when `m._is_simple_value(inner)` returns 1;
  complex expressions keep their parentheses.
- Unbalanced parentheses are handled defensively: the scan consumes to the end
  of the string.

---

## Convergence

Pure read (deterministic string function). Safe to call any number of times
with the same input; produces no side effects.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m._strip_redundant_parens(N'  ((1))  ');
-- strips the outer wrapper and unwraps simple values

select m._strip_redundant_parens(N'(a + b)');
-- parentheses are retained when the inner expression is not a simple value

select m._strip_redundant_parens(N'''a (b)''');
-- string literals are preserved verbatim
```

---

## Related

- [`_normalize_unique_constraint_for_compare`](_normalize_unique_constraint_for_compare.md) -
  normalize unique-constraint column lists for comparison
- [`_strip_redundant_parens` source](../../../../../src/mold/functions/_internals/_strip_redundant_parens.sql) -
  T-SQL implementation
