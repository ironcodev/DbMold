# `_canon_ident_brackets`

Internal scalar helper that removes `[ ]` and `" "` around simple identifiers
so that `[price]` and `price` canonicalize to the same text.

The function is an internal helper (underscore prefix). It is used by
comparison/normalization logic and is not part of the public API surface.

---

## Signature

```sql
create or alter function m._canon_ident_brackets
(
    @expr nvarchar(max)
)
returns nvarchar(max)
```

| Parameter | Type            | Description                                   |
|-----------|-----------------|-----------------------------------------------|
| `@expr`   | `nvarchar(max)` | Expression text to canonicalize. May be `null`. |

**Returns:** `nvarchar(max)` — the canonicalized expression, or `null` when
`@expr` is `null`.

---

## Specification

An identifier delimiter is either `[` … `]` or `"` … `"`.

| Input                | Output   | Reason                                              |
|----------------------|----------|-----------------------------------------------------|
| `[Price]`            | `price`  | Simple identifier: delimiters removed, lowercased.   |
| `"Price"`            | `price`  | Simple identifier: delimiters removed, lowercased.   |
| `[order details]`    | `[order details]` | Contains a space; delimiters preserved verbatim. |
| `[a-b]`              | `[a-b]`  | Contains `-`; delimiters preserved verbatim.        |
| `[dbo].[Table].[Col]`| `dbo.table.col` | Each simple bracket segment is canonicalized. |
| `price`              | `price`  | Unquoted text is copied unchanged.                  |
| `PRICE`              | `PRICE`  | Unquoted text keeps its original case.              |

---

## Behavior

- If `@expr` is `null`, returns `null`.
- Scans the input character by character.
- On `[` or `"`, scans forward for the matching closing delimiter:
  - `[` is closed by the first `]`.
  - `"` is closed by `"`; a doubled `""` inside is treated as an escaped
    quote and collapses to a single `"` in the captured inner text.
  - If no closing delimiter is found, scanning runs to the end of the input.
- The delimiters are removed, and the inner text is lowercased, only when all
  of the following hold:
  - a closing delimiter was found,
  - the inner text is non-empty (`len(@inner) > 0`),
  - every character of the inner text is one of `a-z`, `A-Z`, `0-9`, `_`, `#`,
    `$`, or `@` (anything outside that set disqualifies it).
- Otherwise, the original text from the opening delimiter to the closing
  delimiter — or to the end of the input if unclosed — is copied verbatim,
  preserving delimiters and case.
- Any other character is copied as-is with its original case.
- `len(@s)` ignores trailing spaces, so trailing spaces in the input are not
  copied to the output.

---

## Convergence

Idempotent. Simple delimited identifiers become unquoted lowercase text, and
all preserved delimited segments remain unchanged on subsequent calls.
Pure read/write of local variables; safe to call any number of times.

---

## Errors

None. The function does not `throw`. Unclosed delimiters and non-simple inner
text are handled by copying the original text.

---

## Examples

```sql
select m._canon_ident_brackets(N'[Price]');                -- price
select m._canon_ident_brackets(N'[dbo].[Users].[Name]');   -- dbo.users.name
select m._canon_ident_brackets(N'[Order Details]');        -- [Order Details]
select m._canon_ident_brackets(N'"Name"');                 -- name
select m._canon_ident_brackets(N'price');                  -- price
select m._canon_ident_brackets(null);                      -- null
```

---

## Related

- [`_collapse_ws_outside_literals`](_collapse_ws_outside_literals.md) - collapse whitespace outside literals and bracketed identifiers
- [`column_api`](../column/column_api.md) - scalar column helper functions
