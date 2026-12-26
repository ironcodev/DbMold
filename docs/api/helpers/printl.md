# `printl`

Prints a long `nvarchar(max)` string in chunks (up to 4000 characters each)
so the whole value reaches the client as `PRINT` messages.

---

## Signature

```sql
create or alter procedure m.printl
    @InputString nvarchar(max),
    @ChunkSize   int = 4000
```

| Parameter      | Type            | Default | Description                                                        |
|----------------|-----------------|---------|--------------------------------------------------------------------|
| `@InputString` | `nvarchar(max)` | -       | Text to print. May be `null`.                                      |
| `@ChunkSize`   | `int`           | `4000`  | Characters per `print` call. Clamped to `4000` if `<= 0` or `> 4000`. |

**Returns:** no result set. Emits zero or more informational messages via
`print`.

---

## Specification

`@InputString` is split into consecutive substrings of `@ChunkSize`
characters, each emitted with `print`. The split uses
`datalength(@InputString) / 2`, the character length for `nvarchar` data.

---

## Behavior

- Sets `nocount on` for the duration of the procedure.
- If `@InputString` is `null` or empty, nothing is printed and the procedure
  returns.
- If `@ChunkSize <= 0` or `@ChunkSize > 4000`, `@ChunkSize` is reset to `4000`.
- Loops from position `1` to the end of the string, printing
  `substring(@InputString, @Pos, @ChunkSize)` and advancing `@Pos` by
  `@ChunkSize` each iteration.
- Emits printable chunk messages; it does not return rows or select results.

---

## Side effects

- Sends informational messages to the client via `print`.
- Sets `nocount on` (procedure-local session setting).

---

## Convergence

No schema changes and no state is written. Safe to call any number of times.

---

## Errors

None raised by the procedure itself. A `null` input is handled without
error and the procedure does not `throw`.

---

## Examples

```sql
exec m.printl N'hello world';
exec m.printl N'hello world', 5;
exec m.printl @InputString = N'long text...', @ChunkSize = 4000;
exec m.printl null;
```

---

## Related

- [`_build_collation_based_query`](_build_collation_based_query.md) - helper that
  builds and executes collation-based queries
