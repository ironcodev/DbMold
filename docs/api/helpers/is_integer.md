# `is_integer`

Returns whether a string is a valid integer.

`is_integer` is a scalar helper function. It accepts an optional single leading
sign (`+` or `-`) followed by one or more digits.

---

## Signature

```sql
create or alter function $(SchemaName).is_integer
(
    @x varchar(30)
)
returns bit
```

| Parameter | Type         | Description              |
|-----------|--------------|--------------------------|
| `@x`      | `varchar(30)` | String to validate.      |

**Returns:** `bit`

- `1` - `@x` is a valid integer string.
- `0` - `@x` is not a valid integer string.

---

## Behavior

- If `@x` starts with `+` or `-`, that first character is stripped; the rest of
  the string must be digits.
- An empty string, or a string consisting only of a sign (`'+'` or `'-'`),
  returns `0`.
- Any character other than `0`-`9` after the optional sign returns `0`. This
  includes whitespace, `.`, `,`, letters, and a second sign.
- Passing `null` returns `1`: the internal comparison is unknown, no `0` row is
  produced, and `isnull` falls back to `1`.
- The parameter is `varchar(30)`, so input is limited to 30 characters.

---

## Convergence

Pure read. Safe to call any number of times.

---

## Errors

None. The function does not `throw`.

---

## Examples

```sql
select m.is_integer('123');      -- 1
select m.is_integer('0');        -- 1
select m.is_integer('-42');      -- 1
select m.is_integer('+7');       -- 1
select m.is_integer('');         -- 0
select m.is_integer('-');        -- 0
select m.is_integer('+');        -- 0
select m.is_integer('12.3');     -- 0
select m.is_integer(' 12');      -- 0
select m.is_integer('12 ');      -- 0
select m.is_integer('1a');       -- 0
select m.is_integer('--1');      -- 0
```

---

## Related

- [`is_decimal`](is_decimal.md) - decimal string validation built on `is_integer`
