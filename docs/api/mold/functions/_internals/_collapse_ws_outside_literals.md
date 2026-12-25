# `_collapse_ws_outside_literals`

Internal scalar helper that normalizes whitespace outside string literals and
bracketed identifiers: runs of whitespace collapse to a single space, and
spaces adjacent to operators, parentheses, or commas are removed.

The function is an internal helper (underscore prefix). It is used by
comparison/normalization logic and is not part of the public API surface.

---

## Signature

```sql
create or alter function m._collapse_ws_outside_literals
(
    @expr nvarchar(max)
)
returns nvarchar(max)
```

| Parameter | Type            | Description                                 |
|-----------|-----------------|---------------------------------------------|
| `@expr`   | `nvarchar(max)` | Expression text to normalize. May be `null`. |

**Returns:** `nvarchar(max)` — the normalized expression, or `null` when
`@expr` is `null`.

---

## Specification

Literal / identifier delimiters copied verbatim: `'...'`, `"..."`, and
`[...]`.

Whitespace characters recognized outside those delimiters: space, tab
(`nchar(9)`), line feed (`nchar(10)`), and carriage return (`nchar(13)`).

Characters considered operator/punctuation neighbors for space removal:

```
> < = ! + - * / % ( ) ,
```

| Input                  | Output                 | Reason                                      |
|------------------------|------------------------|---------------------------------------------|
| `a   +   b`            | `a+b`                  | Spaces adjacent to `+` are dropped.         |
| `a   b`                | `a b`                  | Run collapses to one space.                 |
| `( a )`                | `(a)`                  | Spaces adjacent to parentheses are dropped. |
| `a , b`                | `a,b`                  | Spaces adjacent to `,` are dropped.         |
| `N'a   b'`             | `N'a   b'`             | Literal copied verbatim.                    |
| `[order details]`      | `[order details]`      | Bracketed identifier copied verbatim.       |

---

## Behavior

- If `@expr` is `null`, returns `null`.
- Scans the input character by character.
- On `'`, `"`, or `[`, copies the opening delimiter and the enclosed text
  verbatim. The matching closer is `'`, `"`, or `]` respectively.
  - For `'` and `"`, doubled quotes are treated as escapes: both characters
    are copied and scanning continues inside the literal/identifier.
  - For `[`, the first `]` closes the segment (no `]]` escape handling).
  - If no closing delimiter is found, the remainder of the input is copied.
  - The "previous whitespace" flag is reset after the opening delimiter.
- On recognized whitespace outside literals/identifiers:
  - Let `prev` be the last character already emitted (empty at start).
  - Let `next` be the next input character (empty at end).
  - If `prev` is not one of the operator/punctuation characters and not
    empty, `next` is not one of the operator/punctuation characters, and the
    previous emitted character was not a retained whitespace, emits a single
    space.
  - Otherwise the whitespace character is dropped entirely.
  - Dropping whitespace does not reset the "last was whitespace" flag, so runs
    collapse.
- Any other character is copied as-is and resets the "last was whitespace"
  flag.
- The result is trimmed with `ltrim(rtrim(@out))`.
- `len(@s)` ignores trailing spaces; in any case the final trim removes
  leading and trailing whitespace from the output.

---

## Convergence

Idempotent. Already-collapsed output contains no removable whitespace and no
whitespace runs, so a second call returns the same text. Pure read/write of
local variables; safe to call any number of times.

---

## Errors

None. The function does not `throw`. Unclosed literals or brackets are
handled by copying the remainder of the input.

---

## Examples

```sql
select m._collapse_ws_outside_literals(N'a   +   b');        -- a+b
select m._collapse_ws_outside_literals(N'a   b');            -- a b
select m._collapse_ws_outside_literals(N'( a )');            -- (a)
select m._collapse_ws_outside_literals(N'a , b');            -- a,b
select m._collapse_ws_outside_literals(N'N''a   b''');       -- N'a   b'
select m._collapse_ws_outside_literals(N'[order details]');  -- [order details]
select m._collapse_ws_outside_literals(null);                -- null
```

---

## Related

- [`_canon_ident_brackets`](_canon_ident_brackets.md) - remove brackets/quotes around simple identifiers
- [`column_api`](../column/column_api.md) - scalar column helper functions
