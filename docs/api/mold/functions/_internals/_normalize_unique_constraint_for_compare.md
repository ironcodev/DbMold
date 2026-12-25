# `_normalize_unique_constraint_for_compare`

Internal helper that normalizes a unique-constraint key-column definition
(ordered, comma-separated key-column list, each optionally followed by
`ASC`/`DESC`) into a canonical string for structural comparison.

> Internal helper (leading underscore). Not part of the public API; use at
> your own risk and expect signatures to change.

---

## Signature

```sql
create or alter function m._normalize_unique_constraint_for_compare
(
    @uc_definition nvarchar(max)
)
returns nvarchar(max)
```

| Parameter        | Type            | Description                                                          |
|------------------|-----------------|----------------------------------------------------------------------|
| `@uc_definition` | `nvarchar(max)` | Unique-constraint column list, optionally wrapped as `Table(...)`.   |

**Returns:** `nvarchar(max)` normalized key-column list, or `null` when
`@uc_definition` is `null`.

---

## Specification

- The input may be a bare list (`'a, b'`) or the `Table(col1, col2)`
  parenthesized form (`'Table(a, b desc)'`).
- Output tokens are upper-cased, stripped of quoting/brackets and whitespace,
  separated by `,`, and each ends with an explicit sort direction (`ASC` or
  `DESC`).
- An omitted sort direction defaults to `ASC`.

---

## Behavior

1. If `@uc_definition` is `null`, returns `null`.
2. Trims leading and trailing whitespace.
3. If the last `(` is found and the string ends with `)`, drops everything up
   to and including that `(` plus the trailing `)` — keeping only the list
   part.
4. Upper-cases the string and removes all occurrences of `[`, `]`, `"`, `'`,
   `` ` ``, space, tab, line feed, and carriage return.
5. Splits the result on `,`. For each token:
   - if it ends with `DESC`, keeps the prefix and appends ` DESC`;
   - else if it ends with `ASC`, keeps the prefix and appends ` ASC`;
   - otherwise appends ` ASC`.
6. Joins the tokens with `,`.

### Edge cases

- `null` input returns `null`.
- An empty string passes through the loop once and returns ` ASC`.
- Parentheses are only stripped when the trimmed string ends with `)` and
  contains `(`; the last `(` is treated as the opening of the wrapper.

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
select m._normalize_unique_constraint_for_compare(N'[a], [b]');
-- N'A ASC,B ASC'

select m._normalize_unique_constraint_for_compare(N'a DESC, b');
-- N'A DESC,B ASC'

select m._normalize_unique_constraint_for_compare(N'Table(a, b desc)');
-- N'A ASC,B DESC'
```

---

## Related

- [`_strip_redundant_parens`](_strip_redundant_parens.md) - normalize
  parenthesized expressions
- [`_normalize_unique_constraint_for_compare` source](../../../../../src/mold/functions/_internals/_normalize_unique_constraint_for_compare.sql) -
  T-SQL implementation
