# `pagination_info`

Inline table-valued function that normalizes paging arguments and returns one
row describing the page bounds, total page count, row range, and page window.

---

## Signature

```sql
create or alter function <schema>.pagination_info
(
    @page         int,
    @page_size    int,
    @record_count int,
    @pages_length int
)
returns table
(
    [page]         int not null default(0),
    [page_size]    int not null default(0),
    [record_count] int not null default(0),
    [page_count]   int not null default(0),
    [from_page]    int not null default(0),
    [to_page]      int not null default(0),
    [from_row]     int not null default(0),
    [to_row]       int not null default(0)
)
```

| Parameter      | Type  | Description                                                        |
|----------------|-------|--------------------------------------------------------------------|
| `@page`        | `int` | Requested 1-based page number. `null` becomes `1`.                 |
| `@page_size`   | `int` | Requested rows per page. `null` becomes `10`.                      |
| `@record_count`| `int` | Total number of records. `null` becomes `0`.                       |
| `@pages_length`| `int` | Number of pages in the page window starting at `@page`.            |

**Returns:** a single-row table with the following columns:

| Column         | Type  | Description                                                        |
|----------------|-------|--------------------------------------------------------------------|
| `page`         | `int` | Normalized current page number (clamped to `page_count`).          |
| `page_size`    | `int` | Normalized page size.                                              |
| `record_count` | `int` | Normalized record count.                                           |
| `page_count`   | `int` | Total number of pages, rounded up (`0` when `record_count = 0`).   |
| `from_page`    | `int` | First page of the page window; equal to `page`.                    |
| `to_page`      | `int` | Last page of the page window; `page + @pages_length`.              |
| `from_row`     | `int` | 1-based index of the first row on `page`.                          |
| `to_row`       | `int` | 1-based index of the last row in the page window of rows.          |

---

## Behavior

- Argument normalization:
  - `@page` defaults to `1` when `null`; values `<= 0` become `1`.
  - `@page_size` defaults to `10` when `null`; values `<= 0` or `> 1000000`
    become `10`.
  - `@record_count` defaults to `0` when `null`; values `< 0` become `0`.
- `page_count` is computed by integer division of `record_count` by `page_size`;
  if `record_count > page_count * page_size`, `page_count` is incremented by
  one (ceiling division).
- If `page > page_count`, `page` is clamped to `page_count`. For
  `record_count = 0`, `page_count` is `0`, so `page` becomes `0`.
- Row bounds:
  - `from_row = (page - 1) * page_size + 1`.
  - `to_row = from_row + page_size - 1`.
  - With `page = 0` (empty result set after clamping), `from_row` is
    `1 - page_size` and `to_row` is `0`.
- Page window:
  - `from_page = page`.
  - `to_page = page + @pages_length`, not clamped to `page_count`.
  - `@pages_length` is not null-normalized; a `null` value yields `null` for
    `to_page`, which violates the column's `not null` constraint on insert.
- The function is current-database only.

---

## Convergence

Pure read/write to a table variable. Safe to call any number of times.

---

## Errors

- The function does not explicitly `throw`.
- Passing `null` for `@pages_length` computes a `null` `to_page`, and inserting
  `null` into the `not null` table-variable column raises a SQL Server runtime
  error (cannot insert NULL into a NOT NULL column).

---

## Examples

```sql
select * from m.pagination_info(1, 10, 95, 5);
-- page = 1, page_size = 10, record_count = 95, page_count = 10,
-- from_page = 1, to_page = 6, from_row = 1, to_row = 10

select * from m.pagination_info(null, null, 25, 3);
-- page = 1, page_size = 10, record_count = 25, page_count = 3,
-- from_page = 1, to_page = 4, from_row = 1, to_row = 10

select * from m.pagination_info(99, 20, 41, 2);
-- page clamped to 3, page_size = 20, record_count = 41, page_count = 3,
-- from_page = 3, to_page = 5, from_row = 41, to_row = 60

select * from m.pagination_info(1, -5, -3, 2);
-- page = 1, page_size = 10 (invalid), record_count = 0, page_count = 0,
-- page becomes 0, from_page = 0, to_page = 2, from_row = -9, to_row = 0
```

---

## Related

- [`is_zero`](is_zero.md) - checks whether a string represents zero
